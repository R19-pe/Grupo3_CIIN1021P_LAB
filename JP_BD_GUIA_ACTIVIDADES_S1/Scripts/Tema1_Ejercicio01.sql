/* ============================================================
   TEMA 01 - EJERCICIO 01
   VALIDACION CON BLOQUES T-SQL Y WHILE

   ADVERTENCIA: este script elimina y vuelve a crear la base
   BDDataSaludTema01 si ya existe. Ejecutarlo SOLO al iniciar.
   No volver a ejecutar este archivo completo despues de avanzar
   a los ejercicios 02-06, porque se perderan los objetos y datos.
   ============================================================ */

/* PASO 1. CREAR LA BASE DE DATOS */
USE master;
GO

IF DB_ID('BDDataSaludTema01') IS NOT NULL
BEGIN
    ALTER DATABASE BDDataSaludTema01 SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE BDDataSaludTema01;
END;
GO

CREATE DATABASE BDDataSaludTema01;
GO
USE BDDataSaludTema01;
GO

/* PASO 2. CREAR LAS TABLAS */
CREATE TABLE dbo.Paciente(
    PacienteId INT IDENTITY(1,1)
        CONSTRAINT PK_Paciente PRIMARY KEY,
    CodigoPaciente VARCHAR(20) NOT NULL,
    Estado CHAR(1) NOT NULL
        CONSTRAINT DF_Paciente_Estado DEFAULT ('A'),
    CONSTRAINT UQ_Paciente_Codigo UNIQUE (CodigoPaciente),
    CONSTRAINT CK_Paciente_Estado CHECK (Estado IN ('A','I'))
);
GO

CREATE TABLE dbo.EstablecimientoSalud(
    EstablecimientoId INT IDENTITY(1,1)
        CONSTRAINT PK_EstablecimientoSalud PRIMARY KEY,
    CodigoEstablecimiento VARCHAR(20) NOT NULL,
    Nombre VARCHAR(100) NOT NULL,
    Provincia VARCHAR(60) NOT NULL,
    Estado CHAR(1) NOT NULL
        CONSTRAINT DF_Establecimiento_Estado DEFAULT ('A'),
    CONSTRAINT UQ_Establecimiento_Codigo UNIQUE (CodigoEstablecimiento),
    CONSTRAINT CK_Establecimiento_Estado CHECK (Estado IN ('A','I'))
);
GO

CREATE TABLE dbo.Atencion(
    AtencionId INT IDENTITY(1,1)
        CONSTRAINT PK_Atencion PRIMARY KEY,
    PacienteId INT NOT NULL,
    EstablecimientoId INT NOT NULL,
    TipoAtencion VARCHAR(30) NOT NULL,
    DuracionMinutos INT NOT NULL,
    ClasificacionDuracion VARCHAR(20) NOT NULL,
    FechaAtencion DATETIME2 NOT NULL
        CONSTRAINT DF_Atencion_Fecha DEFAULT (SYSDATETIME()),
    CONSTRAINT FK_Atencion_Paciente
        FOREIGN KEY (PacienteId) REFERENCES dbo.Paciente(PacienteId),
    CONSTRAINT FK_Atencion_Establecimiento
        FOREIGN KEY (EstablecimientoId)
        REFERENCES dbo.EstablecimientoSalud(EstablecimientoId),
    CONSTRAINT CK_Atencion_Duracion CHECK (DuracionMinutos > 0),
    CONSTRAINT CK_Atencion_Tipo
        CHECK (TipoAtencion IN ('CONSULTA','CONTROL','VACUNACION')),
    CONSTRAINT CK_Atencion_Clasificacion
        CHECK (ClasificacionDuracion IN ('CORTA','REGULAR','PROLONGADA'))
);
GO

/* PASO 3. INSERTAR DATOS SINTETICOS */
INSERT INTO dbo.Paciente(CodigoPaciente, Estado)
VALUES ('PAC-001','A'), ('PAC-002','A'), ('PAC-003','I');
GO

INSERT INTO dbo.EstablecimientoSalud
    (CodigoEstablecimiento, Nombre, Provincia, Estado)
VALUES
    ('EST-001','Centro de Salud Norte','Trujillo','A'),
    ('EST-002','Puesto de Salud Esperanza','Trujillo','A'),
    ('EST-003','Centro de Salud Temporal','Trujillo','I');
GO

SELECT PacienteId, CodigoPaciente, Estado FROM dbo.Paciente;
SELECT EstablecimientoId, CodigoEstablecimiento, Estado
FROM dbo.EstablecimientoSalud;
GO

/* PASOS 4 Y 5. VALIDAR LOS DATOS CON IF / ELSE IF / CASE
   Se ejecutan los casos de prueba indicados en la guia.
   Los resultados se muestran en conjuntos separados. */

/* CASO 1: Registro valido: debe resultar VALIDO - REGULAR */
DECLARE @PacienteId INT = 1;
DECLARE @EstablecimientoId INT = 1;
DECLARE @TipoAtencion VARCHAR(30) = 'CONSULTA';
DECLARE @DuracionMinutos INT = 20;
DECLARE @EstadoValidacion VARCHAR(15);
DECLARE @Clasificacion VARCHAR(20);
DECLARE @Mensaje VARCHAR(250);

SET @EstadoValidacion = 'VALIDO';
SET @Clasificacion = NULL;
SET @Mensaje = NULL;

IF @PacienteId IS NULL
   OR NOT EXISTS
      (SELECT 1 FROM dbo.Paciente
       WHERE PacienteId = @PacienteId AND Estado = 'A')
BEGIN
    SET @EstadoValidacion = 'INVALIDO';
    SET @Mensaje = 'El paciente no existe o se encuentra inactivo.';
END
ELSE IF @EstablecimientoId IS NULL
   OR NOT EXISTS
      (SELECT 1 FROM dbo.EstablecimientoSalud
       WHERE EstablecimientoId = @EstablecimientoId AND Estado = 'A')
BEGIN
    SET @EstadoValidacion = 'INVALIDO';
    SET @Mensaje = 'El establecimiento no existe o esta inactivo.';
END
ELSE IF @TipoAtencion IS NULL OR LTRIM(RTRIM(@TipoAtencion)) = ''
BEGIN
    SET @EstadoValidacion = 'INVALIDO';
    SET @Mensaje = 'El tipo de atencion es obligatorio.';
END
ELSE IF @TipoAtencion NOT IN ('CONSULTA','CONTROL','VACUNACION')
BEGIN
    SET @EstadoValidacion = 'INVALIDO';
    SET @Mensaje = 'El tipo de atencion indicado no es valido.';
END
ELSE IF @DuracionMinutos IS NULL OR @DuracionMinutos <= 0
BEGIN
    SET @EstadoValidacion = 'INVALIDO';
    SET @Mensaje = 'La duracion debe ser mayor que cero.';
END
ELSE
BEGIN
    SET @Clasificacion =
        CASE
            WHEN @DuracionMinutos BETWEEN 1 AND 15 THEN 'CORTA'
            WHEN @DuracionMinutos BETWEEN 16 AND 30 THEN 'REGULAR'
            ELSE 'PROLONGADA'
        END;
    SET @Mensaje = 'Los datos de la atencion son validos.';
END;

SELECT
    '1' AS Caso,
    @PacienteId AS PacienteId,
    @EstablecimientoId AS EstablecimientoId,
    @TipoAtencion AS TipoAtencion,
    @DuracionMinutos AS DuracionMinutos,
    @EstadoValidacion AS EstadoValidacion,
    @Clasificacion AS Clasificacion,
    @Mensaje AS Mensaje;
GO

/* CASO 2: Paciente inactivo: debe resultar INVALIDO */
DECLARE @PacienteId INT = 3;
DECLARE @EstablecimientoId INT = 1;
DECLARE @TipoAtencion VARCHAR(30) = 'CONSULTA';
DECLARE @DuracionMinutos INT = 20;
DECLARE @EstadoValidacion VARCHAR(15);
DECLARE @Clasificacion VARCHAR(20);
DECLARE @Mensaje VARCHAR(250);

SET @EstadoValidacion = 'VALIDO';
SET @Clasificacion = NULL;
SET @Mensaje = NULL;

IF @PacienteId IS NULL
   OR NOT EXISTS
      (SELECT 1 FROM dbo.Paciente
       WHERE PacienteId = @PacienteId AND Estado = 'A')
BEGIN
    SET @EstadoValidacion = 'INVALIDO';
    SET @Mensaje = 'El paciente no existe o se encuentra inactivo.';
END
ELSE IF @EstablecimientoId IS NULL
   OR NOT EXISTS
      (SELECT 1 FROM dbo.EstablecimientoSalud
       WHERE EstablecimientoId = @EstablecimientoId AND Estado = 'A')
BEGIN
    SET @EstadoValidacion = 'INVALIDO';
    SET @Mensaje = 'El establecimiento no existe o esta inactivo.';
END
ELSE IF @TipoAtencion IS NULL OR LTRIM(RTRIM(@TipoAtencion)) = ''
BEGIN
    SET @EstadoValidacion = 'INVALIDO';
    SET @Mensaje = 'El tipo de atencion es obligatorio.';
END
ELSE IF @TipoAtencion NOT IN ('CONSULTA','CONTROL','VACUNACION')
BEGIN
    SET @EstadoValidacion = 'INVALIDO';
    SET @Mensaje = 'El tipo de atencion indicado no es valido.';
END
ELSE IF @DuracionMinutos IS NULL OR @DuracionMinutos <= 0
BEGIN
    SET @EstadoValidacion = 'INVALIDO';
    SET @Mensaje = 'La duracion debe ser mayor que cero.';
END
ELSE
BEGIN
    SET @Clasificacion =
        CASE
            WHEN @DuracionMinutos BETWEEN 1 AND 15 THEN 'CORTA'
            WHEN @DuracionMinutos BETWEEN 16 AND 30 THEN 'REGULAR'
            ELSE 'PROLONGADA'
        END;
    SET @Mensaje = 'Los datos de la atencion son validos.';
END;

SELECT
    '2' AS Caso,
    @PacienteId AS PacienteId,
    @EstablecimientoId AS EstablecimientoId,
    @TipoAtencion AS TipoAtencion,
    @DuracionMinutos AS DuracionMinutos,
    @EstadoValidacion AS EstadoValidacion,
    @Clasificacion AS Clasificacion,
    @Mensaje AS Mensaje;
GO

/* CASO 3: Establecimiento inactivo: debe resultar INVALIDO */
DECLARE @PacienteId INT = 1;
DECLARE @EstablecimientoId INT = 3;
DECLARE @TipoAtencion VARCHAR(30) = 'CONSULTA';
DECLARE @DuracionMinutos INT = 20;
DECLARE @EstadoValidacion VARCHAR(15);
DECLARE @Clasificacion VARCHAR(20);
DECLARE @Mensaje VARCHAR(250);

SET @EstadoValidacion = 'VALIDO';
SET @Clasificacion = NULL;
SET @Mensaje = NULL;

IF @PacienteId IS NULL
   OR NOT EXISTS
      (SELECT 1 FROM dbo.Paciente
       WHERE PacienteId = @PacienteId AND Estado = 'A')
BEGIN
    SET @EstadoValidacion = 'INVALIDO';
    SET @Mensaje = 'El paciente no existe o se encuentra inactivo.';
END
ELSE IF @EstablecimientoId IS NULL
   OR NOT EXISTS
      (SELECT 1 FROM dbo.EstablecimientoSalud
       WHERE EstablecimientoId = @EstablecimientoId AND Estado = 'A')
BEGIN
    SET @EstadoValidacion = 'INVALIDO';
    SET @Mensaje = 'El establecimiento no existe o esta inactivo.';
END
ELSE IF @TipoAtencion IS NULL OR LTRIM(RTRIM(@TipoAtencion)) = ''
BEGIN
    SET @EstadoValidacion = 'INVALIDO';
    SET @Mensaje = 'El tipo de atencion es obligatorio.';
END
ELSE IF @TipoAtencion NOT IN ('CONSULTA','CONTROL','VACUNACION')
BEGIN
    SET @EstadoValidacion = 'INVALIDO';
    SET @Mensaje = 'El tipo de atencion indicado no es valido.';
END
ELSE IF @DuracionMinutos IS NULL OR @DuracionMinutos <= 0
BEGIN
    SET @EstadoValidacion = 'INVALIDO';
    SET @Mensaje = 'La duracion debe ser mayor que cero.';
END
ELSE
BEGIN
    SET @Clasificacion =
        CASE
            WHEN @DuracionMinutos BETWEEN 1 AND 15 THEN 'CORTA'
            WHEN @DuracionMinutos BETWEEN 16 AND 30 THEN 'REGULAR'
            ELSE 'PROLONGADA'
        END;
    SET @Mensaje = 'Los datos de la atencion son validos.';
END;

SELECT
    '3' AS Caso,
    @PacienteId AS PacienteId,
    @EstablecimientoId AS EstablecimientoId,
    @TipoAtencion AS TipoAtencion,
    @DuracionMinutos AS DuracionMinutos,
    @EstadoValidacion AS EstadoValidacion,
    @Clasificacion AS Clasificacion,
    @Mensaje AS Mensaje;
GO

/* CASO 4: Duracion cero: debe resultar INVALIDO */
DECLARE @PacienteId INT = 1;
DECLARE @EstablecimientoId INT = 1;
DECLARE @TipoAtencion VARCHAR(30) = 'CONSULTA';
DECLARE @DuracionMinutos INT = 0;
DECLARE @EstadoValidacion VARCHAR(15);
DECLARE @Clasificacion VARCHAR(20);
DECLARE @Mensaje VARCHAR(250);

SET @EstadoValidacion = 'VALIDO';
SET @Clasificacion = NULL;
SET @Mensaje = NULL;

IF @PacienteId IS NULL
   OR NOT EXISTS
      (SELECT 1 FROM dbo.Paciente
       WHERE PacienteId = @PacienteId AND Estado = 'A')
BEGIN
    SET @EstadoValidacion = 'INVALIDO';
    SET @Mensaje = 'El paciente no existe o se encuentra inactivo.';
END
ELSE IF @EstablecimientoId IS NULL
   OR NOT EXISTS
      (SELECT 1 FROM dbo.EstablecimientoSalud
       WHERE EstablecimientoId = @EstablecimientoId AND Estado = 'A')
BEGIN
    SET @EstadoValidacion = 'INVALIDO';
    SET @Mensaje = 'El establecimiento no existe o esta inactivo.';
END
ELSE IF @TipoAtencion IS NULL OR LTRIM(RTRIM(@TipoAtencion)) = ''
BEGIN
    SET @EstadoValidacion = 'INVALIDO';
    SET @Mensaje = 'El tipo de atencion es obligatorio.';
END
ELSE IF @TipoAtencion NOT IN ('CONSULTA','CONTROL','VACUNACION')
BEGIN
    SET @EstadoValidacion = 'INVALIDO';
    SET @Mensaje = 'El tipo de atencion indicado no es valido.';
END
ELSE IF @DuracionMinutos IS NULL OR @DuracionMinutos <= 0
BEGIN
    SET @EstadoValidacion = 'INVALIDO';
    SET @Mensaje = 'La duracion debe ser mayor que cero.';
END
ELSE
BEGIN
    SET @Clasificacion =
        CASE
            WHEN @DuracionMinutos BETWEEN 1 AND 15 THEN 'CORTA'
            WHEN @DuracionMinutos BETWEEN 16 AND 30 THEN 'REGULAR'
            ELSE 'PROLONGADA'
        END;
    SET @Mensaje = 'Los datos de la atencion son validos.';
END;

SELECT
    '4' AS Caso,
    @PacienteId AS PacienteId,
    @EstablecimientoId AS EstablecimientoId,
    @TipoAtencion AS TipoAtencion,
    @DuracionMinutos AS DuracionMinutos,
    @EstadoValidacion AS EstadoValidacion,
    @Clasificacion AS Clasificacion,
    @Mensaje AS Mensaje;
GO

/* CASO 5: Tipo no permitido: debe resultar INVALIDO */
DECLARE @PacienteId INT = 1;
DECLARE @EstablecimientoId INT = 1;
DECLARE @TipoAtencion VARCHAR(30) = 'LABORATORIO';
DECLARE @DuracionMinutos INT = 20;
DECLARE @EstadoValidacion VARCHAR(15);
DECLARE @Clasificacion VARCHAR(20);
DECLARE @Mensaje VARCHAR(250);

SET @EstadoValidacion = 'VALIDO';
SET @Clasificacion = NULL;
SET @Mensaje = NULL;

IF @PacienteId IS NULL
   OR NOT EXISTS
      (SELECT 1 FROM dbo.Paciente
       WHERE PacienteId = @PacienteId AND Estado = 'A')
BEGIN
    SET @EstadoValidacion = 'INVALIDO';
    SET @Mensaje = 'El paciente no existe o se encuentra inactivo.';
END
ELSE IF @EstablecimientoId IS NULL
   OR NOT EXISTS
      (SELECT 1 FROM dbo.EstablecimientoSalud
       WHERE EstablecimientoId = @EstablecimientoId AND Estado = 'A')
BEGIN
    SET @EstadoValidacion = 'INVALIDO';
    SET @Mensaje = 'El establecimiento no existe o esta inactivo.';
END
ELSE IF @TipoAtencion IS NULL OR LTRIM(RTRIM(@TipoAtencion)) = ''
BEGIN
    SET @EstadoValidacion = 'INVALIDO';
    SET @Mensaje = 'El tipo de atencion es obligatorio.';
END
ELSE IF @TipoAtencion NOT IN ('CONSULTA','CONTROL','VACUNACION')
BEGIN
    SET @EstadoValidacion = 'INVALIDO';
    SET @Mensaje = 'El tipo de atencion indicado no es valido.';
END
ELSE IF @DuracionMinutos IS NULL OR @DuracionMinutos <= 0
BEGIN
    SET @EstadoValidacion = 'INVALIDO';
    SET @Mensaje = 'La duracion debe ser mayor que cero.';
END
ELSE
BEGIN
    SET @Clasificacion =
        CASE
            WHEN @DuracionMinutos BETWEEN 1 AND 15 THEN 'CORTA'
            WHEN @DuracionMinutos BETWEEN 16 AND 30 THEN 'REGULAR'
            ELSE 'PROLONGADA'
        END;
    SET @Mensaje = 'Los datos de la atencion son validos.';
END;

SELECT
    '5' AS Caso,
    @PacienteId AS PacienteId,
    @EstablecimientoId AS EstablecimientoId,
    @TipoAtencion AS TipoAtencion,
    @DuracionMinutos AS DuracionMinutos,
    @EstadoValidacion AS EstadoValidacion,
    @Clasificacion AS Clasificacion,
    @Mensaje AS Mensaje;
GO
/* CASO 6. PROBAR LOS LIMITES 15, 16, 30 Y 31 MINUTOS */
SELECT
    V.Minutos,
    CASE
        WHEN V.Minutos BETWEEN 1 AND 15 THEN 'CORTA'
        WHEN V.Minutos BETWEEN 16 AND 30 THEN 'REGULAR'
        ELSE 'PROLONGADA'
    END AS ClasificacionEsperada
FROM (VALUES (15),(16),(30),(31)) AS V(Minutos)
ORDER BY V.Minutos;
GO

/* PASO 6. REPETIR LA CLASIFICACION CON WHILE */
DECLARE @Minutos INT = 10;

WHILE @Minutos <= 40
BEGIN
    PRINT CONCAT(
        @Minutos, ' min -> ',
        CASE
            WHEN @Minutos BETWEEN 1 AND 15 THEN 'CORTA'
            WHEN @Minutos BETWEEN 16 AND 30 THEN 'REGULAR'
            ELSE 'PROLONGADA'
        END
    );

    SET @Minutos = @Minutos + 10;
END;
GO

/* FIN EJERCICIO 01 */
