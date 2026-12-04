/* ============================================================
   TEMA 01 - EJERCICIO 06 (PROPUESTO / AMPLIACION)
   RETENCION DE DATOS Y REPORTE POR FECHAS
   Requiere ejercicios 01 y 03 ejecutados.
   ============================================================ */
USE BDDataSaludTema01;
GO

/* PARTE A. DATOS SINTETICOS DE APOYO (SEGURO AL REEJECUTAR) */
IF NOT EXISTS (SELECT 1 FROM dbo.Paciente WHERE CodigoPaciente = 'PAC-004')
BEGIN
    INSERT INTO dbo.Paciente(CodigoPaciente, Estado) VALUES ('PAC-004','A');
END;

IF NOT EXISTS (SELECT 1 FROM dbo.Paciente WHERE CodigoPaciente = 'PAC-005')
BEGIN
    INSERT INTO dbo.Paciente(CodigoPaciente, Estado) VALUES ('PAC-005','A');
END;
GO

-- PAC-004: ultima atencion hace 30 meses. PAC-005: nunca fue atendido.
IF NOT EXISTS
(
    SELECT 1
    FROM dbo.Atencion AS A
    INNER JOIN dbo.Paciente AS P ON P.PacienteId = A.PacienteId
    WHERE P.CodigoPaciente = 'PAC-004'
)
BEGIN
    INSERT INTO dbo.Atencion
    (
        PacienteId, EstablecimientoId, TipoAtencion,
        DuracionMinutos, ClasificacionDuracion, FechaAtencion
    )
    SELECT
        PacienteId, 1, 'CONSULTA', 20, 'REGULAR',
        DATEADD(MONTH, -30, SYSDATETIME())
    FROM dbo.Paciente
    WHERE CodigoPaciente = 'PAC-004';
END;
GO

/* PROCEDIMIENTO A. MARCAR PACIENTES SIN ATENCION RECIENTE */
CREATE OR ALTER PROCEDURE dbo.usp_MarcarPacientesInactivos
    @MesesSinAtencion INT,
    @PacientesMarcados INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        SET @PacientesMarcados = 0;

        IF @MesesSinAtencion IS NULL OR @MesesSinAtencion <= 0
        BEGIN
            ;THROW 50043, 'Los meses sin atencion deben ser mayores que cero.', 1;
        END;

        DECLARE @FechaLimite DATETIME2 =
            DATEADD(MONTH, -@MesesSinAtencion, SYSDATETIME());

        UPDATE P
        SET P.Estado = 'I'
        FROM dbo.Paciente AS P
        WHERE P.Estado = 'A'
          AND EXISTS
              (SELECT 1 FROM dbo.Atencion AS A WHERE A.PacienteId = P.PacienteId)
          AND NOT EXISTS
              (
                  SELECT 1
                  FROM dbo.Atencion AS A
                  WHERE A.PacienteId = P.PacienteId
                    AND A.FechaAtencion >= @FechaLimite
              );

        -- Leer @@ROWCOUNT inmediatamente despues del UPDATE.
        SET @PacientesMarcados = @@ROWCOUNT;
    END TRY
    BEGIN CATCH
        THROW;
    END CATCH;
END;
GO

/* PRUEBA PARTE A */
DECLARE @N INT;
EXEC dbo.usp_MarcarPacientesInactivos
    @MesesSinAtencion = 24,
    @PacientesMarcados = @N OUTPUT;

SELECT @N AS PacientesMarcados;
SELECT CodigoPaciente, Estado FROM dbo.Paciente ORDER BY PacienteId;
GO

/* PARTE B. REPORTE DE ATENCIONES POR TIPO Y RANGO DE FECHAS */
CREATE OR ALTER PROCEDURE dbo.usp_ReporteAtencionesPorTipo
    @Desde DATE,
    @Hasta DATE
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        IF @Desde IS NULL OR @Hasta IS NULL OR @Desde > @Hasta
        BEGIN
            ;THROW 50044, 'El rango de fechas es obligatorio y Desde no puede ser mayor que Hasta.', 1;
        END;

        SELECT
            A.TipoAtencion,
            COUNT(*) AS TotalAtenciones,
            AVG(CAST(A.DuracionMinutos AS DECIMAL(10,2))) AS PromedioMinutos
        FROM dbo.Atencion AS A
        WHERE A.FechaAtencion >= @Desde
          AND A.FechaAtencion < DATEADD(DAY, 1, @Hasta)
        GROUP BY A.TipoAtencion
        ORDER BY A.TipoAtencion;
    END TRY
    BEGIN CATCH
        THROW;
    END CATCH;
END;
GO

/* PRUEBA PARTE B: ULTIMOS SIETE DIAS */
DECLARE @D DATE = CAST(DATEADD(DAY, -7, SYSDATETIME()) AS DATE);
DECLARE @H DATE = CAST(SYSDATETIME() AS DATE);

EXEC dbo.usp_ReporteAtencionesPorTipo @Desde = @D, @Hasta = @H;
GO
