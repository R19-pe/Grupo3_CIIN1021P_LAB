/*
TEMA 03 - EJERCICIO 05
Respaldo FULL + DIFFERENTIAL, verificacion y restauracion real.
ADVERTENCIA: genera archivos .bak en la ruta de respaldo del servicio SQL Server.
No incluyas los .bak en GitHub.
*/

USE BDDataSaludTema01;
GO

/* Paso 1. Funcion para obtener la ruta configurada del servidor */
CREATE OR ALTER FUNCTION dbo.ufn_RutaRespaldo()
RETURNS NVARCHAR(260)
AS
BEGIN
    DECLARE @Ruta NVARCHAR(260) =
        CONVERT(NVARCHAR(260),
            COALESCE(
                SERVERPROPERTY('InstanceDefaultBackupPath'),
                SERVERPROPERTY('InstanceDefaultDataPath')
            )
        );

    IF @Ruta IS NOT NULL AND RIGHT(@Ruta, 1) NOT IN ('\', '/')
    BEGIN
        SET @Ruta = @Ruta + N'\';
    END;

    RETURN @Ruta;
END;
GO

SELECT
    dbo.ufn_RutaRespaldo() AS RutaRespaldo,
    SERVERPROPERTY('InstanceDefaultDataPath') AS RutaDatos;
GO

DROP TABLE IF EXISTS dbo.EvidenciaBackupTema03;
GO

CREATE TABLE dbo.EvidenciaBackupTema03(
    EvidenciaId INT IDENTITY(1,1)
        CONSTRAINT PK_EvidenciaBackupTema03 PRIMARY KEY,
    Descripcion VARCHAR(100) NOT NULL,
    FechaRegistro DATETIME2 NOT NULL
        CONSTRAINT DF_EvidenciaBackup_Fecha DEFAULT (SYSDATETIME())
);

INSERT INTO dbo.EvidenciaBackupTema03 (Descripcion)
VALUES ('1. Antes del FULL');
GO

/* Paso 2. Respaldo completo FULL */
DECLARE @RutaBackupFull NVARCHAR(260) = dbo.ufn_RutaRespaldo();
IF NULLIF(@RutaBackupFull, N'') IS NULL
BEGIN
    ;THROW 58002, 'No se pudo determinar la ruta de respaldo del servidor.', 1;
END;

DECLARE @ArchivoFull NVARCHAR(400) =
    @RutaBackupFull + N'BDDataSaludTema03_FULL.bak';

BACKUP DATABASE BDDataSaludTema01
TO DISK = @ArchivoFull
WITH INIT, CHECKSUM,
     NAME = N'DataSalud Tema 03 - FULL',
     STATS = 25;

SELECT @ArchivoFull AS ArchivoGenerado;
GO

-- Cambio posterior al FULL.
USE BDDataSaludTema01;
INSERT INTO dbo.EvidenciaBackupTema03 (Descripcion)
VALUES ('2. Despues del FULL');
GO

/* Paso 3. Respaldo diferencial */
DECLARE @RutaBackupDiff NVARCHAR(260) = dbo.ufn_RutaRespaldo();
IF NULLIF(@RutaBackupDiff, N'') IS NULL
BEGIN
    ;THROW 58002, 'No se pudo determinar la ruta de respaldo del servidor.', 1;
END;

DECLARE @ArchivoDiff NVARCHAR(400) =
    @RutaBackupDiff + N'BDDataSaludTema03_DIFF.bak';

BACKUP DATABASE BDDataSaludTema01
TO DISK = @ArchivoDiff
WITH DIFFERENTIAL, INIT, CHECKSUM,
     NAME = N'DataSalud Tema 03 - DIFF',
     STATS = 25;

SELECT @ArchivoDiff AS ArchivoGenerado;
GO

-- Cambio posterior al diferencial: no debe aparecer en la restauracion FULL + DIFF.
USE BDDataSaludTema01;
INSERT INTO dbo.EvidenciaBackupTema03 (Descripcion)
VALUES ('3. Despues del DIFF');
GO

/* Paso 4. Verificar los archivos y consultar el historial */
DECLARE @RutaVerificacion NVARCHAR(260) = dbo.ufn_RutaRespaldo();
DECLARE @FullVerificar NVARCHAR(400) =
    @RutaVerificacion + N'BDDataSaludTema03_FULL.bak';
DECLARE @DiffVerificar NVARCHAR(400) =
    @RutaVerificacion + N'BDDataSaludTema03_DIFF.bak';

RESTORE VERIFYONLY
FROM DISK = @FullVerificar
WITH CHECKSUM;

RESTORE VERIFYONLY
FROM DISK = @DiffVerificar
WITH CHECKSUM;

RESTORE FILELISTONLY
FROM DISK = @FullVerificar;
GO

SELECT TOP (10)
    bs.name AS Respaldo,
    CASE bs.type
        WHEN 'D' THEN 'FULL'
        WHEN 'I' THEN 'DIFFERENTIAL'
        WHEN 'L' THEN 'LOG'
        ELSE bs.type
    END AS Tipo,
    bs.backup_finish_date AS Fin,
    mf.physical_device_name AS Archivo
FROM msdb.dbo.backupset AS bs
INNER JOIN msdb.dbo.backupmediafamily AS mf
    ON mf.media_set_id = bs.media_set_id
WHERE bs.database_name = 'BDDataSaludTema01'
ORDER BY bs.backup_finish_date DESC;
GO

/* Paso 5. Restauracion real en una base de prueba, sin tocar la original */
USE master;
GO

IF DB_ID('BDDataSaludTema03_Restore') IS NOT NULL
BEGIN
    IF DATABASEPROPERTYEX('BDDataSaludTema03_Restore', 'Status') = 'ONLINE'
    BEGIN
        ALTER DATABASE BDDataSaludTema03_Restore
        SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    END;
    DROP DATABASE BDDataSaludTema03_Restore;
END;
GO

DECLARE @RutaRestore NVARCHAR(260) =
    BDDataSaludTema01.dbo.ufn_RutaRespaldo();

DECLARE @ArchivoRestoreFull NVARCHAR(400) =
    @RutaRestore + N'BDDataSaludTema03_FULL.bak';

DECLARE @ArchivoRestoreDiff NVARCHAR(400) =
    @RutaRestore + N'BDDataSaludTema03_DIFF.bak';

DECLARE @RutaDatos NVARCHAR(260) =
    CONVERT(NVARCHAR(260), SERVERPROPERTY('InstanceDefaultDataPath'));

-- En instalaciones donde InstanceDefaultDataPath no esta definido,
-- se obtiene la carpeta a partir del archivo de datos actual.
IF NULLIF(@RutaDatos, N'') IS NULL
BEGIN
    SELECT TOP (1)
        @RutaDatos =
            LEFT(
                physical_name,
                LEN(physical_name) - CHARINDEX('\', REVERSE(physical_name)) + 1
            )
    FROM sys.master_files
    WHERE database_id = DB_ID('BDDataSaludTema01')
      AND type_desc = 'ROWS'
    ORDER BY file_id;
END;

IF NULLIF(@RutaDatos, N'') IS NULL
BEGIN
    ;THROW 58003, 'No se pudo determinar la ruta de datos para la restauracion.', 1;
END;

IF RIGHT(@RutaDatos, 1) NOT IN ('\', '/')
BEGIN
    SET @RutaDatos = @RutaDatos + N'\';
END;

DECLARE @Mdf NVARCHAR(400) =
    @RutaDatos + N'BDDataSaludTema03_Restore.mdf';

DECLARE @Ldf NVARCHAR(400) =
    @RutaDatos + N'BDDataSaludTema03_Restore_log.ldf';

DECLARE @LogicoDatos SYSNAME;
DECLARE @LogicoLog SYSNAME;

SELECT @LogicoDatos = name
FROM BDDataSaludTema01.sys.database_files
WHERE type_desc = 'ROWS';

SELECT @LogicoLog = name
FROM BDDataSaludTema01.sys.database_files
WHERE type_desc = 'LOG';

-- 5a. Restaurar FULL con NORECOVERY para aplicar luego el diferencial.
RESTORE DATABASE BDDataSaludTema03_Restore
FROM DISK = @ArchivoRestoreFull
WITH
    MOVE @LogicoDatos TO @Mdf,
    MOVE @LogicoLog TO @Ldf,
    NORECOVERY,
    STATS = 25;

-- 5b. Aplicar DIFF y dejar la base restaurada disponible.
RESTORE DATABASE BDDataSaludTema03_Restore
FROM DISK = @ArchivoRestoreDiff
WITH RECOVERY, STATS = 25;
GO

SELECT
    'Original' AS Base,
    EvidenciaId,
    Descripcion
FROM BDDataSaludTema01.dbo.EvidenciaBackupTema03

UNION ALL

SELECT
    'Restaurada' AS Base,
    EvidenciaId,
    Descripcion
FROM BDDataSaludTema03_Restore.dbo.EvidenciaBackupTema03
ORDER BY Base, EvidenciaId;
GO

/* Paso 6. Procedimiento de respaldo programado:
   FULL los domingos y DIFFERENTIAL los demas dias. */
USE BDDataSaludTema01;
GO

CREATE OR ALTER PROCEDURE dbo.usp_RespaldoProgramado
    @TipoForzado VARCHAR(4) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE
        @Tipo VARCHAR(4) = @TipoForzado,
        @Archivo NVARCHAR(400),
        @Ruta NVARCHAR(260);

    SET @Ruta = dbo.ufn_RutaRespaldo();

    IF NULLIF(@Ruta, N'') IS NULL
    BEGIN
        ;THROW 58002, 'No se pudo determinar la ruta de respaldo del servidor.', 1;
    END;

    IF @Tipo IS NULL
    BEGIN
        SET @Tipo =
            CASE
                WHEN DATEDIFF(DAY, '19000107', SYSDATETIME()) % 7 = 0
                    THEN 'FULL'
                ELSE 'DIFF'
            END;
    END;

    IF @Tipo NOT IN ('FULL', 'DIFF')
    BEGIN
        ;THROW 58001, 'Tipo de respaldo no valido. Use FULL o DIFF.', 1;
    END;

    SET @Archivo =
        @Ruta + N'BDDataSalud_' + @Tipo + N'_'
        + CONVERT(NCHAR(8), SYSDATETIME(), 112) + N'.bak';

    IF @Tipo = 'FULL'
    BEGIN
        BACKUP DATABASE BDDataSaludTema01
        TO DISK = @Archivo
        WITH INIT, CHECKSUM, STATS = 25;
    END
    ELSE
    BEGIN
        BACKUP DATABASE BDDataSaludTema01
        TO DISK = @Archivo
        WITH DIFFERENTIAL, INIT, CHECKSUM, STATS = 25;
    END;

    SELECT @Tipo AS TipoRespaldo, @Archivo AS Archivo;
END;
GO

EXEC dbo.usp_RespaldoProgramado;
EXEC dbo.usp_RespaldoProgramado @TipoForzado = 'FULL';

BEGIN TRY
    EXEC dbo.usp_RespaldoProgramado @TipoForzado = 'LOG';
END TRY
BEGIN CATCH
    SELECT
        ERROR_NUMBER() AS NumeroError,
        ERROR_MESSAGE() AS MensajeError;
END CATCH;
GO
