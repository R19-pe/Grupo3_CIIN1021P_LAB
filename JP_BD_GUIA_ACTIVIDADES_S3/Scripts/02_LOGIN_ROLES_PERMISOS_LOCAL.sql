/* ARCHIVO LOCAL: contiene claves sinteticas de laboratorio indicadas por la guia.
   No subir este archivo al repositorio. Esta excluido en .gitignore. */
/*
TEMA 03 - EJERCICIO 02
Login, usuario, roles y permisos.
REQUIERE ejecutar antes el Ejercicio 01.
*/

USE BDDataSaludTema01;
GO

/* Reinicio controlado del ejercicio: usuarios/roles antes que logins. */
DROP USER IF EXISTS usuario_analista;
DROP USER IF EXISTS usuario_auditor;
DROP USER IF EXISTS usuario_administrador;

DROP ROLE IF EXISTS rol_lectura_general;
DROP ROLE IF EXISTS rol_analista;
DROP ROLE IF EXISTS rol_auditor;
DROP ROLE IF EXISTS rol_administrador;
GO

USE master;
GO
IF SUSER_ID('login_analista') IS NOT NULL DROP LOGIN login_analista;
IF SUSER_ID('login_auditor') IS NOT NULL DROP LOGIN login_auditor;
IF SUSER_ID('login_administrador') IS NOT NULL DROP LOGIN login_administrador;
GO

/* Crea los logins a nivel servidor. Las claves son SOLO para el laboratorio local. */
CREATE LOGIN login_analista
WITH PASSWORD = 'DataSalud#Analista26', CHECK_POLICY = ON;
CREATE LOGIN login_auditor
WITH PASSWORD = 'DataSalud#Auditor26', CHECK_POLICY = ON;
CREATE LOGIN login_administrador
WITH PASSWORD = 'DataSalud#Admin2026', CHECK_POLICY = ON;
GO

USE BDDataSaludTema01;
GO
CREATE USER usuario_analista FOR LOGIN login_analista;
CREATE USER usuario_auditor FOR LOGIN login_auditor;
CREATE USER usuario_administrador FOR LOGIN login_administrador;
GO

/* Roles y membresias */
CREATE ROLE rol_analista;
CREATE ROLE rol_auditor;
CREATE ROLE rol_administrador;
GO

ALTER ROLE rol_analista ADD MEMBER usuario_analista;
ALTER ROLE rol_auditor ADD MEMBER usuario_auditor;
ALTER ROLE rol_administrador ADD MEMBER usuario_administrador;
GO

/* Permisos por perfil: principio de minimo privilegio */
GRANT SELECT ON dbo.Atencion TO rol_analista;

GRANT SELECT ON dbo.Atencion TO rol_auditor;
GRANT SELECT ON dbo.AuditoriaAtencion TO rol_auditor;
DENY INSERT, UPDATE, DELETE ON dbo.Atencion TO rol_auditor;

GRANT SELECT, INSERT, UPDATE, DELETE ON dbo.Atencion TO rol_administrador;
GRANT SELECT ON dbo.AuditoriaAtencion TO rol_administrador;
GRANT SELECT ON dbo.StockVacuna TO rol_administrador;
GRANT EXECUTE ON dbo.usp_DispensarVacuna TO rol_administrador;
GO

/* Pruebas del analista y del auditor */
EXECUTE AS LOGIN = 'login_analista';
SELECT SUSER_SNAME() AS LoginActual, USER_NAME() AS UsuarioActual;
SELECT TOP (3) AtencionId, TipoAtencion, DuracionMinutos
FROM dbo.Atencion
ORDER BY AtencionId;

BEGIN TRY
    DELETE FROM dbo.Atencion WHERE AtencionId = -1;
END TRY
BEGIN CATCH
    SELECT 'analista: DELETE' AS Prueba,
           ERROR_NUMBER() AS NumeroError,
           ERROR_MESSAGE() AS MensajeError;
END CATCH;
REVERT;
GO

EXECUTE AS LOGIN = 'login_auditor';
SELECT COUNT(*) AS FilasAuditoriaVisibles
FROM dbo.AuditoriaAtencion;

BEGIN TRY
    UPDATE dbo.Atencion
    SET DuracionMinutos = 99
    WHERE AtencionId = -1;
END TRY
BEGIN CATCH
    SELECT 'auditor: UPDATE' AS Prueba,
           ERROR_NUMBER() AS NumeroError,
           ERROR_MESSAGE() AS MensajeError;
END CATCH;
REVERT;
GO

SELECT SUSER_SNAME() AS DebeSerTuLogin;
GO

/* DENY gana sobre GRANT; REVOKE retira DENY/GRANT pero no niega por si mismo. */
CREATE ROLE rol_lectura_general;
GRANT SELECT ON SCHEMA::dbo TO rol_lectura_general;
ALTER ROLE rol_lectura_general ADD MEMBER usuario_analista;
GO

EXECUTE AS LOGIN = 'login_analista';
SELECT COUNT(*) AS AuditoriaLeidaPorAnalista
FROM dbo.AuditoriaAtencion;
REVERT;
GO

DENY SELECT ON dbo.AuditoriaAtencion TO rol_analista;
GO

EXECUTE AS LOGIN = 'login_analista';
BEGIN TRY
    SELECT COUNT(*) AS AuditoriaLeidaPorAnalista
    FROM dbo.AuditoriaAtencion;
END TRY
BEGIN CATCH
    SELECT 'con DENY' AS Prueba,
           ERROR_NUMBER() AS NumeroError,
           ERROR_MESSAGE() AS MensajeError;
END CATCH;
REVERT;
GO

REVOKE SELECT ON dbo.AuditoriaAtencion FROM rol_analista;
GO

EXECUTE AS LOGIN = 'login_analista';
SELECT COUNT(*) AS AuditoriaLeidaPorAnalista
FROM dbo.AuditoriaAtencion;
REVERT;
GO

ALTER ROLE rol_lectura_general DROP MEMBER usuario_analista;
DROP ROLE rol_lectura_general;
DENY SELECT ON dbo.AuditoriaAtencion TO rol_analista;
GO

/* El administrador solo modifica stock mediante el procedimiento. */
EXECUTE AS LOGIN = 'login_administrador';
BEGIN TRY
    UPDATE dbo.StockVacuna
    SET Stock = Stock + 100
    WHERE EstablecimientoId = 2;
END TRY
BEGIN CATCH
    SELECT 'UPDATE directo' AS Intento,
           ERROR_NUMBER() AS NumeroError,
           ERROR_MESSAGE() AS MensajeError;
END CATCH;

EXEC dbo.usp_DispensarVacuna
    @PacienteId = 2,
    @EstablecimientoId = 2,
    @Vacuna = 'INFLUENZA',
    @Dosis = 1;
REVERT;
GO

SELECT TOP (1) DispensacionId, Dosis, UsuarioBD
FROM dbo.DispensacionVacuna
ORDER BY DispensacionId DESC;

SELECT TOP (1) AuditoriaId, Operacion, UsuarioBD
FROM dbo.AuditoriaAtencion
ORDER BY AuditoriaId DESC;
GO

/* Evidencia de permisos por rol */
SELECT
    pr.name AS Rol,
    pe.state_desc AS Estado,
    pe.permission_name AS Permiso,
    OBJECT_NAME(pe.major_id) AS Objeto,
    COL_NAME(pe.major_id, pe.minor_id) AS Columna
FROM sys.database_permissions AS pe
INNER JOIN sys.database_principals AS pr
    ON pr.principal_id = pe.grantee_principal_id
WHERE pr.name LIKE 'rol[_]%'
ORDER BY Rol, Objeto, Permiso;
GO
