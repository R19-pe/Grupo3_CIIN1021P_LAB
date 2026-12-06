/* TEMA 05 - EJERCICIO 04 / CONTINUACION
   Ejecutar DESPUES de refrescar staging con SSIS y cargar HIS-005/CAM-005.
   Si la tarea SQL_CargarDW ya está al final del paquete, la ejecución del paquete habrá cargado el lote.
*/
USE BDDataSaludTema05;
GO

/* Si SQL_CargarDW no está integrado en SSIS, ejecutar esta llamada manualmente
   después del paquete para cargar el lote nuevo. */
DECLARE @Nuevas INT;
EXEC etl.usp_CargarAtencionesDW @FilasInsertadas = @Nuevas OUTPUT;
SELECT @Nuevas AS FilasInsertadasLoteNuevo;
SELECT COUNT(*) AS Hechos, SUM(DuracionMinutos) AS MinutosTotales
FROM dw.FactAtencion;
SELECT EjecucionId, Estado, FilasStaging, FilasValidas,
       FilasRechazadas, FilasInsertadas, Mensaje
FROM etl.EjecucionCarga
ORDER BY EjecucionId;
GO
-- Si el paquete ya ejecutó SQL_CargarDW, esta llamada devuelve 0.
-- Resultado total esperado después de haber cargado el lote nuevo: 12 hechos, 190 minutos.

/* Repetibilidad: una llamada adicional debe insertar 0 filas. */
DECLARE @Repetidas INT;
EXEC etl.usp_CargarAtencionesDW @FilasInsertadas = @Repetidas OUTPUT;
SELECT @Repetidas AS FilasInsertadasEnRepeticion,
       (SELECT COUNT(*) FROM dw.FactAtencion) AS Hechos,
       (SELECT SUM(DuracionMinutos) FROM dw.FactAtencion) AS MinutosTotales;
GO

/* TODO E04-3 resuelto: vista KPI por provincia, año y mes. */
CREATE OR ALTER VIEW dw.vw_KpiAtencionProvinciaMes
AS
SELECT e.Provincia,
       f.Anio,
       f.Mes,
       COUNT(*) AS Atenciones,
       SUM(h.DuracionMinutos) AS MinutosTotales,
       CAST(AVG(CAST(h.DuracionMinutos AS DECIMAL(6,2))) AS DECIMAL(6,2)) AS PromedioMinutos
FROM dw.FactAtencion AS h
INNER JOIN dw.DimFecha AS f ON f.FechaKey = h.FechaKey
INNER JOIN dw.DimEstablecimiento AS e
    ON e.EstablecimientoKey = h.EstablecimientoKey
GROUP BY e.Provincia, f.Anio, f.Mes;
GO

SELECT * FROM dw.vw_KpiAtencionProvinciaMes
ORDER BY Provincia, Anio, Mes;
GO
