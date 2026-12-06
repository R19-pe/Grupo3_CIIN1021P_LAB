/* TEMA 05 - EJERCICIO 01
   Del dato operacional a la pregunta del negocio.
   Base independiente: BDDataSaludTema05.
*/
USE BDDataSaludTema05;
GO

-- 1. Inspeccionar las nueve atenciones y sus establecimientos.
SELECT a.AtencionId, e.CodigoEstablecimiento, e.Provincia, a.FechaAtencion,
       a.TipoAtencion, a.DuracionMinutos, a.EstadoRegistro
FROM ope.Atencion AS a
INNER JOIN ope.Establecimiento AS e
    ON e.EstablecimientoId = a.EstablecimientoId
ORDER BY a.AtencionId;
GO

-- 2. Primer intento: incluye VALIDO, OBSERVADO y PRUEBA.
SELECT COUNT(*) AS Atenciones,
       SUM(DuracionMinutos) AS MinutosTotales
FROM ope.Atencion;
-- Esperado: 9 filas y 170 minutos. No responde por sí solo a la pregunta de negocio.
GO

-- 3. Indicador válido por provincia y tipo de atención.
SELECT e.Provincia, a.TipoAtencion,
       COUNT(*) AS Atenciones,
       SUM(a.DuracionMinutos) AS MinutosTotales,
       CAST(AVG(CAST(a.DuracionMinutos AS DECIMAL(6,2))) AS DECIMAL(6,2)) AS PromedioMinutos
FROM ope.Atencion AS a
INNER JOIN ope.Establecimiento AS e
    ON e.EstablecimientoId = a.EstablecimientoId
WHERE a.EstadoRegistro = 'VALIDO'
GROUP BY e.Provincia, a.TipoAtencion
ORDER BY e.Provincia, a.TipoAtencion;
GO

-- 4. TODO E01 resuelto: cambiar el nivel de agregación a solo provincia.
SELECT e.Provincia,
       COUNT(*) AS Atenciones,
       SUM(a.DuracionMinutos) AS MinutosTotales,
       CAST(AVG(CAST(a.DuracionMinutos AS DECIMAL(6,2))) AS DECIMAL(6,2)) AS PromedioMinutos
FROM ope.Atencion AS a
INNER JOIN ope.Establecimiento AS e
    ON e.EstablecimientoId = a.EstablecimientoId
WHERE a.EstadoRegistro = 'VALIDO'
GROUP BY e.Provincia
ORDER BY e.Provincia;
-- Esperado: CHEPEN 2 | 40 | 20.00; SANCHEZ CARRION 1 | 18 | 18.00;
-- TRUJILLO 3 | 42 | 14.00. Total: 6 atenciones y 100 minutos.
GO

-- 5. Promedio simple de los promedios provinciales frente al promedio global ponderado.
WITH PorProvincia AS
(
    SELECT e.Provincia,
           COUNT(*) AS Atenciones,
           SUM(a.DuracionMinutos) AS MinutosTotales,
           AVG(CAST(a.DuracionMinutos AS DECIMAL(6,2))) AS Promedio
    FROM ope.Atencion AS a
    INNER JOIN ope.Establecimiento AS e
        ON e.EstablecimientoId = a.EstablecimientoId
    WHERE a.EstadoRegistro = 'VALIDO'
    GROUP BY e.Provincia
)
SELECT CAST(AVG(Promedio) AS DECIMAL(6,2)) AS PromedioDePromedios,
       CAST(SUM(MinutosTotales) * 1.0 / SUM(Atenciones) AS DECIMAL(6,2)) AS PromedioGlobal
FROM PorProvincia;
-- Esperado: 17.33 frente a 16.67.
GO
