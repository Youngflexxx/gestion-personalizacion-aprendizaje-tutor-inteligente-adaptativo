-- ============================================================================
-- PROYECTO: Solzen — Tutor Inteligente de Micro-Aprendizaje Adaptativo
-- ARCHIVO : 05_sync.sql
-- OBJETIVO: Soporte Offline-First y sincronización bidireccional (idempotente).
-- REQUIERE: 01_schema.sql y 04_triggers.sql
-- ============================================================================

BEGIN;

-- ----------------------------------------------------------------------------
-- 1. Identidad de instancia del servidor (para detectar --reset o cambio de PC)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS servidor_meta (
    clave TEXT PRIMARY KEY,
    valor TEXT NOT NULL
);

INSERT INTO servidor_meta (clave, valor)
VALUES ('instancia_id', gen_random_uuid()::text)
ON CONFLICT (clave) DO NOTHING;

-- ----------------------------------------------------------------------------
-- 2. Trazabilidad e idempotencia en intentos_ejercicio
-- ----------------------------------------------------------------------------
ALTER TABLE intentos_ejercicio
    ADD COLUMN IF NOT EXISTS uuid UUID,
    ADD COLUMN IF NOT EXISTS origen VARCHAR(10) NOT NULL DEFAULT 'ONLINE',
    ADD COLUMN IF NOT EXISTS recibido_en TIMESTAMPTZ NOT NULL DEFAULT NOW();

UPDATE intentos_ejercicio
   SET uuid = gen_random_uuid()
 WHERE uuid IS NULL;

ALTER TABLE intentos_ejercicio
    ALTER COLUMN uuid SET DEFAULT gen_random_uuid(),
    ALTER COLUMN uuid SET NOT NULL;

CREATE UNIQUE INDEX IF NOT EXISTS uq_intentos_uuid
    ON intentos_ejercicio (uuid);

DO $$
BEGIN
    ALTER TABLE intentos_ejercicio
        ADD CONSTRAINT chk_intentos_origen
        CHECK (origen IN ('ONLINE', 'OFFLINE'));
EXCEPTION
    WHEN duplicate_object THEN NULL;
END $$;

-- ----------------------------------------------------------------------------
-- 3. Versionado de contenido por materia y sellos actualizado_en
-- ----------------------------------------------------------------------------
ALTER TABLE materias
    ADD COLUMN IF NOT EXISTS version_contenido BIGINT NOT NULL DEFAULT 1,
    ADD COLUMN IF NOT EXISTS actualizado_en TIMESTAMPTZ NOT NULL DEFAULT NOW();

ALTER TABLE modulos
    ADD COLUMN IF NOT EXISTS actualizado_en TIMESTAMPTZ NOT NULL DEFAULT NOW();

ALTER TABLE lecciones
    ADD COLUMN IF NOT EXISTS actualizado_en TIMESTAMPTZ NOT NULL DEFAULT NOW();

ALTER TABLE ejercicios
    ADD COLUMN IF NOT EXISTS actualizado_en TIMESTAMPTZ NOT NULL DEFAULT NOW();

DROP TRIGGER IF EXISTS trg_materias_actualizado_en ON materias;
CREATE TRIGGER trg_materias_actualizado_en
BEFORE UPDATE ON materias
FOR EACH ROW EXECUTE FUNCTION fn_set_actualizado_en();

DROP TRIGGER IF EXISTS trg_modulos_actualizado_en ON modulos;
CREATE TRIGGER trg_modulos_actualizado_en
BEFORE UPDATE ON modulos
FOR EACH ROW EXECUTE FUNCTION fn_set_actualizado_en();

DROP TRIGGER IF EXISTS trg_lecciones_actualizado_en ON lecciones;
CREATE TRIGGER trg_lecciones_actualizado_en
BEFORE UPDATE ON lecciones
FOR EACH ROW EXECUTE FUNCTION fn_set_actualizado_en();

DROP TRIGGER IF EXISTS trg_ejercicios_actualizado_en ON ejercicios;
CREATE TRIGGER trg_ejercicios_actualizado_en
BEFORE UPDATE ON ejercicios
FOR EACH ROW EXECUTE FUNCTION fn_set_actualizado_en();

-- Si se editan metadatos de la materia directamente, subir version_contenido.
CREATE OR REPLACE FUNCTION fn_bump_version_materia_propia()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.version_contenido = OLD.version_contenido AND (
        NEW.nombre IS DISTINCT FROM OLD.nombre OR
        NEW.descripcion IS DISTINCT FROM OLD.descripcion OR
        NEW.codigo_acceso IS DISTINCT FROM OLD.codigo_acceso OR
        NEW.periodo_academico IS DISTINCT FROM OLD.periodo_academico OR
        NEW.icono IS DISTINCT FROM OLD.icono OR
        NEW.color IS DISTINCT FROM OLD.color OR
        NEW.activa IS DISTINCT FROM OLD.activa
    ) THEN
        NEW.version_contenido := OLD.version_contenido + 1;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_materias_bump_version_propia ON materias;
CREATE TRIGGER trg_materias_bump_version_propia
BEFORE UPDATE ON materias
FOR EACH ROW EXECUTE FUNCTION fn_bump_version_materia_propia();

-- Si cambia cualquier módulo, lección, ejercicio u opción, subir la versión de su materia.
CREATE OR REPLACE FUNCTION fn_bump_version_contenido()
RETURNS TRIGGER AS $$
DECLARE
    v_materia_id BIGINT;
BEGIN
    IF TG_TABLE_NAME = 'modulos' THEN
        v_materia_id := COALESCE(NEW.materia_id, OLD.materia_id);
    ELSIF TG_TABLE_NAME = 'lecciones' THEN
        SELECT m.materia_id INTO v_materia_id
        FROM modulos m
        WHERE m.id = COALESCE(NEW.modulo_id, OLD.modulo_id);
    ELSIF TG_TABLE_NAME = 'ejercicios' THEN
        SELECT m.materia_id INTO v_materia_id
        FROM lecciones l
        JOIN modulos m ON m.id = l.modulo_id
        WHERE l.id = COALESCE(NEW.leccion_id, OLD.leccion_id);
    ELSIF TG_TABLE_NAME = 'opciones_ejercicio' THEN
        SELECT m.materia_id INTO v_materia_id
        FROM ejercicios e
        JOIN lecciones l ON l.id = e.leccion_id
        JOIN modulos m ON m.id = l.modulo_id
        WHERE e.id = COALESCE(NEW.ejercicio_id, OLD.ejercicio_id);
    END IF;

    IF v_materia_id IS NOT NULL THEN
        UPDATE materias
           SET version_contenido = version_contenido + 1,
               actualizado_en = NOW()
         WHERE id = v_materia_id;
    END IF;

    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_modulos_bump_version ON modulos;
CREATE TRIGGER trg_modulos_bump_version
AFTER INSERT OR UPDATE OR DELETE ON modulos
FOR EACH ROW EXECUTE FUNCTION fn_bump_version_contenido();

DROP TRIGGER IF EXISTS trg_lecciones_bump_version ON lecciones;
CREATE TRIGGER trg_lecciones_bump_version
AFTER INSERT OR UPDATE OR DELETE ON lecciones
FOR EACH ROW EXECUTE FUNCTION fn_bump_version_contenido();

DROP TRIGGER IF EXISTS trg_ejercicios_bump_version ON ejercicios;
CREATE TRIGGER trg_ejercicios_bump_version
AFTER INSERT OR UPDATE OR DELETE ON ejercicios
FOR EACH ROW EXECUTE FUNCTION fn_bump_version_contenido();

DROP TRIGGER IF EXISTS trg_opciones_bump_version ON opciones_ejercicio;
CREATE TRIGGER trg_opciones_bump_version
AFTER INSERT OR UPDATE OR DELETE ON opciones_ejercicio
FOR EACH ROW EXECUTE FUNCTION fn_bump_version_contenido();

-- ----------------------------------------------------------------------------
-- 4. Registro de operaciones de sincronización (idempotencia y auditoría)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS sync_operaciones (
    op_id       UUID PRIMARY KEY,
    usuario_id  BIGINT NOT NULL
        REFERENCES usuarios(id) ON DELETE CASCADE,
    tipo        VARCHAR(30) NOT NULL,
    estado      VARCHAR(15) NOT NULL
        CHECK (estado IN ('APLICADA', 'RECHAZADA')),
    motivo      TEXT,
    recibido_en TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_sync_operaciones_usuario
    ON sync_operaciones (usuario_id, recibido_en DESC);

-- ----------------------------------------------------------------------------
-- 5. Zona horaria America/Caracas para la racha diaria (aplica también a BDs
--    existentes que solo ejecutan 05_sync.sql sin --reset)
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

    -- Gamificación: XP, nivel y racha diaria (zona horaria Venezuela).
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

COMMIT;
