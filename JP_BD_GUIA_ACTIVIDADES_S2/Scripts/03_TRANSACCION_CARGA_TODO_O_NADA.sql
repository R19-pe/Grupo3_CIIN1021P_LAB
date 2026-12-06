/*
TEMA 02 - EJERCICIO 03
Carga todo o nada con transacción y SAVEPOINT
*/
USE BDDataSaludTema01;
GO

/* Lote de prueba del ejercicio. */
DELETE FROM dbo.AtencionStaging
WHERE LoteCarga = 'LOTE-004';
GO

INSERT INTO dbo.AtencionStaging
    (LoteCarga, CodigoPaciente, CodigoEstablecimiento,
     TipoAtencion, DuracionMinutos, FechaAtencion)
VALUES
    ('LOTE-004','PAC-001','EST-001','CONTROL',13,'2026-09-05'),
    ('LOTE-004','PAC-002','EST-002','VACUNACION',27,'2026-09-05');
GO

SELECT RegistroId, CodigoPaciente, CodigoEstablecimiento,
       TipoAtencion, DuracionMinutos, FechaAtencion,
       ClasificacionDuracion
FROM dbo.ufn_RegistrosAptosCarga('LOTE-004');
GO

/* ================================================================
   PRUEBA DE AISLAMIENTO Y BLOQUEO (MANUAL, DOS VENTANAS DE SSMS)
   No ejecutes ambos bloques en una sola ventana.

   VENTANA A: ejecuta este bloque y déjalo abierto:
       BEGIN TRANSACTION;
       UPDATE dbo.EstablecimientoSalud
       SET Provincia = 'Ascope'
       WHERE EstablecimientoId = 2;
       SELECT @@TRANCOUNT AS TransaccionesAbiertas;

   VENTANA B: en otra consulta, ejecuta:
       SELECT EstablecimientoId, Provincia
       FROM dbo.EstablecimientoSalud
       WHERE EstablecimientoId = 2;

   La consulta de la Ventana B esperará por el bloqueo de la Ventana A.
   Regresa a la Ventana A y ejecuta:
       ROLLBACK TRANSACTION;
       SELECT @@TRANCOUNT AS TransaccionesAbiertas;

   Resultado esperado: la Ventana B termina y la provincia vuelve al
   valor original. No dejes una transacción abierta.
   ================================================================ */

DROP TABLE IF EXISTS dbo.ControlCargaLote;
GO

CREATE TABLE dbo.ControlCargaLote
(
    CargaId INT IDENTITY(1,1)
        CONSTRAINT PK_ControlCargaLote PRIMARY KEY,
    LoteCarga VARCHAR(20) NOT NULL,
    FechaInicio DATETIME2 NOT NULL
        CONSTRAINT DF_ControlCarga_FechaInicio DEFAULT (SYSDATETIME()),
    FechaFin DATETIME2 NULL,
    Estado VARCHAR(15) NOT NULL,
    TotalAptos INT NOT NULL
        CONSTRAINT DF_ControlCarga_TotalAptos DEFAULT (0),
    FilasCargadas INT NOT NULL
        CONSTRAINT DF_ControlCarga_Filas DEFAULT (0),
    UsuarioBD NVARCHAR(128) NOT NULL,
    Mensaje VARCHAR(300) NULL,
    CONSTRAINT CK_ControlCarga_Estado
        CHECK (Estado IN ('INICIADO','CONFIRMADO','CANCELADO','ERROR'))
);
GO

CREATE OR ALTER PROCEDURE dbo.usp_CargarLoteTransaccional
    @LoteCarga VARCHAR(20),
    @Confirmar BIT,
    @SimularError BIT = 0,
    @CargaId INT OUTPUT,
    @FilasCargadas INT OUTPUT,
    @Mensaje VARCHAR(300) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @TotalAptos INT,
            @EnTransaccion BIT = 0;

    BEGIN TRY
        SET @CargaId = NULL;
        SET @FilasCargadas = 0;
        SET @Mensaje = NULL;

        /* Validaciones antes de abrir la transacción. */
        IF @LoteCarga IS NULL OR LTRIM(RTRIM(@LoteCarga)) = ''
        BEGIN
            ;THROW 52001, 'El codigo del lote es obligatorio.', 1;
        END;

        IF NOT EXISTS
            (SELECT 1 FROM dbo.AtencionStaging WHERE LoteCarga = @LoteCarga)
        BEGIN
            ;THROW 52002, 'El lote indicado no tiene registros.', 1;
        END;

        IF @Confirmar IS NULL
        BEGIN
            ;THROW 52003, 'Debe indicar si la carga se confirma (1) o se cancela (0).', 1;
        END;

        SELECT @TotalAptos = COUNT(*)
        FROM dbo.ufn_RegistrosAptosCarga(@LoteCarga);

        BEGIN TRANSACTION;
        SET @EnTransaccion = 1;

        /* Este registro queda antes del SAVEPOINT. */
        INSERT INTO dbo.ControlCargaLote
            (LoteCarga, Estado, TotalAptos, UsuarioBD)
        VALUES
            (@LoteCarga, 'INICIADO', @TotalAptos, SUSER_SNAME());

        SET @CargaId = CONVERT(INT, SCOPE_IDENTITY());

        SAVE TRANSACTION AntesCargaAtenciones;

        INSERT INTO dbo.Atencion
            (PacienteId, EstablecimientoId, TipoAtencion,
             DuracionMinutos, ClasificacionDuracion, FechaAtencion)
        SELECT
            R.PacienteId, R.EstablecimientoId, R.TipoAtencion,
            R.DuracionMinutos, R.ClasificacionDuracion,
            CONVERT(DATETIME2, R.FechaAtencion)
        FROM dbo.ufn_RegistrosAptosCarga(@LoteCarga) AS R
        WHERE NOT EXISTS
        (
            SELECT 1
            FROM dbo.Atencion AS A
            WHERE A.PacienteId = R.PacienteId
              AND A.EstablecimientoId = R.EstablecimientoId
              AND A.TipoAtencion = R.TipoAtencion
              AND A.DuracionMinutos = R.DuracionMinutos
              AND CONVERT(DATE, A.FechaAtencion) = R.FechaAtencion
        );

        SET @FilasCargadas = @@ROWCOUNT;

        IF @SimularError = 1
        BEGIN
            THROW 52004, 'Error simulado durante la carga (prueba del CATCH).', 1;
        END;

        IF @Confirmar = 0
        BEGIN
            ROLLBACK TRANSACTION AntesCargaAtenciones;

            SET @FilasCargadas = 0;

            UPDATE dbo.ControlCargaLote
            SET Estado = 'CANCELADO',
                FilasCargadas = 0,
                FechaFin = SYSDATETIME(),
                Mensaje = 'Carga cancelada por el usuario.'
            WHERE CargaId = @CargaId;

            COMMIT TRANSACTION;

            SET @Mensaje = 'La carga fue cancelada. No se insertaron atenciones.';
            RETURN;
        END;

        UPDATE dbo.ControlCargaLote
        SET Estado = 'CONFIRMADO',
            FilasCargadas = @FilasCargadas,
            FechaFin = SYSDATETIME(),
            Mensaje = CONCAT('Filas insertadas: ', @FilasCargadas)
        WHERE CargaId = @CargaId;

        COMMIT TRANSACTION;

        SET @Mensaje = CONCAT('Carga confirmada. Filas insertadas: ',
                              @FilasCargadas, '.');
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0
            ROLLBACK TRANSACTION;

        /* El registro ERROR se inserta después del rollback para que sobreviva. */
        IF @EnTransaccion = 1
        BEGIN
            INSERT INTO dbo.ControlCargaLote
                (LoteCarga, Estado, FechaFin, UsuarioBD, Mensaje)
            VALUES
                (@LoteCarga, 'ERROR', SYSDATETIME(),
                 SUSER_SNAME(), LEFT(ERROR_MESSAGE(), 300));

            SET @CargaId = CONVERT(INT, SCOPE_IDENTITY());
        END;

        SET @Mensaje = CONCAT('Error ', ERROR_NUMBER(), ': ', ERROR_MESSAGE());
        THROW;
    END CATCH;
END;
GO

/* PRUEBA 1: CANCELAR. Esperado: estado CANCELADO, 0 filas cargadas,
   @@TRANCOUNT = 0 al terminar. */
DECLARE @CargaId INT, @Filas INT, @Mensaje VARCHAR(300);

EXEC dbo.usp_CargarLoteTransaccional
    @LoteCarga = 'LOTE-004',
    @Confirmar = 0,
    @CargaId = @CargaId OUTPUT,
    @FilasCargadas = @Filas OUTPUT,
    @Mensaje = @Mensaje OUTPUT;

SELECT @CargaId AS CargaId, @Filas AS FilasCargadas,
       @Mensaje AS Mensaje, @@TRANCOUNT AS TransaccionesAbiertas;
GO

/* PRUEBA 2: ERROR SIMULADO. Esperado: error 52004 y @@TRANCOUNT = 0. */
DECLARE @CargaId INT, @Filas INT, @Mensaje VARCHAR(300);

BEGIN TRY
    EXEC dbo.usp_CargarLoteTransaccional
        @LoteCarga = 'LOTE-004',
        @Confirmar = 1,
        @SimularError = 1,
        @CargaId = @CargaId OUTPUT,
        @FilasCargadas = @Filas OUTPUT,
        @Mensaje = @Mensaje OUTPUT;
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS NumeroError,
           ERROR_MESSAGE() AS MensajeError,
           @@TRANCOUNT AS TransaccionesAbiertas;
END CATCH;
GO

/* PRUEBA 3: CONFIRMAR. Esperado: 2 atenciones insertadas. */
DECLARE @CargaId INT, @Filas INT, @Mensaje VARCHAR(300);

EXEC dbo.usp_CargarLoteTransaccional
    @LoteCarga = 'LOTE-004',
    @Confirmar = 1,
    @CargaId = @CargaId OUTPUT,
    @FilasCargadas = @Filas OUTPUT,
    @Mensaje = @Mensaje OUTPUT;

SELECT @CargaId AS CargaId, @Filas AS FilasCargadas,
       @Mensaje AS Mensaje, @@TRANCOUNT AS TransaccionesAbiertas;

SELECT CargaId, LoteCarga, Estado, TotalAptos,
       FilasCargadas, Mensaje
FROM dbo.ControlCargaLote
WHERE LoteCarga = 'LOTE-004'
ORDER BY CargaId;

SELECT A.AtencionId, P.CodigoPaciente, A.TipoAtencion,
       A.DuracionMinutos, A.FechaAtencion
FROM dbo.Atencion AS A
INNER JOIN dbo.Paciente AS P
    ON P.PacienteId = A.PacienteId
WHERE CONVERT(DATE, A.FechaAtencion) = '2026-09-05';

SELECT TOP (5) AuditoriaId, AtencionId, Operacion, DuracionNueva
FROM dbo.AuditoriaAtencion
ORDER BY AuditoriaId DESC;
GO
