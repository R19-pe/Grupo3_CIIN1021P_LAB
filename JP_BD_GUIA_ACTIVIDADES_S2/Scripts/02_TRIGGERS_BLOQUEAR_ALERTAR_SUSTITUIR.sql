/*
TEMA 02 - EJERCICIO 02
Triggers que bloquean, avisan y sustituyen
*/
USE BDDataSaludTema01;
GO

DROP TRIGGER IF EXISTS dbo.trg_Atencion_ValidarEstablecimiento;
DROP TRIGGER IF EXISTS dbo.trg_Atencion_AlertaDuracion;
DROP TRIGGER IF EXISTS dbo.trg_Paciente_EvitarEliminacion;
GO
DROP TABLE IF EXISTS dbo.AlertaAtencion;
GO

CREATE TABLE dbo.AlertaAtencion
(
    AlertaId INT IDENTITY(1,1)
        CONSTRAINT PK_AlertaAtencion PRIMARY KEY,
    AtencionId INT NOT NULL,
    DuracionMinutos INT NOT NULL,
    Motivo VARCHAR(200) NOT NULL,
    EstadoRevision VARCHAR(15) NOT NULL
        CONSTRAINT DF_AlertaAtencion_Estado DEFAULT ('PENDIENTE'),
    FechaAlerta DATETIME2 NOT NULL
        CONSTRAINT DF_AlertaAtencion_Fecha DEFAULT (SYSDATETIME()),
    UsuarioBD NVARCHAR(128) NOT NULL,
    CONSTRAINT CK_AlertaAtencion_Estado
        CHECK (EstadoRevision IN ('PENDIENTE','REVISADO'))
);
GO

/* A. BLOQUEA: no permite atenciones en establecimientos inactivos. */
CREATE OR ALTER TRIGGER dbo.trg_Atencion_ValidarEstablecimiento
ON dbo.Atencion
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF UPDATE(EstablecimientoId)
       AND EXISTS
       (
           SELECT 1
           FROM inserted AS I
           INNER JOIN dbo.EstablecimientoSalud AS E
               ON E.EstablecimientoId = I.EstablecimientoId
           WHERE E.Estado <> 'A'
       )
    BEGIN
        ;THROW 51001,
            'No se puede registrar una atencion en un establecimiento inactivo.',
            1;
    END;
END;
GO

/* B. AVISA: registra la atención y crea una alerta si supera 180 minutos. */
CREATE OR ALTER TRIGGER dbo.trg_Atencion_AlertaDuracion
ON dbo.Atencion
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO dbo.AlertaAtencion
        (AtencionId, DuracionMinutos, Motivo, UsuarioBD)
    SELECT
        I.AtencionId,
        I.DuracionMinutos,
        'Duracion mayor a 180 minutos; requiere revision.',
        SUSER_SNAME()
    FROM inserted AS I
    WHERE I.DuracionMinutos > 180;

    IF @@ROWCOUNT > 0
        PRINT 'ALERTA: se registro una atencion con duracion atipica. Revise dbo.AlertaAtencion.';
END;
GO

/* C. SUSTITUYE: en lugar de borrar al paciente, lo marca como inactivo. */
CREATE OR ALTER TRIGGER dbo.trg_Paciente_EvitarEliminacion
ON dbo.Paciente
INSTEAD OF DELETE
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE P
    SET P.Estado = 'I'
    FROM dbo.Paciente AS P
    INNER JOIN deleted AS D
        ON D.PacienteId = P.PacienteId;

    PRINT CONCAT('Se marcaron ', @@ROWCOUNT,
                 ' paciente(s) como inactivos. No se elimino nada.');
END;
GO

/* PRUEBA A: EST-003 está inactivo. Esperado: error 51001 y cero inserciones. */
BEGIN TRY
    INSERT INTO dbo.Atencion
        (PacienteId, EstablecimientoId, TipoAtencion,
         DuracionMinutos, ClasificacionDuracion)
    VALUES
        (1, 3, 'CONSULTA', 20, 'REGULAR');
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS NumeroError,
           ERROR_MESSAGE() AS MensajeError;
END CATCH;

SELECT COUNT(*) AS AtencionesEnEST003
FROM dbo.Atencion
WHERE EstablecimientoId = 3;
GO

/* PRUEBA B: 200 minutos se registra y deja una alerta.
   Se elimina la atención de prueba; la alerta queda como evidencia. */
DECLARE @Id INT;

INSERT INTO dbo.Atencion
    (PacienteId, EstablecimientoId, TipoAtencion,
     DuracionMinutos, ClasificacionDuracion)
VALUES
    (1, 1, 'CONSULTA', 200, 'PROLONGADA');

SET @Id = CONVERT(INT, SCOPE_IDENTITY());

SELECT AlertaId, AtencionId, DuracionMinutos,
       Motivo, EstadoRevision, UsuarioBD
FROM dbo.AlertaAtencion
WHERE AtencionId = @Id;

DELETE FROM dbo.Atencion
WHERE AtencionId = @Id;
GO

/* PRUEBA C: intentar borrar PAC-002.
   El registro debe permanecer, pero con Estado = 'I'.
   Se restaura a 'A' para los ejercicios 03 y 04. */
DELETE FROM dbo.Paciente
WHERE CodigoPaciente = 'PAC-002';

SELECT CodigoPaciente, Estado
FROM dbo.Paciente
WHERE CodigoPaciente = 'PAC-002';

UPDATE dbo.Paciente
SET Estado = 'A'
WHERE CodigoPaciente = 'PAC-002';
GO

/* COMPARACIÓN: misma regla aplicada por procedimiento y por trigger.
   El procedimiento devuelve 50036; el INSERT directo recibe 51001. */
DECLARE @A INT, @C VARCHAR(20), @M VARCHAR(300);

BEGIN TRY
    EXEC dbo.usp_RegistrarAtencion
        @PacienteId = 1,
        @EstablecimientoId = 3,
        @TipoAtencion = 'CONSULTA',
        @DuracionMinutos = 20,
        @AtencionId = @A OUTPUT,
        @Clasificacion = @C OUTPUT,
        @Mensaje = @M OUTPUT;
END TRY
BEGIN CATCH
    SELECT 'Procedimiento' AS Camino,
           ERROR_NUMBER() AS NumeroError,
           ERROR_MESSAGE() AS MensajeError;
END CATCH;

BEGIN TRY
    INSERT INTO dbo.Atencion
        (PacienteId, EstablecimientoId, TipoAtencion,
         DuracionMinutos, ClasificacionDuracion)
    VALUES
        (1, 3, 'CONSULTA', 20, 'REGULAR');
END TRY
BEGIN CATCH
    SELECT 'INSERT directo' AS Camino,
           ERROR_NUMBER() AS NumeroError,
           ERROR_MESSAGE() AS MensajeError;
END CATCH;
GO
