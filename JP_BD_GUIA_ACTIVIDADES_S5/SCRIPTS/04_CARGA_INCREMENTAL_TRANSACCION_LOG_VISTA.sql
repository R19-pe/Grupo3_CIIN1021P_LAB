/* TEMA 05 - EJERCICIO 04
   Carga incremental con transacción, log y vista KPI.
   Requiere E02 y E03 completados.
*/
USE BDDataSaludTema05;
GO

/* 1. Log de ejecuciones y linaje. */
IF OBJECT_ID(N'etl.EjecucionCarga', N'U') IS NULL
CREATE TABLE etl.EjecucionCarga
(
    EjecucionId INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_EjecucionCarga PRIMARY KEY,
    Proceso VARCHAR(40) NOT NULL,
    Inicio DATETIME2(0) NOT NULL CONSTRAINT DF_EjecucionCarga_Inicio DEFAULT (SYSDATETIME()),
    Fin DATETIME2(0) NULL,
    Estado VARCHAR(10) NOT NULL,
    FilasStaging INT NULL,
    FilasValidas INT NULL,
    FilasRechazadas INT NULL,
    FilasInsertadas INT NULL,
    Mensaje NVARCHAR(4000) NULL,
    CONSTRAINT CK_EjecucionCarga_Estado CHECK (Estado IN ('EN_CURSO','OK','ERROR'))
);
GO

IF OBJECT_ID(N'dw.FK_FactAtencion_Ejecucion', N'F') IS NULL
    ALTER TABLE dw.FactAtencion
    ADD CONSTRAINT FK_FactAtencion_Ejecucion
        FOREIGN KEY (EjecucionId) REFERENCES etl.EjecucionCarga(EjecucionId);
GO

/* TODO E04-1 resuelto: filas válidas que aún no están publicadas. */
SELECT v.Origen, v.CodigoAtencion, v.DuracionMinutos
FROM stg.AtencionValida AS v
WHERE NOT EXISTS
(
    SELECT 1 FROM dw.FactAtencion AS h
    WHERE h.Origen = v.Origen
      AND h.CodigoAtencion = v.CodigoAtencion
)
ORDER BY v.Origen, v.CodigoAtencion;
GO

/* 2. Procedimiento incremental. El INSERT del log está fuera de la transacción
   principal, así el registro ERROR sobrevive a un ROLLBACK de la carga. */
CREATE OR ALTER PROCEDURE etl.usp_CargarAtencionesDW
    @FilasInsertadas INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @EjecucionId INT;
    SET @FilasInsertadas = 0;

    INSERT INTO etl.EjecucionCarga
        (Proceso, Estado, FilasStaging, FilasValidas, FilasRechazadas)
    SELECT 'CARGA_DW_ATENCION', 'EN_CURSO',
           (SELECT COUNT(*) FROM stg.Atencion),
           (SELECT COUNT(*) FROM stg.AtencionValida),
           (SELECT COUNT(*) FROM stg.AtencionRechazada);

    SET @EjecucionId = SCOPE_IDENTITY();

    BEGIN TRY
        BEGIN TRANSACTION;

        /* TODO E04-2A: primero incorporar tipos nuevos a la dimensión. */
        INSERT INTO dw.DimTipoAtencion (TipoAtencion)
        SELECT DISTINCT v.TipoAtencion
        FROM stg.AtencionValida AS v
        WHERE NOT EXISTS
        (
            SELECT 1 FROM dw.DimTipoAtencion AS d
            WHERE d.TipoAtencion = v.TipoAtencion
        );

        /* No permitir que un INNER JOIN descarte silenciosamente filas sin dimensión. */
        IF EXISTS
        (
            SELECT 1
            FROM stg.AtencionValida AS v
            LEFT JOIN dw.DimFecha AS f ON f.Fecha = v.FechaAtencion
            LEFT JOIN dw.DimEstablecimiento AS e
                ON e.CodigoEstablecimiento = v.CodigoEstablecimiento
            LEFT JOIN dw.DimTipoAtencion AS t ON t.TipoAtencion = v.TipoAtencion
            WHERE f.FechaKey IS NULL
               OR e.EstablecimientoKey IS NULL
               OR t.TipoAtencionKey IS NULL
        )
        BEGIN
            THROW 50001, 'Hay atenciones validas sin correspondencia dimensional.', 1;
        END;

        /* TODO E04-2B: insertar solo hechos no publicados. */
        INSERT INTO dw.FactAtencion
            (Origen, CodigoAtencion, FechaKey, EstablecimientoKey,
             TipoAtencionKey, DuracionMinutos, EjecucionId)
        SELECT v.Origen,
               v.CodigoAtencion,
               f.FechaKey,
               e.EstablecimientoKey,
               t.TipoAtencionKey,
               v.DuracionMinutos,
               @EjecucionId
        FROM stg.AtencionValida AS v
        INNER JOIN dw.DimFecha AS f ON f.Fecha = v.FechaAtencion
        INNER JOIN dw.DimEstablecimiento AS e
            ON e.CodigoEstablecimiento = v.CodigoEstablecimiento
        INNER JOIN dw.DimTipoAtencion AS t ON t.TipoAtencion = v.TipoAtencion
        WHERE NOT EXISTS
        (
            SELECT 1 FROM dw.FactAtencion AS h
            WHERE h.Origen = v.Origen
              AND h.CodigoAtencion = v.CodigoAtencion
        );

        SET @FilasInsertadas = @@ROWCOUNT; -- inmediatamente después del INSERT

        UPDATE etl.EjecucionCarga
        SET Fin = SYSDATETIME(),
            Estado = 'OK',
            FilasInsertadas = @FilasInsertadas,
            Mensaje = N'Carga confirmada.'
        WHERE EjecucionId = @EjecucionId;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0
            ROLLBACK TRANSACTION;

        SET @FilasInsertadas = 0;
        UPDATE etl.EjecucionCarga
        SET Fin = SYSDATETIME(),
            Estado = 'ERROR',
            FilasInsertadas = 0,
            Mensaje = ERROR_MESSAGE()
        WHERE EjecucionId = @EjecucionId;
        THROW;
    END CATCH;
END;
GO

/* 3. Primera carga y repetición. Ejecutar este bloque dos veces. */
DECLARE @Nuevas INT;
EXEC etl.usp_CargarAtencionesDW @FilasInsertadas = @Nuevas OUTPUT;
SELECT @Nuevas AS FilasInsertadas;
SELECT COUNT(*) AS Hechos, SUM(DuracionMinutos) AS MinutosTotales
FROM dw.FactAtencion;
SELECT EjecucionId, Proceso, Inicio, Fin, Estado,
       FilasStaging, FilasValidas, FilasRechazadas, FilasInsertadas, Mensaje
FROM etl.EjecucionCarga
ORDER BY EjecucionId;
GO
-- Con E02 (6/100) + primera carga E03 (4/53): 10 hechos, 153 minutos.
-- Segunda ejecución: 0 insertadas; siguen 10 hechos, 153 minutos.

/* 4. Añadir un lote nuevo a cada fuente una sola vez. */
IF NOT EXISTS (SELECT 1 FROM src.AtencionHIS WHERE CodigoAtencion = 'HIS-005')
    INSERT INTO src.AtencionHIS
    VALUES ('HIS-005','20261102','EST-004','LABORATORIO',30,'VALIDO','PAC-0004');

IF NOT EXISTS (SELECT 1 FROM src.AtencionCampania WHERE CodigoAtencion = 'CAM-005')
    INSERT INTO src.AtencionCampania
    VALUES ('CAM-005','20261103','est-005','vacuna',7,'V','PAC-0006');
GO

/* LOTE NUEVO: agrega el bloque fuente una sola vez.
   Después ejecuta el paquete SSIS completo para refrescar staging y disparar SQL_CargarDW.
   La vista KPI se crea en 04B_VISTA_Y_CONTROL_LOTE_NUEVO.sql, después de la carga. */
