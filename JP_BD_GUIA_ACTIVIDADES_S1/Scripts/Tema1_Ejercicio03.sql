/* ============================================================
   TEMA 01 - EJERCICIO 03
   PROCEDIMIENTO ALMACENADO: REGISTRAR ATENCION
   Requiere ejercicios 01 y 02 ejecutados.
   Los casos 1, 2 y 3 insertan exactamente 3 atenciones.
   Los casos posteriores prueban errores y no insertan registros.
   ============================================================ */
USE BDDataSaludTema01;
GO

CREATE OR ALTER PROCEDURE dbo.usp_RegistrarAtencion
    @PacienteId INT,
    @EstablecimientoId INT,
    @TipoAtencion VARCHAR(30),
    @DuracionMinutos INT,
    @AtencionId INT OUTPUT,
    @Clasificacion VARCHAR(20) OUTPUT,
    @Mensaje VARCHAR(300) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        SET @AtencionId = NULL;
        SET @Clasificacion = NULL;
        SET @Mensaje = NULL;

        -- Validar paciente: obligatorio, existente y activo.
        IF @PacienteId IS NULL
        BEGIN
            ;THROW 50031, 'El identificador del paciente es obligatorio.', 1;
        END;

        IF NOT EXISTS
        (
            SELECT 1 FROM dbo.Paciente
            WHERE PacienteId = @PacienteId
        )
        BEGIN
            ;THROW 50032, 'El paciente indicado no existe.', 1;
        END;

        IF NOT EXISTS
        (
            SELECT 1 FROM dbo.Paciente
            WHERE PacienteId = @PacienteId AND Estado = 'A'
        )
        BEGIN
            ;THROW 50033, 'El paciente se encuentra inactivo.', 1;
        END;

        -- Validar establecimiento: obligatorio, existente y activo.
        IF @EstablecimientoId IS NULL
        BEGIN
            ;THROW 50034, 'El identificador del establecimiento es obligatorio.', 1;
        END;

        IF NOT EXISTS
        (
            SELECT 1 FROM dbo.EstablecimientoSalud
            WHERE EstablecimientoId = @EstablecimientoId
        )
        BEGIN
            ;THROW 50035, 'El establecimiento indicado no existe.', 1;
        END;

        IF NOT EXISTS
        (
            SELECT 1 FROM dbo.EstablecimientoSalud
            WHERE EstablecimientoId = @EstablecimientoId AND Estado = 'A'
        )
        BEGIN
            ;THROW 50036, 'El establecimiento se encuentra inactivo.', 1;
        END;

        -- Validar tipo de atencion.
        IF @TipoAtencion IS NULL OR LTRIM(RTRIM(@TipoAtencion)) = ''
        BEGIN
            ;THROW 50037, 'El tipo de atencion es obligatorio.', 1;
        END;

        IF @TipoAtencion NOT IN ('CONSULTA','CONTROL','VACUNACION')
        BEGIN
            ;THROW 50038, 'El tipo de atencion indicado no es valido.', 1;
        END;

        -- Validar duracion.
        IF @DuracionMinutos IS NULL OR @DuracionMinutos <= 0
        BEGIN
            ;THROW 50039, 'La duracion debe ser mayor que cero.', 1;
        END;

        -- Reutilizar la funcion escalar del ejercicio 02.
        SET @Clasificacion = dbo.ufn_ClasificarDuracionAtencion(@DuracionMinutos);

        IF @Clasificacion IS NULL
        BEGIN
            ;THROW 50040, 'No fue posible clasificar la duracion.', 1;
        END;

        -- Insertar y recuperar el ID generado.
        INSERT INTO dbo.Atencion
        (
            PacienteId, EstablecimientoId, TipoAtencion,
            DuracionMinutos, ClasificacionDuracion
        )
        VALUES
        (
            @PacienteId, @EstablecimientoId, @TipoAtencion,
            @DuracionMinutos, @Clasificacion
        );

        SET @AtencionId = CONVERT(INT, SCOPE_IDENTITY());
        SET @Mensaje = CONCAT('Atencion registrada correctamente. Codigo: ', @AtencionId, '.');
    END TRY
    BEGIN CATCH
        SET @Mensaje = CONCAT(
            'Error ', ERROR_NUMBER(),
            ' en ', COALESCE(ERROR_PROCEDURE(), 'dbo.usp_RegistrarAtencion'),
            ', linea ', ERROR_LINE(), ': ', ERROR_MESSAGE()
        );
        THROW;
    END CATCH;
END;
GO

/* LIMPIEZA CONTROLADA DE LAS TRES FILAS DE PRUEBA DEL EJERCICIO 03.
   Permite volver a ejecutar este archivo sin duplicar esos tres registros.
   No elimina la atencion de apoyo PAC-004 que utiliza el ejercicio 06. */
DELETE FROM dbo.Atencion
WHERE (PacienteId = 1 AND EstablecimientoId = 1
       AND TipoAtencion = 'CONSULTA' AND DuracionMinutos = 20)
   OR (PacienteId = 2 AND EstablecimientoId = 2
       AND TipoAtencion = 'CONTROL' AND DuracionMinutos = 12)
   OR (PacienteId = 1 AND EstablecimientoId = 2
       AND TipoAtencion = 'VACUNACION' AND DuracionMinutos = 45);
GO

/* PRUEBA 1. REGISTRO VALIDO: CONSULTA / 20 MINUTOS */
DECLARE @AtencionId1 INT, @Clasificacion1 VARCHAR(20), @Mensaje1 VARCHAR(300);
BEGIN TRY
    EXEC dbo.usp_RegistrarAtencion
        @PacienteId = 1,
        @EstablecimientoId = 1,
        @TipoAtencion = 'CONSULTA',
        @DuracionMinutos = 20,
        @AtencionId = @AtencionId1 OUTPUT,
        @Clasificacion = @Clasificacion1 OUTPUT,
        @Mensaje = @Mensaje1 OUTPUT;
    SELECT @AtencionId1 AS AtencionId, @Clasificacion1 AS Clasificacion, @Mensaje1 AS Mensaje;
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS NumeroError, ERROR_MESSAGE() AS MensajeError;
END CATCH;
GO

/* PRUEBA 2. REGISTRO VALIDO: CONTROL / 12 MINUTOS */
DECLARE @AtencionId2 INT, @Clasificacion2 VARCHAR(20), @Mensaje2 VARCHAR(300);
BEGIN TRY
    EXEC dbo.usp_RegistrarAtencion
        @PacienteId = 2,
        @EstablecimientoId = 2,
        @TipoAtencion = 'CONTROL',
        @DuracionMinutos = 12,
        @AtencionId = @AtencionId2 OUTPUT,
        @Clasificacion = @Clasificacion2 OUTPUT,
        @Mensaje = @Mensaje2 OUTPUT;
    SELECT @AtencionId2 AS AtencionId, @Clasificacion2 AS Clasificacion, @Mensaje2 AS Mensaje;
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS NumeroError, ERROR_MESSAGE() AS MensajeError;
END CATCH;
GO

/* PRUEBA 3. REGISTRO VALIDO: VACUNACION / 45 MINUTOS */
DECLARE @AtencionId3 INT, @Clasificacion3 VARCHAR(20), @Mensaje3 VARCHAR(300);
BEGIN TRY
    EXEC dbo.usp_RegistrarAtencion
        @PacienteId = 1,
        @EstablecimientoId = 2,
        @TipoAtencion = 'VACUNACION',
        @DuracionMinutos = 45,
        @AtencionId = @AtencionId3 OUTPUT,
        @Clasificacion = @Clasificacion3 OUTPUT,
        @Mensaje = @Mensaje3 OUTPUT;
    SELECT @AtencionId3 AS AtencionId, @Clasificacion3 AS Clasificacion, @Mensaje3 AS Mensaje;
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS NumeroError, ERROR_MESSAGE() AS MensajeError;
END CATCH;
GO

/* PRUEBA 4. PACIENTE INACTIVO: ERROR 50033 */
DECLARE @A4 INT, @C4 VARCHAR(20), @M4 VARCHAR(300);
BEGIN TRY
    EXEC dbo.usp_RegistrarAtencion 3, 1, 'CONSULTA', 20, @A4 OUTPUT, @C4 OUTPUT, @M4 OUTPUT;
    SELECT @A4 AS AtencionId, @C4 AS Clasificacion, @M4 AS Mensaje;
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS NumeroError, ERROR_MESSAGE() AS MensajeError;
END CATCH;
GO

/* PRUEBA 5. PACIENTE INEXISTENTE: ERROR 50032 */
DECLARE @A5 INT, @C5 VARCHAR(20), @M5 VARCHAR(300);
BEGIN TRY
    EXEC dbo.usp_RegistrarAtencion 999, 1, 'CONSULTA', 20, @A5 OUTPUT, @C5 OUTPUT, @M5 OUTPUT;
    SELECT @A5 AS AtencionId, @C5 AS Clasificacion, @M5 AS Mensaje;
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS NumeroError, ERROR_MESSAGE() AS MensajeError;
END CATCH;
GO

/* PRUEBA 6. ESTABLECIMIENTO INACTIVO: ERROR 50036 */
DECLARE @A6 INT, @C6 VARCHAR(20), @M6 VARCHAR(300);
BEGIN TRY
    EXEC dbo.usp_RegistrarAtencion 1, 3, 'CONSULTA', 20, @A6 OUTPUT, @C6 OUTPUT, @M6 OUTPUT;
    SELECT @A6 AS AtencionId, @C6 AS Clasificacion, @M6 AS Mensaje;
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS NumeroError, ERROR_MESSAGE() AS MensajeError;
END CATCH;
GO

/* PRUEBA 7. TIPO NO PERMITIDO: ERROR 50038 */
DECLARE @A7 INT, @C7 VARCHAR(20), @M7 VARCHAR(300);
BEGIN TRY
    EXEC dbo.usp_RegistrarAtencion 1, 1, 'LABORATORIO', 20, @A7 OUTPUT, @C7 OUTPUT, @M7 OUTPUT;
    SELECT @A7 AS AtencionId, @C7 AS Clasificacion, @M7 AS Mensaje;
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS NumeroError, ERROR_MESSAGE() AS MensajeError;
END CATCH;
GO

/* PRUEBA 8. DURACION CERO: ERROR 50039 */
DECLARE @A8 INT, @C8 VARCHAR(20), @M8 VARCHAR(300);
BEGIN TRY
    EXEC dbo.usp_RegistrarAtencion 1, 1, 'CONSULTA', 0, @A8 OUTPUT, @C8 OUTPUT, @M8 OUTPUT;
    SELECT @A8 AS AtencionId, @C8 AS Clasificacion, @M8 AS Mensaje;
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS NumeroError, ERROR_MESSAGE() AS MensajeError;
END CATCH;
GO

/* VERIFICACION: DEBEN EXISTIR EXACTAMENTE 3 ATENCIONES */
SELECT
    A.AtencionId, P.CodigoPaciente, E.CodigoEstablecimiento,
    A.TipoAtencion, A.DuracionMinutos, A.ClasificacionDuracion, A.FechaAtencion
FROM dbo.Atencion AS A
INNER JOIN dbo.Paciente AS P ON P.PacienteId = A.PacienteId
INNER JOIN dbo.EstablecimientoSalud AS E ON E.EstablecimientoId = A.EstablecimientoId
ORDER BY A.AtencionId;
GO
