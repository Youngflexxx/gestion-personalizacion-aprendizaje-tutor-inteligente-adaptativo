-- ============================================================================
-- PROYECTO: Solzen — Tutor Inteligente de Micro-Aprendizaje Adaptativo
-- ARCHIVO : 01_schema.sql
-- SGBD    : PostgreSQL 16
-- OBJETIVO: Modelo relacional v2 con materias, inscripciones, intentos por
--           sesión y recompensas de lección.
--
-- ORDEN DE APLICACIÓN:
--   01_schema.sql -> 04_triggers.sql -> 05_sync.sql -> 03_seed.sql -> 02_views.sql
-- ============================================================================

BEGIN;

-- 1. ROLES -------------------------------------------------------------------
CREATE TABLE roles (
    id     SMALLINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nombre VARCHAR(30) NOT NULL UNIQUE
        CHECK (nombre IN ('ESTUDIANTE', 'DOCENTE', 'ADMIN'))
);

-- 2. USUARIOS ----------------------------------------------------------------
CREATE TABLE usuarios (
    id             BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    rol_id         SMALLINT NOT NULL
        REFERENCES roles(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    nombre_completo VARCHAR(120) NOT NULL
        CHECK (char_length(btrim(nombre_completo)) > 1),
    correo         VARCHAR(150) NOT NULL UNIQUE,
    password_hash  TEXT, -- NULL en perfiles locales; reservado para auth futura
    activo         BOOLEAN NOT NULL DEFAULT TRUE,
    creado_en      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 3. MATERIAS (cada docente es dueño de sus materias) -------------------------
CREATE TABLE materias (
    id                BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    docente_id        BIGINT NOT NULL
        REFERENCES usuarios(id) ON DELETE RESTRICT,
    nombre            VARCHAR(120) NOT NULL
        CHECK (char_length(btrim(nombre)) > 1),
    descripcion       TEXT NOT NULL DEFAULT '',
    codigo_acceso     VARCHAR(30) NOT NULL UNIQUE
        CHECK (codigo_acceso ~ '^[A-Z0-9][A-Z0-9_-]{2,29}$'),
    periodo_academico VARCHAR(30) NOT NULL DEFAULT '',
    icono             VARCHAR(50) NOT NULL DEFAULT 'menu_book',
    color             VARCHAR(20) NOT NULL DEFAULT '#5A5BD6',
    activa            BOOLEAN NOT NULL DEFAULT TRUE,
    creado_en         TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 4. INSCRIPCIONES DE ESTUDIANTES EN MATERIAS (N:M) ---------------------------
CREATE TABLE materia_estudiantes (
    materia_id        BIGINT NOT NULL
        REFERENCES materias(id) ON DELETE CASCADE,
    estudiante_id     BIGINT NOT NULL
        REFERENCES usuarios(id) ON DELETE CASCADE,
    fecha_inscripcion TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (materia_id, estudiante_id)
);

-- 5. MÓDULOS TEMÁTICOS (pertenecen a una materia) -----------------------------
CREATE TABLE modulos (
    id          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    materia_id  BIGINT NOT NULL
        REFERENCES materias(id) ON DELETE CASCADE,
    titulo      VARCHAR(120) NOT NULL
        CHECK (char_length(btrim(titulo)) > 1),
    descripcion TEXT NOT NULL DEFAULT '',
    orden       SMALLINT NOT NULL CHECK (orden > 0),
    icono       VARCHAR(50) NOT NULL DEFAULT 'layers',
    activo      BOOLEAN NOT NULL DEFAULT TRUE,
    UNIQUE (materia_id, orden)
);

-- 6. LECCIONES (micro-unidades dentro de un módulo) ---------------------------
CREATE TABLE lecciones (
    id             BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    modulo_id      BIGINT NOT NULL
        REFERENCES modulos(id) ON DELETE CASCADE,
    titulo         VARCHAR(150) NOT NULL
        CHECK (char_length(btrim(titulo)) > 1),
    resumen_teorico TEXT,
    orden          SMALLINT NOT NULL CHECK (orden > 0),
    xp_recompensa  INTEGER NOT NULL DEFAULT 20 CHECK (xp_recompensa >= 0),
    activo         BOOLEAN NOT NULL DEFAULT TRUE,
    UNIQUE (modulo_id, orden)
);

-- 7. EJERCICIOS ---------------------------------------------------------------
CREATE TABLE ejercicios (
    id                    BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    leccion_id            BIGINT NOT NULL
        REFERENCES lecciones(id) ON DELETE CASCADE,
    tipo_ejercicio        VARCHAR(30) NOT NULL CHECK (
        tipo_ejercicio IN ('MULTIPLE_CHOICE', 'TRUE_FALSE', 'FILL_SQL', 'ORDER_QUERY')
    ),
    nivel_dificultad      SMALLINT NOT NULL CHECK (nivel_dificultad BETWEEN 1 AND 5),
    enunciado             TEXT NOT NULL
        CHECK (char_length(btrim(enunciado)) > 3),
    fragmento_codigo      TEXT,
    tiempo_estimado_seg   SMALLINT NOT NULL DEFAULT 30 CHECK (tiempo_estimado_seg > 0),
    explicacion_pedagogica TEXT NOT NULL
        CHECK (char_length(btrim(explicacion_pedagogica)) > 3),
    activo                BOOLEAN NOT NULL DEFAULT TRUE
);

-- 8. OPCIONES DE EJERCICIO (1FN: un valor atómico por fila) ------------------
CREATE TABLE opciones_ejercicio (
    id            BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    ejercicio_id  BIGINT NOT NULL
        REFERENCES ejercicios(id) ON DELETE CASCADE,
    texto_opcion  TEXT NOT NULL
        CHECK (char_length(btrim(texto_opcion)) > 0),
    es_correcta   BOOLEAN NOT NULL DEFAULT FALSE,
    orden_correcto SMALLINT CHECK (orden_correcto IS NULL OR orden_correcto > 0)
);

-- 9. INTENTOS DE EJERCICIO (historial transaccional inmutable) ---------------
CREATE TABLE intentos_ejercicio (
    id                    BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    usuario_id            BIGINT NOT NULL
        REFERENCES usuarios(id) ON DELETE CASCADE,
    ejercicio_id          BIGINT NOT NULL
        REFERENCES ejercicios(id) ON DELETE RESTRICT,
    sesion_id             UUID NOT NULL,
    contexto              VARCHAR(10) NOT NULL DEFAULT 'LECCION'
        CHECK (contexto IN ('LECCION', 'REPASO')),
    es_correcto           BOOLEAN NOT NULL,
    tiempo_respuesta_ms   INTEGER NOT NULL CHECK (tiempo_respuesta_ms > 0),
    dificultad_al_momento SMALLINT NOT NULL CHECK (dificultad_al_momento BETWEEN 1 AND 5),
    dominio_antes         NUMERIC(5,2) NOT NULL DEFAULT 20.00
        CHECK (dominio_antes BETWEEN 0 AND 100),
    dominio_despues       NUMERIC(5,2) NOT NULL DEFAULT 20.00
        CHECK (dominio_despues BETWEEN 0 AND 100),
    xp_ganado             INTEGER NOT NULL DEFAULT 0 CHECK (xp_ganado >= 0),
    fecha_intento         TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 10. PROGRESO Y ESTADO ADAPTATIVO POR MÓDULO --------------------------------
CREATE TABLE progreso_modulo_usuario (
    usuario_id              BIGINT NOT NULL
        REFERENCES usuarios(id) ON DELETE CASCADE,
    modulo_id               BIGINT NOT NULL
        REFERENCES modulos(id) ON DELETE CASCADE,
    nivel_dominio           NUMERIC(5,2) NOT NULL DEFAULT 20.00
        CHECK (nivel_dominio BETWEEN 0 AND 100),
    dificultad_actual       SMALLINT NOT NULL DEFAULT 1
        CHECK (dificultad_actual BETWEEN 1 AND 5),
    racha_errores_consecutivos SMALLINT NOT NULL DEFAULT 0
        CHECK (racha_errores_consecutivos >= 0),
    estado                  VARCHAR(20) NOT NULL DEFAULT 'EN_PROGRESO'
        CHECK (estado IN ('BLOQUEADO', 'EN_PROGRESO', 'DOMINADO')),
    actualizado_en          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (usuario_id, modulo_id)
);

-- 11. GAMIFICACIÓN DEL USUARIO (1:1 con estudiantes) --------------------------
CREATE TABLE gamificacion_usuario (
    usuario_id           BIGINT PRIMARY KEY
        REFERENCES usuarios(id) ON DELETE CASCADE,
    xp_total             INTEGER NOT NULL DEFAULT 0 CHECK (xp_total >= 0),
    nivel_actual         SMALLINT NOT NULL DEFAULT 1 CHECK (nivel_actual >= 1),
    racha_dias_actual    INTEGER NOT NULL DEFAULT 0 CHECK (racha_dias_actual >= 0),
    mejor_racha_dias     INTEGER NOT NULL DEFAULT 0 CHECK (mejor_racha_dias >= 0),
    ultima_fecha_practica DATE
);

-- 12. INSIGNIAS Y LOGROS -----------------------------------------------------
CREATE TABLE insignias (
    id          SMALLINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    codigo      VARCHAR(40) NOT NULL UNIQUE,
    nombre      VARCHAR(80) NOT NULL,
    descripcion TEXT NOT NULL,
    icono       VARCHAR(50) NOT NULL DEFAULT 'military_tech'
);

CREATE TABLE usuario_insignias (
    usuario_id    BIGINT NOT NULL
        REFERENCES usuarios(id) ON DELETE CASCADE,
    insignia_id   SMALLINT NOT NULL
        REFERENCES insignias(id) ON DELETE RESTRICT,
    fecha_obtencion TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (usuario_id, insignia_id)
);

-- 13. RECOMPENSAS DE LECCIÓN (bonus pagado una sola vez) ---------------------
CREATE TABLE recompensas_leccion (
    usuario_id  BIGINT NOT NULL
        REFERENCES usuarios(id) ON DELETE CASCADE,
    leccion_id  BIGINT NOT NULL
        REFERENCES lecciones(id) ON DELETE CASCADE,
    xp_bonus    INTEGER NOT NULL CHECK (xp_bonus >= 0),
    otorgado_en TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (usuario_id, leccion_id)
);

-- ============================================================================
-- ÍNDICES
-- ============================================================================
CREATE INDEX idx_usuarios_rol ON usuarios (rol_id);
CREATE INDEX idx_materias_docente ON materias (docente_id);
CREATE INDEX idx_materia_estudiantes_estudiante
    ON materia_estudiantes (estudiante_id);
CREATE INDEX idx_modulos_materia ON modulos (materia_id);
CREATE INDEX idx_lecciones_modulo ON lecciones (modulo_id);
CREATE INDEX idx_ejercicios_leccion_dificultad
    ON ejercicios (leccion_id, nivel_dificultad) WHERE activo = TRUE;
CREATE INDEX idx_opciones_ejercicio ON opciones_ejercicio (ejercicio_id);
CREATE UNIQUE INDEX uq_opciones_orden
    ON opciones_ejercicio (ejercicio_id, orden_correcto)
    WHERE orden_correcto IS NOT NULL;
CREATE INDEX idx_intentos_usuario_fecha
    ON intentos_ejercicio (usuario_id, fecha_intento DESC);
CREATE INDEX idx_intentos_ejercicio_correcto
    ON intentos_ejercicio (ejercicio_id, es_correcto);
CREATE INDEX idx_intentos_sesion ON intentos_ejercicio (sesion_id);
CREATE INDEX idx_intentos_usuario_ejercicio
    ON intentos_ejercicio (usuario_id, ejercicio_id);
CREATE INDEX idx_progreso_modulo ON progreso_modulo_usuario (modulo_id);
CREATE INDEX idx_progreso_modulo_dominio
    ON progreso_modulo_usuario (modulo_id, nivel_dominio);
CREATE INDEX idx_usuario_insignias_insignia ON usuario_insignias (insignia_id);

COMMIT;
