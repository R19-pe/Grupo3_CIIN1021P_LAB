/*
TEMA 04 - EJERCICIO 04 / PARTE A
Exportar desde SQL Server el lote válido a JSON.
Ejecutar en SSMS conectado al Motor de base de datos.
*/

USE BDDataSaludTema04;
GO

/* Ejemplo mínimo de serialización. */
SELECT
    AtencionId AS atencionId,
    TipoAtencion AS tipo
FROM dbo.Atencion
WHERE AtencionId = 1101
FOR JSON PATH;
GO

/* TODO E04-T1 resuelto.
   Exporta 1101 a 1104 del lote T04_DEMO con EstadoRegistro VALIDO.
   Deben salir exactamente 1101, 1102 y 1103. */
SELECT
    AtencionId AS atencionId,
    EstablecimientoId AS establecimientoId,
    CONVERT(CHAR(10), FechaAtencion, 23) AS fecha,
    TipoAtencion AS tipo,
    DuracionMinutos AS duracionMinutos,
    'SQL_E04' AS origen
FROM dbo.Atencion
WHERE Lote = 'T04_DEMO'
  AND AtencionId BETWEEN 1101 AND 1104
  AND EstadoRegistro = 'VALIDO'
ORDER BY AtencionId
FOR JSON PATH;
GO

/*
Copia el arreglo JSON completo desde [ hasta ].
El valor fecha se envía como cadena YYYY-MM-DD, como indica la guía.
En SSMS configura el límite de caracteres de resultados si se trunca.
*/
