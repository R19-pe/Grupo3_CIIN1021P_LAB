/*
TEMA 04 - EJERCICIO 01
Consulta crítica e índice.
Base: BDDataSaludTema04
Se mide la misma consulta antes y después de crear el índice.
*/

USE BDDataSaludTema04;
GO

/* Paso 1. Retirar solo el índice del experimento, si existe. */
IF EXISTS
(
    SELECT 1
    FROM sys.indexes
    WHERE object_id = OBJECT_ID(N'dbo.Atencion')
      AND name = N'IX_T04_Atencion_Establecimiento_Fecha'
)
BEGIN
    DROP INDEX IX_T04_Atencion_Establecimiento_Fecha
    ON dbo.Atencion;
END;
GO

SET STATISTICS IO ON;
SET STATISTICS TIME ON;
GO

PRINT 'E01 - MEDICION ANTES DEL INDICE';

SELECT
    AtencionId,
    EstablecimientoId,
    FechaAtencion
FROM dbo.Atencion
WHERE EstablecimientoId = 2
  AND FechaAtencion >= '20260901'
  AND FechaAtencion <  '20261001'
ORDER BY FechaAtencion;
GO

/* Paso 2. Índice: igualdad primero, rango de fecha después. */
CREATE NONCLUSTERED INDEX IX_T04_Atencion_Establecimiento_Fecha
ON dbo.Atencion (EstablecimientoId, FechaAtencion);
GO

PRINT 'E01 - MEDICION DESPUES DEL INDICE';

SELECT
    AtencionId,
    EstablecimientoId,
    FechaAtencion
FROM dbo.Atencion
WHERE EstablecimientoId = 2
  AND FechaAtencion >= '20260901'
  AND FechaAtencion <  '20261001'
ORDER BY FechaAtencion;
GO

SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;
GO

/* Evidencia del índice creado. */
EXEC sys.sp_helpindex 'dbo.Atencion';
GO

/*
Registrar desde Resultados, Mensajes y Plan de ejecución:
- Cantidad de filas antes y después (guía: 822 en ambas).
- Lecturas lógicas de dbo.Atencion.
- Operador principal antes y después.
No se exige un tiempo fijo ni que el optimizador elija siempre Index Seek.
*/
