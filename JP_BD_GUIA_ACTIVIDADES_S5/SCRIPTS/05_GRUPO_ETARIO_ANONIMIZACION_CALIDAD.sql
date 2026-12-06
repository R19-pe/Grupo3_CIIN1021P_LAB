/* TEMA 05 - EJERCICIO 05
   Grupo etario, anonimización y calidad. Requiere E02, E03 y E04.
   Usa FechaNacimiento solo en el proceso de cálculo; no la copia al DW.
*/
USE BDDataSaludTema05;
GO

/* R1. Dimensión con miembro desconocido 0 y cinco etapas de vida. */
IF OBJECT_ID(N'dw.DimGrupoEtario', N'U') IS NULL
CREATE TABLE dw.DimGrupoEtario
(
    GrupoEtarioKey INT NOT NULL CONSTRAINT PK_DimGrupoEtario PRIMARY KEY,
    EtapaVida VARCHAR(20) NOT NULL CONSTRAINT UQ_DimGrupoEtario_Etapa UNIQUE,
    EdadMinima TINYINT NULL,
    EdadMaxima TINYINT NULL
);
GO

IF NOT EXISTS (SELECT 1 FROM dw.DimGrupoEtario WHERE GrupoEtarioKey = 0)
    INSERT INTO dw.DimGrupoEtario (GrupoEtarioKey, EtapaVida, EdadMinima, EdadMaxima)
    VALUES (0, 'NO REGISTRADO', NULL, NULL);

IF NOT EXISTS (SELECT 1 FROM dw.DimGrupoEtario WHERE GrupoEtarioKey = 1)
    INSERT INTO dw.DimGrupoEtario VALUES (1, 'NINO', 0, 11);
IF NOT EXISTS (SELECT 1 FROM dw.DimGrupoEtario WHERE GrupoEtarioKey = 2)
    INSERT INTO dw.DimGrupoEtario VALUES (2, 'ADOLESCENTE', 12, 17);
IF NOT EXISTS (SELECT 1 FROM dw.DimGrupoEtario WHERE GrupoEtarioKey = 3)
    INSERT INTO dw.DimGrupoEtario VALUES (3, 'JOVEN', 18, 29);
IF NOT EXISTS (SELECT 1 FROM dw.DimGrupoEtario WHERE GrupoEtarioKey = 4)
    INSERT INTO dw.DimGrupoEtario VALUES (4, 'ADULTO', 30, 59);
IF NOT EXISTS (SELECT 1 FROM dw.DimGrupoEtario WHERE GrupoEtarioKey = 5)
    INSERT INTO dw.DimGrupoEtario VALUES (5, 'ADULTO MAYOR', 60, NULL);
GO

/* R2. Edad cumplida a una fecha concreta. NULL si falta DOB o fecha de cálculo. */
CREATE OR ALTER FUNCTION etl.ufn_EdadEnFecha
(
    @FechaNacimiento DATE,
    @Fecha DATE
)
RETURNS INT
AS
BEGIN
    IF @FechaNacimiento IS NULL OR @Fecha IS NULL
        RETURN NULL;

    DECLARE @Edad INT = DATEDIFF(YEAR, @FechaNacimiento, @Fecha);
    IF DATEADD(YEAR, @Edad, @FechaNacimiento) > @Fecha
        SET @Edad = @Edad - 1;

    RETURN @Edad;
END;
GO

/* R3. Clave NOT NULL, valor por defecto 0 y FK a DimGrupoEtario. */
IF COL_LENGTH('dw.FactAtencion', 'GrupoEtarioKey') IS NULL
BEGIN
    ALTER TABLE dw.FactAtencion
    ADD GrupoEtarioKey INT NOT NULL
        CONSTRAINT DF_FactAtencion_GrupoEtario DEFAULT (0) WITH VALUES;
END;
GO

IF OBJECT_ID(N'dw.FK_FactAtencion_GrupoEtario', N'F') IS NULL
BEGIN
    ALTER TABLE dw.FactAtencion
    ADD CONSTRAINT FK_FactAtencion_GrupoEtario
        FOREIGN KEY (GrupoEtarioKey)
        REFERENCES dw.DimGrupoEtario(GrupoEtarioKey);
END;
GO

/* R4. Mapear persona en origen usando Origen + CodigoAtencion.
   Los atributos personales no se seleccionan ni almacenan en el esquema dw. */
;WITH MapaPaciente AS
(
    SELECT 'NUCLEO' AS Origen,
           CAST(a.AtencionId AS VARCHAR(10)) AS CodigoAtencion,
           p.FechaNacimiento
    FROM ope.Atencion AS a
    INNER JOIN ope.Paciente AS p ON p.PacienteId = a.PacienteId

    UNION ALL

    SELECT 'HIS', h.CodigoAtencion, p.FechaNacimiento
    FROM src.AtencionHIS AS h
    LEFT JOIN ope.Paciente AS p ON p.CodigoPaciente = h.CodigoPaciente

    UNION ALL

    SELECT 'CAMPANIA', c.CodigoAtencion, p.FechaNacimiento
    FROM src.AtencionCampania AS c
    LEFT JOIN ope.Paciente AS p ON p.CodigoPaciente = c.CodigoPaciente
),
HechosConEdad AS
(
    SELECT h.Origen,
           h.CodigoAtencion,
           f.Fecha,
           etl.ufn_EdadEnFecha(mp.FechaNacimiento, f.Fecha) AS Edad
    FROM dw.FactAtencion AS h
    INNER JOIN dw.DimFecha AS f ON f.FechaKey = h.FechaKey
    LEFT JOIN MapaPaciente AS mp
        ON mp.Origen = h.Origen
       AND mp.CodigoAtencion = h.CodigoAtencion
)
UPDATE h
SET GrupoEtarioKey = COALESCE(g.GrupoEtarioKey, 0)
FROM dw.FactAtencion AS h
INNER JOIN HechosConEdad AS x
    ON x.Origen = h.Origen
   AND x.CodigoAtencion = h.CodigoAtencion
LEFT JOIN dw.DimGrupoEtario AS g
    ON g.GrupoEtarioKey <> 0
   AND x.Edad >= g.EdadMinima
   AND (g.EdadMaxima IS NULL OR x.Edad <= g.EdadMaxima);
GO

/* P1. Seis miembros; P2. Casos de cumpleaños y dato faltante. */
SELECT COUNT(*) AS Miembros FROM dw.DimGrupoEtario;
SELECT etl.ufn_EdadEnFecha('20081120', '20261006') AS Edad1106,
       etl.ufn_EdadEnFecha('20081120', '20261120') AS EdadCumple,
       etl.ufn_EdadEnFecha(NULL, '20261006') AS EdadSinDato;

/* P3. El hecho conserva filas y minutos. Esperado después de lote nuevo: 12 | 190. */
SELECT COUNT(*) AS Hechos, SUM(DuracionMinutos) AS Minutos
FROM dw.FactAtencion;

/* P4. Casos límite: 1106 ADOLESCENTE; CAM-002 NO REGISTRADO. */
SELECT h.Origen, h.CodigoAtencion, g.EtapaVida
FROM dw.FactAtencion AS h
INNER JOIN dw.DimGrupoEtario AS g
    ON g.GrupoEtarioKey = h.GrupoEtarioKey
WHERE h.CodigoAtencion IN ('1106', 'CAM-002')
ORDER BY h.Origen, h.CodigoAtencion;
GO

/* R5. Indicador por etapa, año y semestre; AVG decimal para evitar truncamiento entero. */
SELECT g.EtapaVida,
       f.Anio,
       f.Semestre,
       COUNT(*) AS Atenciones,
       SUM(h.DuracionMinutos) AS MinutosTotales,
       CAST(AVG(CAST(h.DuracionMinutos AS DECIMAL(6,2))) AS DECIMAL(6,2)) AS PromedioMinutos
FROM dw.FactAtencion AS h
INNER JOIN dw.DimGrupoEtario AS g ON g.GrupoEtarioKey = h.GrupoEtarioKey
INNER JOIN dw.DimFecha AS f ON f.FechaKey = h.FechaKey
GROUP BY g.EtapaVida, f.Anio, f.Semestre
ORDER BY f.Anio, f.Semestre, g.EtapaVida;
GO

/* R5 alternativo: resumen por etapa sin semestre para cotejar la tabla de la guía. */
SELECT g.EtapaVida,
       COUNT(*) AS Atenciones,
       SUM(h.DuracionMinutos) AS MinutosTotales,
       CAST(AVG(CAST(h.DuracionMinutos AS DECIMAL(6,2))) AS DECIMAL(6,2)) AS PromedioMinutos
FROM dw.FactAtencion AS h
INNER JOIN dw.DimGrupoEtario AS g ON g.GrupoEtarioKey = h.GrupoEtarioKey
GROUP BY g.EtapaVida
ORDER BY CASE g.EtapaVida
    WHEN 'NINO' THEN 1 WHEN 'ADOLESCENTE' THEN 2 WHEN 'JOVEN' THEN 3
    WHEN 'ADULTO' THEN 4 WHEN 'ADULTO MAYOR' THEN 5 ELSE 6 END;
GO

/* R6. Reporte de calidad por origen y motivo de rechazo. */
SELECT Origen, MotivoRechazo, COUNT(*) AS RegistrosRechazados
FROM stg.AtencionRechazada
GROUP BY Origen, MotivoRechazo
ORDER BY Origen, MotivoRechazo;
GO

/* R7. Comprobar que no existan columnas personales dentro del esquema dw.
   Nombre de establecimiento no se considera dato personal. */
SELECT TABLE_SCHEMA, TABLE_NAME, COLUMN_NAME
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'dw'
  AND COLUMN_NAME IN
      ('NombreSimulado','DocumentoSimulado','FechaNacimiento',
       'CodigoPaciente','PacienteId','Documento','DNI','NombrePersona');

SELECT COUNT(*) AS ColumnasPersonalesEnDW
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'dw'
  AND COLUMN_NAME IN
      ('NombreSimulado','DocumentoSimulado','FechaNacimiento',
       'CodigoPaciente','PacienteId','Documento','DNI','NombrePersona');
-- Esperado: 0.
GO
