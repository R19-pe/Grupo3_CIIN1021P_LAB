/*
TEMA 02 - EJERCICIO 04
Cursor con un SAVEPOINT por fila y comparación por conjuntos
*/
USE BDDataSaludTema01;
GO

/* Preparar lote LOTE-006 con filas buenas y malas. */
DELETE FROM dbo.AtencionStaging
WHERE LoteCarga = 'LOTE-006';
GO

INSERT INTO dbo.AtencionStaging
    (LoteCarga, CodigoPaciente, CodigoEstablecimiento,
     TipoAtencion, DuracionMinutos, FechaAtencion)
VALUES
    ('LOTE-006','PAC-001','EST-001','CONSULTA',25,'2026-09-10'),
    ('LOTE-006','PAC-003','EST-001','CONSULTA',20,'2026-09-10'),
    ('LOTE-006','PAC-002','EST-002','CONTROL',12,'2026-09-10'),
    ('LOTE-006','PAC-001','EST-003','VACUNACION',15,'2026-09-10'),
    ('LOTE-006','PAC-002','EST-001','CONTROL',210,'2026-09-10');
GO

/* Si se repite el ejercicio, elimina primero las atenciones que cargó
   la ejecución anterior de LOTE-006 y luego reinicia la tabla de resultados. */
IF OBJECT_ID('dbo.ResultadoCargaFila', 'U') IS NOT NULL
BEGIN
    DELETE A
    FROM dbo.Atencion AS A
    INNER JOIN dbo.ResultadoCargaFila AS R
        ON R.AtencionId = A.AtencionId
    WHERE R.LoteCarga = 'LOTE-006';
END;
GO

DROP TABLE IF EXISTS dbo.ResultadoCargaFila;
GO

CREATE TABLE dbo.ResultadoCargaFila
(
    ResultadoId INT IDENTITY(1,1)
        CONSTRAINT PK_ResultadoCargaFila PRIMARY KEY,
    LoteCarga VARCHAR(20) NOT NULL,
    RegistroId INT NOT NULL,
    Resultado VARCHAR(10) NOT NULL,
    AtencionId INT NULL,
    NumeroError INT NULL,
    Mensaje VARCHAR(300) NULL,
    FechaProceso DATETIME2 NOT NULL
        CONSTRAINT DF_ResultadoCargaFila_Fecha DEFAULT (SYSDATETIME()),
    CONSTRAINT CK_ResultadoCargaFila_Resultado
        CHECK (Resultado IN ('CARGADO','RECHAZADO'))
);
GO

CREATE OR ALTER PROCEDURE dbo.usp_CargarLoteFilaPorFila
    @LoteCarga VARCHAR(20),
    @Cargadas INT OUTPUT,
    @Rechazadas INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE
        @RegistroId INT,
        @PacienteId INT,
        @EstablecimientoId INT,
        @TipoAtencion VARCHAR(30),
        @DuracionMinutos INT,
        @A INT,
        @C VARCHAR(20),
        @M VARCHAR(300);

    BEGIN TRY
        SET @Cargadas = 0;
        SET @Rechazadas = 0;

        IF @LoteCarga IS NULL
           OR NOT EXISTS
              (SELECT 1 FROM dbo.AtencionStaging WHERE LoteCarga = @LoteCarga)
        BEGIN
            ;THROW 53001, 'El lote es obligatorio y debe tener registros.', 1;
        END;

        BEGIN TRANSACTION;

        DECLARE cur_Filas CURSOR LOCAL FAST_FORWARD
        FOR
            SELECT
                S.RegistroId,
                P.PacienteId,
                E.EstablecimientoId,
                S.TipoAtencion,
                S.DuracionMinutos
            FROM dbo.AtencionStaging AS S
            LEFT JOIN dbo.Paciente AS P
                ON P.CodigoPaciente = S.CodigoPaciente
            LEFT JOIN dbo.EstablecimientoSalud AS E
                ON E.CodigoEstablecimiento = S.CodigoEstablecimiento
            WHERE S.LoteCarga = @LoteCarga
            ORDER BY S.RegistroId;

        OPEN cur_Filas;

        FETCH NEXT FROM cur_Filas
        INTO @RegistroId, @PacienteId, @EstablecimientoId,
             @TipoAtencion, @DuracionMinutos;

        WHILE @@FETCH_STATUS = 0
        BEGIN
            SAVE TRANSACTION AntesDeCadaFila;

            BEGIN TRY
                EXEC dbo.usp_RegistrarAtencion
                    @PacienteId = @PacienteId,
                    @EstablecimientoId = @EstablecimientoId,
                    @TipoAtencion = @TipoAtencion,
                    @DuracionMinutos = @DuracionMinutos,
                    @AtencionId = @A OUTPUT,
                    @Clasificacion = @C OUTPUT,
                    @Mensaje = @M OUTPUT;

                INSERT INTO dbo.ResultadoCargaFila
                    (LoteCarga, RegistroId, Resultado, AtencionId, Mensaje)
                VALUES
                    (@LoteCarga, @RegistroId, 'CARGADO', @A, @M);

                SET @Cargadas += 1;
            END TRY
            BEGIN CATCH
                /* Si la transacción está condenada, no se puede volver al SAVEPOINT. */
                IF XACT_STATE() = -1
                BEGIN
                    THROW;
                END;

                ROLLBACK TRANSACTION AntesDeCadaFila;

                INSERT INTO dbo.ResultadoCargaFila
                    (LoteCarga, RegistroId, Resultado, NumeroError, Mensaje)
                VALUES
                    (@LoteCarga, @RegistroId, 'RECHAZADO',
                     ERROR_NUMBER(), LEFT(ERROR_MESSAGE(), 300));

                SET @Rechazadas += 1;
            END CATCH;

            FETCH NEXT FROM cur_Filas
            INTO @RegistroId, @PacienteId, @EstablecimientoId,
                 @TipoAtencion, @DuracionMinutos;
        END;

        CLOSE cur_Filas;
        DEALLOCATE cur_Filas;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF CURSOR_STATUS('local', 'cur_Filas') >= 0
            CLOSE cur_Filas;

        IF CURSOR_STATUS('local', 'cur_Filas') > -3
            DEALLOCATE cur_Filas;

        IF XACT_STATE() <> 0
            ROLLBACK TRANSACTION;

        THROW;
    END CATCH;
END;
GO

/* PRUEBA: esperado 3 cargadas y 2 rechazadas.
   Registros 1, 3 y 5 cargados; 2 y 4 rechazados. */
DECLARE @Cargadas INT, @Rechazadas INT;

EXEC dbo.usp_CargarLoteFilaPorFila
    @LoteCarga = 'LOTE-006',
    @Cargadas = @Cargadas OUTPUT,
    @Rechazadas = @Rechazadas OUTPUT;

SELECT @Cargadas AS Cargadas,
       @Rechazadas AS Rechazadas,
       @@TRANCOUNT AS TransaccionesAbiertas;

SELECT RegistroId, Resultado, AtencionId,
       NumeroError, Mensaje
FROM dbo.ResultadoCargaFila
WHERE LoteCarga = 'LOTE-006'
ORDER BY RegistroId;

SELECT AlertaId, AtencionId, DuracionMinutos, Motivo
FROM dbo.AlertaAtencion
WHERE DuracionMinutos = 210;
GO

/* Consulta de aptitud por conjuntos: el resultado esperado son las filas 1 y 3.
   La fila 5 no aparece porque la función del Tema 01 limita la duración a 180. */
SELECT RegistroId, CodigoPaciente, CodigoEstablecimiento,
       DuracionMinutos
FROM dbo.ufn_RegistrosAptosCarga('LOTE-006')
ORDER BY RegistroId;
GO

/* Medición opcional: comparación de rendimiento con 1000 filas por estrategia.
   Ejecutar una sola vez; los tiempos dependen del equipo y del estado de la BD. */
DECLARE @N INT = 1000;

DELETE FROM dbo.AtencionStaging
WHERE LoteCarga IN ('LOTE-007A', 'LOTE-007B');

;WITH Numeros AS
(
    SELECT TOP (@N)
        ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
    FROM sys.all_objects AS a
    CROSS JOIN sys.all_objects AS b
)
INSERT INTO dbo.AtencionStaging
    (LoteCarga, CodigoPaciente, CodigoEstablecimiento,
     TipoAtencion, DuracionMinutos, FechaAtencion)
SELECT
    L.Lote,
    CASE WHEN n % 2 = 0 THEN 'PAC-001' ELSE 'PAC-002' END,
    CASE WHEN (n / 2) % 2 = 0 THEN 'EST-001' ELSE 'EST-002' END,
    CASE (n / 4) % 3
        WHEN 0 THEN 'CONSULTA'
        WHEN 1 THEN 'CONTROL'
        ELSE 'VACUNACION'
    END,
    (n / 12) % 180 + 1,
    '2026-09-20'
FROM Numeros
CROSS JOIN (VALUES ('LOTE-007A'), ('LOTE-007B')) AS L(Lote);
GO

/* Nota: la guía propone comparar con usp_CargarLoteTransaccional.
   Para evitar duplicar el mismo conjunto de atenciones, se miden lotes distintos. */
DECLARE
    @t0 DATETIME2,
    @c INT,
    @r INT,
    @cid INT,
    @f INT,
    @m VARCHAR(300);

SET @t0 = SYSDATETIME();

EXEC dbo.usp_CargarLoteFilaPorFila
    @LoteCarga = 'LOTE-007A',
    @Cargadas = @c OUTPUT,
    @Rechazadas = @r OUTPUT;

SELECT 'Cursor (fila por fila)' AS Estrategia,
       @c AS FilasCargadas,
       @r AS FilasRechazadas,
       DATEDIFF(MILLISECOND, @t0, SYSDATETIME()) AS Milisegundos;

SET @t0 = SYSDATETIME();

EXEC dbo.usp_CargarLoteTransaccional
    @LoteCarga = 'LOTE-007B',
    @Confirmar = 1,
    @CargaId = @cid OUTPUT,
    @FilasCargadas = @f OUTPUT,
    @Mensaje = @m OUTPUT;

SELECT 'Por conjuntos (INSERT ... SELECT)' AS Estrategia,
       @f AS FilasCargadas,
       DATEDIFF(MILLISECOND, @t0, SYSDATETIME()) AS Milisegundos;
GO
