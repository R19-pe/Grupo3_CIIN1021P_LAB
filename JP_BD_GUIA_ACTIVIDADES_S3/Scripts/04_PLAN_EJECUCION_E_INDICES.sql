/*
TEMA 03 - EJERCICIO 04
Plan de ejecucion e indices.
IMPORTANTE: activar Include Actual Execution Plan (Ctrl+M) antes de ejecutar.
Registrar lecturas logicas desde la pestana Mensajes; no inventar valores.
*/

USE BDDataSaludTema01;
GO

DROP TABLE IF EXISTS dbo.AtencionRendimientoTema03;
GO

CREATE TABLE dbo.AtencionRendimientoTema03(
    AtencionRendimientoId INT IDENTITY(1,1)
        CONSTRAINT PK_AtencionRendimientoTema03 PRIMARY KEY,
    EstablecimientoId INT NOT NULL,
    FechaAtencion DATETIME2 NOT NULL,
    TipoAtencion VARCHAR(30) NOT NULL,
    DuracionMinutos INT NOT NULL
);
GO

/* Escenario de 50,000 atenciones sinteticas */
WITH Numeros AS
(
    SELECT TOP (50000)
        ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS Numero
    FROM sys.all_objects AS A
    CROSS JOIN sys.all_objects AS B
)
INSERT INTO dbo.AtencionRendimientoTema03
    (EstablecimientoId, FechaAtencion, TipoAtencion, DuracionMinutos)
SELECT
    ((Numero * 17) % 50) + 1,
    DATEADD(MINUTE, Numero % 1440,
        DATEADD(DAY, Numero % 365, CAST('2025-09-01' AS DATETIME2))),
    CASE Numero % 3
        WHEN 0 THEN 'CONSULTA'
        WHEN 1 THEN 'CONTROL'
        ELSE 'VACUNACION'
    END,
    ((Numero * 7) % 50) + 10
FROM Numeros;
GO

SELECT COUNT(*) AS TotalAtenciones
FROM dbo.AtencionRendimientoTema03;

EXEC sp_helpindex 'dbo.AtencionRendimientoTema03';
GO

/* MEDICION 1: ANTES DE CREAR INDICES */
SET STATISTICS IO ON;
SET STATISTICS TIME ON;
GO

PRINT 'A - ANTES DE INDICES';
SELECT AtencionRendimientoId, EstablecimientoId, FechaAtencion
FROM dbo.AtencionRendimientoTema03
WHERE EstablecimientoId = 17
  AND FechaAtencion >= '2026-07-01'
  AND FechaAtencion < '2026-08-01';
GO

PRINT 'B - ANTES DE INDICES';
SELECT AtencionRendimientoId, FechaAtencion, TipoAtencion, DuracionMinutos
FROM dbo.AtencionRendimientoTema03
WHERE EstablecimientoId = 17
  AND FechaAtencion >= '2026-07-01'
  AND FechaAtencion < '2026-07-16';
GO

/* DECISION 1: igualdad primero y rango despues */
CREATE NONCLUSTERED INDEX IX_AtencionRend_Establecimiento_Fecha
ON dbo.AtencionRendimientoTema03 (EstablecimientoId, FechaAtencion);
GO

PRINT 'A - DESPUES DE DECISION 1';
SELECT AtencionRendimientoId, EstablecimientoId, FechaAtencion
FROM dbo.AtencionRendimientoTema03
WHERE EstablecimientoId = 17
  AND FechaAtencion >= '2026-07-01'
  AND FechaAtencion < '2026-08-01';
GO

PRINT 'B - DESPUES DE DECISION 1 (OBSERVAR KEY LOOKUP)';
SELECT AtencionRendimientoId, FechaAtencion, TipoAtencion, DuracionMinutos
FROM dbo.AtencionRendimientoTema03
WHERE EstablecimientoId = 17
  AND FechaAtencion >= '2026-07-01'
  AND FechaAtencion < '2026-07-16';
GO

/* DECISION 2: cubrir la consulta B con INCLUDE y reemplazar el indice */
CREATE NONCLUSTERED INDEX IX_AtencionRend_Establecimiento_Fecha
ON dbo.AtencionRendimientoTema03 (EstablecimientoId, FechaAtencion)
INCLUDE (TipoAtencion, DuracionMinutos)
WITH (DROP_EXISTING = ON);
GO

PRINT 'B - DESPUES DE DECISION 2 (INDICE CUBIERTO)';
SELECT AtencionRendimientoId, FechaAtencion, TipoAtencion, DuracionMinutos
FROM dbo.AtencionRendimientoTema03
WHERE EstablecimientoId = 17
  AND FechaAtencion >= '2026-07-01'
  AND FechaAtencion < '2026-07-16';
GO

SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;
GO

SELECT name AS Indice, type_desc AS Tipo
FROM sys.indexes
WHERE object_id = OBJECT_ID('dbo.AtencionRendimientoTema03')
ORDER BY index_id;
GO

/*
TABLA PARA COMPLETAR EN EL INFORME (usar los valores reales de Mensajes/planes):
A antes | operador, lecturas logicas, filas
A despues decision 1 | operador, lecturas logicas, filas
B antes | operador, lecturas logicas, filas
B despues decision 1 | operador, lecturas logicas, filas, Key Lookup?
B despues decision 2 | operador, lecturas logicas, filas, Key Lookup?
*/
