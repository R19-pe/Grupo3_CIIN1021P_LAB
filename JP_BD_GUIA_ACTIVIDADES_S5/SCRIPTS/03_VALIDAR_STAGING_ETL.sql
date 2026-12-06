/* TEMA 05 - EJERCICIO 03
   Consultas de control para ejecutar en SSMS DESPUES del paquete SSIS.
   El paquete debe cargar stg.Atencion, stg.AtencionValida y stg.AtencionRechazada.
*/
USE BDDataSaludTema05;
GO

-- Antes de transformar: 4 filas HIS y 4 filas CAMPANIA.
SELECT Origen, COUNT(*) AS Registros
FROM stg.Atencion
GROUP BY Origen
ORDER BY Origen;
SELECT * FROM stg.Atencion ORDER BY Origen, CodigoAtencion;
GO

-- Reconciliación obligatoria: 8 = 4 válidas + 4 rechazadas.
SELECT 'Staging' AS Conjunto, COUNT(*) AS Cantidad FROM stg.Atencion
UNION ALL
SELECT 'Validas', COUNT(*) FROM stg.AtencionValida
UNION ALL
SELECT 'Rechazadas', COUNT(*) FROM stg.AtencionRechazada;

SELECT SUM(DuracionMinutos) AS MinutosValidos
FROM stg.AtencionValida;

SELECT Origen, CodigoAtencion, CodigoEstablecimiento, TipoAtencion,
       DuracionMinutos, EstadoRegistro
FROM stg.AtencionValida
ORDER BY Origen, CodigoAtencion;

SELECT Origen, CodigoAtencion, CodigoEstablecimiento, TipoAtencion,
       DuracionMinutos, EstadoRegistro, MotivoRechazo
FROM stg.AtencionRechazada
ORDER BY Origen, CodigoAtencion;
GO
-- Esperado: staging 8, válidas 4, rechazadas 4, minutos válidos 53.
-- HIS-003: DURACION_NO_POSITIVA
-- HIS-004: ESTABLECIMIENTO_AUSENTE
-- CAMPANIA CAM-003: FECHA_AUSENTE
-- CAMPANIA CAM-004: ESTADO_NO_VALIDO
