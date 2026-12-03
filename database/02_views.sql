-- ============================================================================
-- PROYECTO: Solzen — Tutor Inteligente de Micro-Aprendizaje Adaptativo
-- ARCHIVO : 02_views.sql
-- OBJETIVO: Vistas analíticas para el Módulo 4 (Panel Docente) y para el
--           dashboard de fortalezas/debilidades del estudiante.
-- REQUIERE: 01_schema.sql y 04_triggers.sql
-- ============================================================================

BEGIN;

-- ----------------------------------------------------------------------------
-- 1. KPIs por materia
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_kpi_materia AS
WITH inscritos AS (
    SELECT materia_id, COUNT(*) AS estudiantes_inscritos
    FROM materia_estudiantes
    GROUP BY materia_id
),
dominio AS (
    SELECT
        m.materia_id,
        AVG(p.nivel_dominio) AS dominio_promedio
    FROM modulos m
    JOIN progreso_modulo_usuario p ON p.modulo_id = m.id
    JOIN materia_estudiantes me
      ON me.materia_id = m.materia_id
     AND me.estudiante_id = p.usuario_id
    GROUP BY m.materia_id
),
actividad AS (
    SELECT
        me.materia_id,
        COUNT(i.id) AS total_intentos,
        COUNT(DISTINCT CASE
            WHEN i.fecha_intento >= CURRENT_DATE THEN i.usuario_id
        END) AS estudiantes_activos_hoy,
        ROUND(
            (SUM(CASE WHEN i.es_correcto THEN 1 ELSE 0 END)::NUMERIC
                / NULLIF(COUNT(i.id), 0)) * 100,
            2
        ) AS porcentaje_acierto
    FROM materia_estudiantes me
    JOIN intentos_ejercicio i ON i.usuario_id = me.estudiante_id
    JOIN ejercicios e ON e.id = i.ejercicio_id
    JOIN lecciones l ON l.id = e.leccion_id
    JOIN modulos m ON m.id = l.modulo_id AND m.materia_id = me.materia_id
    GROUP BY me.materia_id
)
SELECT
    ma.id AS materia_id,
    ma.nombre AS materia_nombre,
    ma.codigo_acceso,
    ma.docente_id,
    COALESCE(ins.estudiantes_inscritos, 0) AS estudiantes_inscritos,
    ROUND(COALESCE(dom.dominio_promedio, 0), 2) AS dominio_promedio,
    COALESCE(act.estudiantes_activos_hoy, 0) AS estudiantes_activos_hoy,
    COALESCE(act.total_intentos, 0) AS total_intentos,
    COALESCE(act.porcentaje_acierto, 0) AS porcentaje_acierto
FROM materias ma
LEFT JOIN inscritos ins ON ins.materia_id = ma.id
LEFT JOIN dominio dom ON dom.materia_id = ma.id
LEFT JOIN actividad act ON act.materia_id = ma.id;

-- ----------------------------------------------------------------------------
-- 2. Deficiencias por materia, módulo y lección
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_deficiencias_por_materia AS
SELECT
    ma.id AS materia_id,
    ma.nombre AS materia_nombre,
    m.id AS modulo_id,
    m.titulo AS modulo_titulo,
    l.id AS leccion_id,
    l.titulo AS leccion_titulo,
    COUNT(i.id) AS total_intentos,
    SUM(CASE WHEN i.es_correcto = FALSE THEN 1 ELSE 0 END) AS total_errores,
    ROUND(
        (SUM(CASE WHEN i.es_correcto = FALSE THEN 1 ELSE 0 END)::NUMERIC
            / NULLIF(COUNT(i.id), 0)) * 100,
        2
    ) AS porcentaje_error,
    ROUND(AVG(i.tiempo_respuesta_ms) / 1000.0, 2) AS tiempo_promedio_seg
FROM materias ma
JOIN modulos m ON m.materia_id = ma.id
JOIN lecciones l ON l.modulo_id = m.id
JOIN ejercicios e ON e.leccion_id = l.id
JOIN intentos_ejercicio i ON i.ejercicio_id = e.id
JOIN materia_estudiantes me
  ON me.materia_id = ma.id
 AND me.estudiante_id = i.usuario_id
GROUP BY ma.id, ma.nombre, m.id, m.titulo, l.id, l.titulo;

-- ----------------------------------------------------------------------------
-- 3. Semáforo de estudiantes por materia
--    REZAGO < 40 · EN_PROGRESO 40–75 · AVANZADO > 75
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_semaforo_estudiantes AS
WITH dominio AS (
    SELECT
        me.materia_id,
        me.estudiante_id,
        AVG(p.nivel_dominio) AS dominio_promedio
    FROM materia_estudiantes me
    JOIN modulos m ON m.materia_id = me.materia_id
    LEFT JOIN progreso_modulo_usuario p
      ON p.usuario_id = me.estudiante_id
     AND p.modulo_id = m.id
    GROUP BY me.materia_id, me.estudiante_id
)
SELECT
    d.materia_id,
    d.estudiante_id,
    u.nombre_completo,
    ROUND(COALESCE(d.dominio_promedio, 20), 2) AS dominio_promedio,
    COALESCE(g.xp_total, 0) AS xp_total,
    COALESCE(g.racha_dias_actual, 0) AS racha_dias,
    CASE
        WHEN COALESCE(d.dominio_promedio, 20) < 40 THEN 'REZAGO'
        WHEN COALESCE(d.dominio_promedio, 20) <= 75 THEN 'EN_PROGRESO'
        ELSE 'AVANZADO'
    END AS categoria_rendimiento
FROM dominio d
JOIN usuarios u ON u.id = d.estudiante_id
LEFT JOIN gamificacion_usuario g ON g.usuario_id = d.estudiante_id;

-- ----------------------------------------------------------------------------
-- 4. Progreso por lección y estudiante (fortalezas/debilidades y repaso)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_progreso_leccion_usuario AS
SELECT
    i.usuario_id,
    m.id AS materia_id,
    mo.id AS modulo_id,
    mo.titulo AS modulo_titulo,
    l.id AS leccion_id,
    l.titulo AS leccion_titulo,
    COUNT(i.id) AS total_intentos,
    COUNT(*) FILTER (WHERE i.es_correcto) AS correctos,
    COUNT(*) FILTER (WHERE i.es_correcto = FALSE) AS errores,
    ROUND(
        (COUNT(*) FILTER (WHERE i.es_correcto))::NUMERIC
            / NULLIF(COUNT(i.id), 0) * 100,
        2
    ) AS porcentaje_acierto,
    MAX(i.fecha_intento) AS ultimo_intento,
    (ARRAY_AGG(i.es_correcto ORDER BY i.fecha_intento DESC))[1]
        AS ultimo_es_correcto
FROM intentos_ejercicio i
JOIN ejercicios e ON e.id = i.ejercicio_id
JOIN lecciones l ON l.id = e.leccion_id
JOIN modulos mo ON mo.id = l.modulo_id
JOIN materias m ON m.id = mo.materia_id
GROUP BY
    i.usuario_id,
    m.id,
    mo.id,
    mo.titulo,
    l.id,
    l.titulo;

COMMIT;
