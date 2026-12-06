/*
TEMA 02 - RETO AVANZADO (TAREA)
Orquestador del proceso y protección DDL de la auditoría.
*/
USE BDDataSaludTema01;
GO

/* Log persistente del proceso. */
DROP TABLE IF EXISTS dbo.LogProcesoDataSalud;
GO

CREATE TABLE dbo.LogProcesoDataSalud
(
    ProcesoId INT IDENTITY(1,1)
        CONSTRAINT PK_LogProcesoDataSalud PRIMARY KEY,
    LoteCarga VARCHAR(20) NOT NULL,
    FechaInicio DATETIME2 NOT NULL
        CONSTRAINT DF_LogProceso_Inicio DEFAULT (SYSDATETIME()),
    FechaFin DATETIME2 NULL,
    Estado VARCHAR(15) NOT NULL,
    TotalRecibidos INT NOT NULL
        CONSTRAINT DF_LogProceso_Rec DEFAULT (0),
    TotalValidos INT NOT NULL
        CONSTRAINT DF_LogProceso_Val DEFAULT (0),
    TotalObservados INT NOT NULL
        CONSTRAINT DF_LogProceso_Obs DEFAULT (0),
    TotalInvalidos INT NOT NULL
        CONSTRAINT DF_LogProceso_Inv DEFAULT (0),
    FilasCargadas INT NOT NULL
        CONSTRAINT DF_LogProceso_Fil DEFAULT (0),
    CargaId INT NULL,
    UsuarioBD NVARCHAR(128) NOT NULL,
    Mensaje VARCHAR(300) NULL,
    CONSTRAINT CK_LogProceso_Estado
        CHECK (Estado IN ('INICIADO','CONFIRMADO','CANCELADO','ERROR'))
);
GO

/* Lote de prueba de la tarea. */
DELETE FROM dbo.AtencionStaging
WHERE LoteCarga = 'LOTE-005';
GO

INSERT INTO dbo.AtencionStaging
    (LoteCarga, CodigoPaciente, CodigoEstablecimiento,
     TipoAtencion, DuracionMinutos, FechaAtencion)
VALUES
    ('LOTE-005','PAC-001','EST-001','CONTROL',14,'2026-09-06'),
    ('LOTE-005','PAC-002','EST-002','VACUNACION',28,'2026-09-06'),
    ('LOTE-005','PAC-001','EST-001','CONSULTA',220,'2026-09-06'),
    ('LOTE-005','PAC-002','EST-002','LABORATORIO',30,'2026-09-06'),
    ('LOTE-005','PAC-001','EST-001','CONTROL',14,'2026-09-06');
GO

CREATE OR ALTER PROCEDURE dbo.usp_ProcesarLoteDataSalud
    @LoteCarga VARCHAR(20),
    @Confirmar BIT,
    @ProcesoId INT OUTPUT,
    @FilasCargadas INT OUTPUT,
    @Mensaje VARCHAR(300) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE
        @TotalRecibidos INT,
        @TotalValidos INT,
        @TotalObservados INT,
        @TotalInvalidos INT,
        @MensajeCalidad VARCHAR(300),
        @CargaId INT;

    BEGIN TRY
        SET @ProcesoId = NULL;
        SET @FilasCargadas = 0;
        SET @Mensaje = NULL;

        /* Validaciones previas a registrar e iniciar el proceso. */
        IF @LoteCarga IS NULL OR LTRIM(RTRIM(@LoteCarga)) = ''
        BEGIN
            ;THROW 55001, 'El codigo del lote es obligatorio.', 1;
        END;

        IF @Confirmar IS NULL
        BEGIN
            ;THROW 55002, 'Debe indicar si el proceso se confirma (1) o se cancela (0).', 1;
        END;

        IF NOT EXISTS
            (SELECT 1 FROM dbo.AtencionStaging WHERE LoteCarga = @LoteCarga)
        BEGIN
            ;THROW 55003, 'El lote indicado no tiene registros.', 1;
        END;

        SELECT @TotalRecibidos = COUNT(*)
        FROM dbo.AtencionStaging
        WHERE LoteCarga = @LoteCarga;

        /* El registro INICIADO se guarda fuera de la transacción de carga. */
        INSERT INTO dbo.LogProcesoDataSalud
            (LoteCarga, Estado, TotalRecibidos, UsuarioBD, Mensaje)
        VALUES
            (@LoteCarga, 'INICIADO', @TotalRecibidos,
             SUSER_SNAME(), 'Proceso iniciado.');

        SET @ProcesoId = CONVERT(INT, SCOPE_IDENTITY());

        /* Reutiliza la evaluación de calidad del Tema 01. */
        EXEC dbo.usp_EvaluarCalidadLote
            @LoteCarga = @LoteCarga,
            @TotalValidos = @TotalValidos OUTPUT,
            @TotalObservados = @TotalObservados OUTPUT,
            @TotalInvalidos = @TotalInvalidos OUTPUT,
            @Mensaje = @MensajeCalidad OUTPUT;

        UPDATE dbo.LogProcesoDataSalud
        SET TotalValidos = @TotalValidos,
            TotalObservados = @TotalObservados,
            TotalInvalidos = @TotalInvalidos
        WHERE ProcesoId = @ProcesoId;

        /* Reutiliza el procedimiento transaccional del Ejercicio 03. */
        EXEC dbo.usp_CargarLoteTransaccional
            @LoteCarga = @LoteCarga,
            @Confirmar = @Confirmar,
            @CargaId = @CargaId OUTPUT,
            @FilasCargadas = @FilasCargadas OUTPUT,
            @Mensaje = @Mensaje OUTPUT;

        UPDATE dbo.LogProcesoDataSalud
        SET Estado = CASE WHEN @Confirmar = 1
                          THEN 'CONFIRMADO' ELSE 'CANCELADO' END,
            FechaFin = SYSDATETIME(),
            FilasCargadas = @FilasCargadas,
            CargaId = @CargaId,
            Mensaje = @Mensaje
        WHERE ProcesoId = @ProcesoId;
    END TRY
    BEGIN CATCH
        SET @Mensaje = CONCAT('Error ', ERROR_NUMBER(), ': ', ERROR_MESSAGE());

        IF @ProcesoId IS NOT NULL
        BEGIN
            UPDATE dbo.LogProcesoDataSalud
            SET Estado = 'ERROR',
                FechaFin = SYSDATETIME(),
                FilasCargadas = 0,
                Mensaje = LEFT(@Mensaje, 300)
            WHERE ProcesoId = @ProcesoId;
        END;

        THROW;
    END CATCH;
END;
GO

/* PRUEBA: confirmar el lote. Esperado: recibidos 5, válidos 2,
   observados 1, inválidos 2 y cargadas 2. */
DECLARE @ProcesoId INT, @Filas INT, @Mensaje VARCHAR(300);

EXEC dbo.usp_ProcesarLoteDataSalud
    @LoteCarga = 'LOTE-005',
    @Confirmar = 1,
    @ProcesoId = @ProcesoId OUTPUT,
    @FilasCargadas = @Filas OUTPUT,
    @Mensaje = @Mensaje OUTPUT;

SELECT @ProcesoId AS ProcesoId,
       @Filas AS FilasCargadas,
       @Mensaje AS Mensaje;

SELECT *
FROM dbo.LogProcesoDataSalud
WHERE ProcesoId = @ProcesoId;
GO

/* Trigger DDL: protege las tablas críticas ante DROP_TABLE y ALTER_TABLE. */
DROP TRIGGER IF EXISTS trg_DDL_ProtegerAuditoria ON DATABASE;
GO

CREATE TRIGGER trg_DDL_ProtegerAuditoria
ON DATABASE
FOR DROP_TABLE, ALTER_TABLE
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Evento XML = EVENTDATA();
    DECLARE @NombreObjeto SYSNAME =
        @Evento.value('(/EVENT_INSTANCE/ObjectName)[1]', 'SYSNAME');

    IF @NombreObjeto IN
       ('AuditoriaAtencion', 'ControlCargaLote',
        'ResultadoCargaFila', 'CierreDiario')
    BEGIN
        ;THROW 55010,
            'Operacion DDL bloqueada: la tabla contiene evidencia protegida.',
            1;
    END;
END;
GO

/* PRUEBA DDL: debe bloquear el DROP de una tabla protegida. */
BEGIN TRY
    DROP TABLE dbo.AuditoriaAtencion;
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS NumeroError,
           ERROR_MESSAGE() AS MensajeError;
END CATCH;
GO

/* Para mantenimiento autorizado, el responsable con permisos suficientes
   puede desactivar el trigger; ese acto debe registrarse mediante auditoría
   de servidor o un mecanismo externo, pues el propio trigger ya no vigila
   mientras está desactivado.

   DISABLE TRIGGER trg_DDL_ProtegerAuditoria ON DATABASE;
   -- Realizar mantenimiento autorizado.
   ENABLE TRIGGER trg_DDL_ProtegerAuditoria ON DATABASE;
*/
