/*
TEMA 03 - EJERCICIO 03
Proteccion de datos sensibles y registro de cada consulta.
REQUIERE ejecutar el Ejercicio 02 para disponer de los roles y logins.
*/

USE BDDataSaludTema01;
GO

DROP PROCEDURE IF EXISTS dbo.usp_ConsultarDetalleClinico;
DROP TABLE IF EXISTS dbo.LogAccesoPaciente;
DROP TABLE IF EXISTS dbo.DetalleClinicoRestringido;
GO

CREATE TABLE dbo.DetalleClinicoRestringido(
    DetalleClinicoId INT IDENTITY(1,1)
        CONSTRAINT PK_DetalleClinicoRestringido PRIMARY KEY,
    PacienteId INT NOT NULL
        CONSTRAINT FK_DetalleClinico_Paciente
        REFERENCES dbo.Paciente(PacienteId),
    NivelRiesgo VARCHAR(10) NOT NULL
        CONSTRAINT CK_DetalleClinico_Riesgo
        CHECK (NivelRiesgo IN ('BAJO','MEDIO','ALTO')),
    Diagnostico VARCHAR(100) NOT NULL,
    FechaRegistro DATE NOT NULL
        CONSTRAINT DF_DetalleClinico_Fecha
        DEFAULT (CAST(SYSDATETIME() AS DATE))
);

CREATE TABLE dbo.LogAccesoPaciente(
    LogId BIGINT IDENTITY(1,1)
        CONSTRAINT PK_LogAccesoPaciente PRIMARY KEY,
    Usuario NVARCHAR(128) NOT NULL,
    FechaAcceso DATETIME2 NOT NULL
        CONSTRAINT DF_LogAcceso_Fecha DEFAULT (SYSDATETIME()),
    AccionRealizada VARCHAR(60) NOT NULL,
    PacienteId INT NULL
);
GO

INSERT INTO dbo.DetalleClinicoRestringido (PacienteId, NivelRiesgo, Diagnostico)
VALUES
    (1, 'BAJO', 'Control preventivo (dato sintetico)'),
    (2, 'MEDIO', 'Seguimiento de vacunacion (dato sintetico)'),
    (3, 'ALTO', 'Evaluacion pendiente (dato sintetico)');
GO

/* R1. El analista solo puede consultar columnas no sensibles. */
GRANT SELECT ON dbo.DetalleClinicoRestringido
    (PacienteId, NivelRiesgo, FechaRegistro)
TO rol_analista;
DENY SELECT ON dbo.DetalleClinicoRestringido
    (Diagnostico)
TO rol_analista;
GO

/* R2. El auditor no accede a la tabla de detalle clinico. */
DENY SELECT ON dbo.DetalleClinicoRestringido TO rol_auditor;
GO

/* R3. Cada consulta administrativa queda registrada antes de devolver el detalle. */
CREATE OR ALTER PROCEDURE dbo.usp_ConsultarDetalleClinico
    @CodigoPaciente VARCHAR(20)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @PacienteId INT;

    SELECT @PacienteId = PacienteId
    FROM dbo.Paciente
    WHERE CodigoPaciente = @CodigoPaciente;

    IF @PacienteId IS NULL
    BEGIN
        ;THROW 57001, 'El codigo de paciente indicado no existe.', 1;
    END;

    INSERT INTO dbo.LogAccesoPaciente
        (Usuario, AccionRealizada, PacienteId)
    VALUES
        (SUSER_SNAME(), 'CONSULTA DETALLE CLINICO', @PacienteId);

    SELECT
        D.PacienteId,
        P.CodigoPaciente,
        D.NivelRiesgo,
        D.Diagnostico,
        D.FechaRegistro
    FROM dbo.DetalleClinicoRestringido AS D
    INNER JOIN dbo.Paciente AS P
        ON P.PacienteId = D.PacienteId
    WHERE D.PacienteId = @PacienteId;
END;
GO

/* R4. El administrador tampoco lee directamente: usa el procedimiento. */
DENY SELECT ON dbo.DetalleClinicoRestringido TO rol_administrador;
GRANT EXECUTE ON dbo.usp_ConsultarDetalleClinico TO rol_administrador;
GO

/* Casos de prueba */
PRINT 'CASO 1 - ANALISTA: COLUMNAS PERMITIDAS';
EXECUTE AS LOGIN = 'login_analista';
SELECT PacienteId, NivelRiesgo, FechaRegistro
FROM dbo.DetalleClinicoRestringido;

PRINT 'CASO 2 - ANALISTA: COLUMNA DIAGNOSTICO DENEGADA';
BEGIN TRY
    SELECT PacienteId, Diagnostico
    FROM dbo.DetalleClinicoRestringido;
END TRY
BEGIN CATCH
    SELECT 'Caso 2' AS Caso,
           ERROR_NUMBER() AS NumeroError,
           ERROR_MESSAGE() AS MensajeError;
END CATCH;
REVERT;
GO

PRINT 'CASO 3 - AUDITOR: TABLA COMPLETA DENEGADA';
EXECUTE AS LOGIN = 'login_auditor';
BEGIN TRY
    SELECT TOP (1) PacienteId
    FROM dbo.DetalleClinicoRestringido;
END TRY
BEGIN CATCH
    SELECT 'Caso 3' AS Caso,
           ERROR_NUMBER() AS NumeroError,
           ERROR_MESSAGE() AS MensajeError;
END CATCH;
REVERT;
GO

PRINT 'CASO 4 - ADMINISTRADOR: SELECT DIRECTO DENEGADO Y PROCEDIMIENTO PERMITIDO';
EXECUTE AS LOGIN = 'login_administrador';
BEGIN TRY
    SELECT *
    FROM dbo.DetalleClinicoRestringido;
END TRY
BEGIN CATCH
    SELECT 'Caso 4' AS Caso,
           ERROR_NUMBER() AS NumeroError,
           ERROR_MESSAGE() AS MensajeError;
END CATCH;

EXEC dbo.usp_ConsultarDetalleClinico
    @CodigoPaciente = 'PAC-002';

PRINT 'CASO 5 - PACIENTE INEXISTENTE';
BEGIN TRY
    EXEC dbo.usp_ConsultarDetalleClinico
        @CodigoPaciente = 'PAC-999';
END TRY
BEGIN CATCH
    SELECT 'Caso 5' AS Caso,
           ERROR_NUMBER() AS NumeroError,
           ERROR_MESSAGE() AS MensajeError;
END CATCH;
REVERT;
GO

PRINT 'CASO 6 - LOG DE ACCESOS';
SELECT LogId, Usuario, AccionRealizada, PacienteId
FROM dbo.LogAccesoPaciente
ORDER BY LogId;
GO
