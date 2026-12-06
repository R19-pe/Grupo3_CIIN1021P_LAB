/*
TEMA 02 - EJERCICIO 05
Cierre diario en una transacción protegida
*/
USE BDDataSaludTema01;
GO

DROP TABLE IF EXISTS dbo.ResumenDiarioAtencion;
DROP TABLE IF EXISTS dbo.CierreDiario;
GO

CREATE TABLE dbo.ResumenDiarioAtencion
(
    FechaAtencion DATE NOT NULL,
    EstablecimientoId INT NOT NULL,
    TipoAtencion VARCHAR(30) NOT NULL,
    TotalAtenciones INT NOT NULL,
    TotalMinutos INT NOT NULL,
    PromedioMinutos DECIMAL(10,2) NOT NULL,
    FechaCierre DATETIME2 NOT NULL
        CONSTRAINT DF_ResumenDiario_Fecha DEFAULT (SYSDATETIME()),
    CONSTRAINT PK_ResumenDiarioAtencion
        PRIMARY KEY (FechaAtencion, EstablecimientoId, TipoAtencion)
);
GO

CREATE TABLE dbo.CierreDiario
(
    CierreId INT IDENTITY(1,1)
        CONSTRAINT PK_CierreDiario PRIMARY KEY,
    FechaAtencion DATE NOT NULL
        CONSTRAINT UQ_CierreDiario_Fecha UNIQUE,
    FilasResumen INT NOT NULL,
    TotalAtenciones INT NOT NULL,
    FechaCierre DATETIME2 NOT NULL
        CONSTRAINT DF_CierreDiario_Fecha DEFAULT (SYSDATETIME()),
    UsuarioBD NVARCHAR(128) NOT NULL
);
GO

CREATE OR ALTER PROCEDURE dbo.usp_CerrarDiaAtenciones
    @Fecha DATE,
    @FilasResumen INT OUTPUT,
    @Mensaje VARCHAR(300) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @TotalAtenciones INT;

    BEGIN TRY
        SET @FilasResumen = 0;
        SET @Mensaje = NULL;

        /* Validaciones antes de abrir la transacción. */
        IF @Fecha IS NULL
        BEGIN
            ;THROW 54001, 'La fecha de cierre es obligatoria.', 1;
        END;

        IF @Fecha > CONVERT(DATE, GETDATE())
        BEGIN
            ;THROW 54002, 'No se puede cerrar una fecha posterior a hoy.', 1;
        END;

        IF EXISTS
            (SELECT 1 FROM dbo.CierreDiario WHERE FechaAtencion = @Fecha)
        BEGIN
            ;THROW 54003, 'El dia indicado ya fue cerrado.', 1;
        END;

        IF NOT EXISTS
        (
            SELECT 1
            FROM dbo.Atencion
            WHERE FechaAtencion >= CONVERT(DATETIME2, @Fecha)
              AND FechaAtencion < DATEADD(DAY, 1, CONVERT(DATETIME2, @Fecha))
        )
        BEGIN
            ;THROW 54004, 'No existen atenciones para la fecha indicada.', 1;
        END;

        BEGIN TRANSACTION;

        INSERT INTO dbo.ResumenDiarioAtencion
        (
            FechaAtencion, EstablecimientoId, TipoAtencion,
            TotalAtenciones, TotalMinutos, PromedioMinutos
        )
        SELECT
            @Fecha,
            A.EstablecimientoId,
            A.TipoAtencion,
            COUNT(*) AS TotalAtenciones,
            SUM(A.DuracionMinutos) AS TotalMinutos,
            CONVERT(DECIMAL(10,2), AVG(CONVERT(DECIMAL(10,2), A.DuracionMinutos)))
                AS PromedioMinutos
        FROM dbo.Atencion AS A
        WHERE A.FechaAtencion >= CONVERT(DATETIME2, @Fecha)
          AND A.FechaAtencion < DATEADD(DAY, 1, CONVERT(DATETIME2, @Fecha))
        GROUP BY A.EstablecimientoId, A.TipoAtencion;

        SET @FilasResumen = @@ROWCOUNT;

        SELECT @TotalAtenciones = SUM(TotalAtenciones)
        FROM dbo.ResumenDiarioAtencion
        WHERE FechaAtencion = @Fecha;

        INSERT INTO dbo.CierreDiario
            (FechaAtencion, FilasResumen, TotalAtenciones, UsuarioBD)
        VALUES
            (@Fecha, @FilasResumen, COALESCE(@TotalAtenciones, 0), SUSER_SNAME());

        COMMIT TRANSACTION;

        SET @Mensaje = CONCAT('Cierre diario confirmado. Filas de resumen: ',
                              @FilasResumen, '.');
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0
            ROLLBACK TRANSACTION;

        SET @Mensaje = CONCAT('Error ', ERROR_NUMBER(), ': ', ERROR_MESSAGE());
        THROW;
    END CATCH;
END;
GO

/* PRUEBA 1: cierre del 2026-09-05.
   Ejecuta después del Ejercicio 03 y de confirmar LOTE-004.
   Esperado: 2 filas de resumen. */
DECLARE @F INT, @M VARCHAR(300);

EXEC dbo.usp_CerrarDiaAtenciones
    @Fecha = '2026-09-05',
    @FilasResumen = @F OUTPUT,
    @Mensaje = @M OUTPUT;

SELECT @F AS FilasResumen, @M AS Mensaje,
       @@TRANCOUNT AS TransaccionesAbiertas;

SELECT *
FROM dbo.ResumenDiarioAtencion
WHERE FechaAtencion = '2026-09-05';
GO

/* PRUEBA 2: repetir el mismo cierre. Esperado: error 54003. */
DECLARE @F INT, @M VARCHAR(300);

BEGIN TRY
    EXEC dbo.usp_CerrarDiaAtenciones
        @Fecha = '2026-09-05',
        @FilasResumen = @F OUTPUT,
        @Mensaje = @M OUTPUT;
END TRY
BEGIN CATCH
    SELECT 'Segundo cierre' AS Caso,
           ERROR_NUMBER() AS NumeroError,
           ERROR_MESSAGE() AS MensajeError,
           @@TRANCOUNT AS TransaccionesAbiertas;
END CATCH;
GO

/* PRUEBA 3: día sin atenciones. Esperado: error 54004. */
DECLARE @F INT, @M VARCHAR(300);

BEGIN TRY
    EXEC dbo.usp_CerrarDiaAtenciones
        @Fecha = '2026-01-01',
        @FilasResumen = @F OUTPUT,
        @Mensaje = @M OUTPUT;
END TRY
BEGIN CATCH
    SELECT 'Dia sin atenciones' AS Caso,
           ERROR_NUMBER() AS NumeroError,
           ERROR_MESSAGE() AS MensajeError,
           @@TRANCOUNT AS TransaccionesAbiertas;
END CATCH;

SELECT CierreId, FechaAtencion, FilasResumen,
       TotalAtenciones, FechaCierre, UsuarioBD
FROM dbo.CierreDiario;
GO
