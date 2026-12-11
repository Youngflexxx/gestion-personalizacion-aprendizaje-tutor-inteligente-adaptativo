-- ============================================================================
-- PROYECTO: Solzen — Tutor Inteligente de Micro-Aprendizaje Adaptativo
-- ARCHIVO : 04_triggers.sql
-- OBJETIVO: Funciones y disparadores de integridad, adaptación y gamificación.
-- REQUIERE: 01_schema.sql
-- ============================================================================

BEGIN;

-- ----------------------------------------------------------------------------
-- 1. Sello temporal automático del progreso
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_set_actualizado_en()
RETURNS TRIGGER AS $$
BEGIN
    NEW.actualizado_en := NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_progreso_actualizado_en
BEFORE UPDATE ON progreso_modulo_usuario
FOR EACH ROW EXECUTE FUNCTION fn_set_actualizado_en();

-- ----------------------------------------------------------------------------
-- 2. Solo DOCENTE o ADMIN pueden ser dueños de una materia
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_validar_rol_docente()
RETURNS TRIGGER AS $$
DECLARE
    v_rol VARCHAR(30);
BEGIN
    SELECT r.nombre
      INTO v_rol
      FROM usuarios u
      JOIN roles r ON r.id = u.rol_id
     WHERE u.id = NEW.docente_id;

    IF v_rol IS NULL OR v_rol NOT IN ('DOCENTE', 'ADMIN') THEN
        RAISE EXCEPTION
            'El usuario % no tiene rol DOCENTE o ADMIN.', NEW.docente_id;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_materias_validar_docente
BEFORE INSERT OR UPDATE OF docente_id ON materias
FOR EACH ROW EXECUTE FUNCTION fn_validar_rol_docente();

-- ----------------------------------------------------------------------------
-- 3. Inicialización de gamificación para estudiantes
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_inicializar_estudiante()
RETURNS TRIGGER AS $$
DECLARE
    v_rol VARCHAR(30);
BEGIN
    SELECT nombre INTO v_rol FROM roles WHERE id = NEW.rol_id;

    IF v_rol = 'ESTUDIANTE' THEN
        INSERT INTO gamificacion_usuario (usuario_id)
        VALUES (NEW.id)
        ON CONFLICT (usuario_id) DO NOTHING;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_usuarios_inicializar
AFTER INSERT ON usuarios
FOR EACH ROW EXECUTE FUNCTION fn_inicializar_estudiante();

-- ----------------------------------------------------------------------------
-- 4. Al inscribirse en una materia, crear progreso para todos sus módulos
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_inicializar_progreso_materia()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO gamificacion_usuario (usuario_id)
    VALUES (NEW.estudiante_id)
    ON CONFLICT (usuario_id) DO NOTHING;

    INSERT INTO progreso_modulo_usuario (
        usuario_id, modulo_id, nivel_dominio, dificultad_actual,
        racha_errores_consecutivos, estado
    )
    SELECT
        NEW.estudiante_id, m.id, 20.00, 1, 0, 'EN_PROGRESO'
    FROM modulos m
    WHERE m.materia_id = NEW.materia_id
      AND m.activo = TRUE
    ON CONFLICT (usuario_id, modulo_id) DO NOTHING;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_materia_estudiantes_inicializar
AFTER INSERT ON materia_estudiantes
FOR EACH ROW EXECUTE FUNCTION fn_inicializar_progreso_materia();

-- Si el docente agrega un módulo nuevo, crear progreso para los ya inscritos.
CREATE OR REPLACE FUNCTION fn_inicializar_progreso_modulo()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO progreso_modulo_usuario (
        usuario_id, modulo_id, nivel_dominio, dificultad_actual,
        racha_errores_consecutivos, estado
    )
    SELECT
        me.estudiante_id, NEW.id, 20.00, 1, 0, 'EN_PROGRESO'
    FROM materia_estudiantes me
    WHERE me.materia_id = NEW.materia_id
    ON CONFLICT (usuario_id, modulo_id) DO NOTHING;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_modulos_inicializar_progreso
AFTER INSERT ON modulos
FOR EACH ROW EXECUTE FUNCTION fn_inicializar_progreso_modulo();

-- ----------------------------------------------------------------------------
-- 5. Validación de opciones por tipo de ejercicio
--    - MC / TF / FILL: al menos 2 opciones y exactamente una correcta.
--    - TF: exactamente 2 opciones.
--    - ORDER_QUERY: al menos 2 bloques, todos con orden y sin "correcta".
--    Se ejecuta al hacer COMMIT para ver el conjunto completo.
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_validar_opciones_de_ejercicio(p_ejercicio_id BIGINT)
RETURNS VOID AS $$
DECLARE
    v_tipo      VARCHAR(30);
    v_total     INTEGER;
    v_correctas INTEGER;
    v_con_orden INTEGER;
BEGIN
    SELECT tipo_ejercicio INTO v_tipo
    FROM ejercicios
    WHERE id = p_ejercicio_id;

    IF v_tipo IS NULL THEN
        RETURN; -- El ejercicio fue eliminado en la misma transacción.
    END IF;

    SELECT
        COUNT(*),
        COUNT(*) FILTER (WHERE es_correcta),
        COUNT(*) FILTER (WHERE orden_correcto IS NOT NULL)
    INTO v_total, v_correctas, v_con_orden
    FROM opciones_ejercicio
    WHERE ejercicio_id = p_ejercicio_id;

    IF v_tipo = 'ORDER_QUERY' THEN
        IF v_total < 2 THEN
            RAISE EXCEPTION
                'ORDER_QUERY requiere al menos 2 bloques (ejercicio %).',
                p_ejercicio_id;
        END IF;
        IF v_con_orden <> v_total THEN
            RAISE EXCEPTION
                'ORDER_QUERY requiere orden_correcto en todos los bloques (ejercicio %).',
                p_ejercicio_id;
        END IF;
        IF v_correctas <> 0 THEN
            RAISE EXCEPTION
                'ORDER_QUERY no usa es_correcta; usa orden_correcto (ejercicio %).',
                p_ejercicio_id;
        END IF;
    ELSE
        IF v_total < 2 THEN
            RAISE EXCEPTION
                'El ejercicio % requiere al menos 2 opciones.', p_ejercicio_id;
        END IF;
        IF v_correctas <> 1 THEN
            RAISE EXCEPTION
                'El ejercicio % debe tener exactamente una opción correcta (tiene %).',
                p_ejercicio_id, v_correctas;
        END IF;
        IF v_tipo = 'TRUE_FALSE' AND v_total <> 2 THEN
            RAISE EXCEPTION
                'TRUE_FALSE requiere exactamente 2 opciones (ejercicio %).',
                p_ejercicio_id;
        END IF;
    END IF;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION fn_validar_opciones_ejercicio()
RETURNS TRIGGER AS $$
BEGIN
    PERFORM fn_validar_opciones_de_ejercicio(
        COALESCE(NEW.ejercicio_id, OLD.ejercicio_id)
    );
    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

CREATE CONSTRAINT TRIGGER trg_opciones_validar
AFTER INSERT OR UPDATE OR DELETE ON opciones_ejercicio
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW EXECUTE FUNCTION fn_validar_opciones_ejercicio();

CREATE OR REPLACE FUNCTION fn_validar_ejercicio_opciones()
RETURNS TRIGGER AS $$
BEGIN
    PERFORM fn_validar_opciones_de_ejercicio(NEW.id);
    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

CREATE CONSTRAINT TRIGGER trg_ejercicio_opciones_validar
AFTER INSERT OR UPDATE OF tipo_ejercicio ON ejercicios
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW EXECUTE FUNCTION fn_validar_ejercicio_opciones();

-- ----------------------------------------------------------------------------
-- 6. Motor adaptativo y gamificación por intento
--    Se ejecuta después de insertar el intento; completa los campos de
--    auditoría y actualiza progreso, XP, nivel y racha en una sola transacción.
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_procesar_intento_adaptativo()
RETURNS TRIGGER AS $$
DECLARE
    v_modulo_id          BIGINT;
    v_tiempo_ref_ms      INTEGER;
    v_dificultad         SMALLINT;
    v_dominio_actual     NUMERIC(5,2);
    v_errores_previos    SMALLINT;
    v_delta              NUMERIC(5,2);
    v_dominio_nuevo      NUMERIC(5,2);
    v_errores_nuevos     SMALLINT;
    v_dificultad_base    SMALLINT;
    v_dificultad_nueva   SMALLINT;
    v_estado             VARCHAR(20);
    v_xp                 INTEGER := 0;
    v_xp_total           INTEGER;
    v_nivel              SMALLINT;
    v_racha_actual       INTEGER;
    v_mejor_racha        INTEGER;
    v_ultima_fecha       DATE;
    v_fecha_hoy          DATE;
    v_racha_nueva        INTEGER;
BEGIN
    SELECT l.modulo_id, (e.tiempo_estimado_seg * 1000), e.nivel_dificultad
      INTO v_modulo_id, v_tiempo_ref_ms, v_dificultad
      FROM ejercicios e
      JOIN lecciones l ON l.id = e.leccion_id
     WHERE e.id = NEW.ejercicio_id;

    IF v_modulo_id IS NULL THEN
        RAISE EXCEPTION 'El ejercicio % no existe o no tiene lección.', NEW.ejercicio_id;
    END IF;

    INSERT INTO progreso_modulo_usuario (usuario_id, modulo_id)
    VALUES (NEW.usuario_id, v_modulo_id)
    ON CONFLICT (usuario_id, modulo_id) DO NOTHING;

    SELECT nivel_dominio, racha_errores_consecutivos
      INTO v_dominio_actual, v_errores_previos
      FROM progreso_modulo_usuario
     WHERE usuario_id = NEW.usuario_id
       AND modulo_id = v_modulo_id
     FOR UPDATE;

    IF NEW.es_correcto THEN
        IF NEW.tiempo_respuesta_ms <= v_tiempo_ref_ms THEN
            v_delta := 6 + v_dificultad;
        ELSE
            v_delta := 3 + (0.5 * v_dificultad);
        END IF;
        v_errores_nuevos := 0;
        v_xp := 10 + (2 * v_dificultad)
            + CASE WHEN NEW.tiempo_respuesta_ms <= v_tiempo_ref_ms THEN 3 ELSE 0 END;
    ELSE
        v_delta := -(8 - v_dificultad);
        v_errores_nuevos := v_errores_previos + 1;
        v_xp := 0;
    END IF;

    -- El repaso da la mitad del XP, pero cuenta igual para el dominio.
    IF NEW.contexto = 'REPASO' THEN
        v_xp := v_xp / 2;
    END IF;

    v_dominio_nuevo := LEAST(100.00, GREATEST(0.00, v_dominio_actual + v_delta));

    v_dificultad_base := CASE
        WHEN v_dominio_nuevo < 25 THEN 1
        WHEN v_dominio_nuevo < 45 THEN 2
        WHEN v_dominio_nuevo < 65 THEN 3
        WHEN v_dominio_nuevo < 85 THEN 4
        ELSE 5
    END;

    v_dificultad_nueva := CASE
        WHEN v_errores_nuevos >= 2 THEN GREATEST(1, v_dificultad_base - 1)
        ELSE v_dificultad_base
    END;

    v_estado := CASE
        WHEN v_dominio_nuevo >= 85 THEN 'DOMINADO'
        ELSE 'EN_PROGRESO'
    END;

    UPDATE progreso_modulo_usuario
       SET nivel_dominio = v_dominio_nuevo,
           dificultad_actual = v_dificultad_nueva,
           racha_errores_consecutivos = v_errores_nuevos,
           estado = v_estado
     WHERE usuario_id = NEW.usuario_id
       AND modulo_id = v_modulo_id;

    -- Completar la fila del intento con los valores calculados.
    UPDATE intentos_ejercicio
       SET dificultad_al_momento = v_dificultad,
           dominio_antes = v_dominio_actual,
           dominio_despues = v_dominio_nuevo,
           xp_ganado = v_xp
     WHERE id = NEW.id;

    -- Gamificación: XP, nivel y racha diaria.
    SELECT xp_total, racha_dias_actual, mejor_racha_dias, ultima_fecha_practica
      INTO v_xp_total, v_racha_actual, v_mejor_racha, v_ultima_fecha
      FROM gamificacion_usuario
     WHERE usuario_id = NEW.usuario_id
     FOR UPDATE;

    IF v_xp_total IS NULL THEN
        INSERT INTO gamificacion_usuario (usuario_id)
        VALUES (NEW.usuario_id)
        ON CONFLICT (usuario_id) DO NOTHING;
        v_xp_total := 0;
        v_racha_actual := 0;
        v_mejor_racha := 0;
        v_ultima_fecha := NULL;
    END IF;

    v_fecha_hoy := (NEW.fecha_intento AT TIME ZONE 'America/Caracas')::DATE;

    IF v_ultima_fecha IS NULL THEN
        v_racha_nueva := 1;
    ELSIF v_fecha_hoy = v_ultima_fecha THEN
        v_racha_nueva := GREATEST(1, v_racha_actual);
    ELSIF v_fecha_hoy = v_ultima_fecha + 1 THEN
        v_racha_nueva := v_racha_actual + 1;
    ELSIF v_fecha_hoy > v_ultima_fecha + 1 THEN
        v_racha_nueva := 1;
    ELSE
        -- Inserciones históricas fuera de orden: no reducimos la racha.
        v_racha_nueva := GREATEST(1, v_racha_actual);
    END IF;

    v_xp_total := v_xp_total + v_xp;
    v_nivel := (1 + (v_xp_total / 100))::SMALLINT;

    UPDATE gamificacion_usuario
       SET xp_total = v_xp_total,
           nivel_actual = v_nivel,
           racha_dias_actual = v_racha_nueva,
           mejor_racha_dias = GREATEST(v_mejor_racha, v_racha_nueva),
           ultima_fecha_practica = GREATEST(
               COALESCE(v_ultima_fecha, v_fecha_hoy), v_fecha_hoy
           )
     WHERE usuario_id = NEW.usuario_id;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_intentos_adaptativo
AFTER INSERT ON intentos_ejercicio
FOR EACH ROW EXECUTE FUNCTION fn_procesar_intento_adaptativo();

-- ----------------------------------------------------------------------------
-- 7. Insignia automática de racha de 3 días
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_otorgar_insignias()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.racha_dias_actual >= 3 THEN
        INSERT INTO usuario_insignias (usuario_id, insignia_id)
        SELECT NEW.usuario_id, i.id
        FROM insignias i
        WHERE i.codigo = 'RACHA_3'
        ON CONFLICT (usuario_id, insignia_id) DO NOTHING;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_gamificacion_insignias
AFTER UPDATE ON gamificacion_usuario
FOR EACH ROW EXECUTE FUNCTION fn_otorgar_insignias();

COMMIT;
