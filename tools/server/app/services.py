"""Servicios compartidos entre la API REST y los endpoints de sincronización."""

from __future__ import annotations

import uuid as uuid_lib
from datetime import date, datetime
from decimal import Decimal
from typing import Any

from fastapi import HTTPException

from .schemas import OpcionCreate

SYNC_PROTOCOL_VERSION = 1

MATERIA_SELECT = """
    SELECT
        ma.*,
        u.nombre_completo AS docente_nombre,
        v.estudiantes_inscritos,
        v.dominio_promedio,
        v.estudiantes_activos_hoy,
        v.total_intentos,
        v.porcentaje_acierto
    FROM materias ma
    JOIN usuarios u ON u.id = ma.docente_id
    LEFT JOIN vw_kpi_materia v ON v.materia_id = ma.id
"""


def num(value: Any) -> float | None:
    if value is None:
        return None
    if isinstance(value, Decimal):
        return float(value)
    return value


def jsonable(value: Any) -> Any:
    if isinstance(value, (datetime, date)):
        return value.isoformat()
    if isinstance(value, uuid_lib.UUID):
        return str(value)
    if isinstance(value, Decimal):
        return float(value)
    if isinstance(value, dict):
        return {key: jsonable(item) for key, item in value.items()}
    if isinstance(value, list):
        return [jsonable(item) for item in value]
    return value


def fetch_one(conn, sql: str, params: tuple = ()) -> dict | None:
    return conn.execute(sql, params).fetchone()


def require_one(row: dict | None, message: str) -> dict:
    if row is None:
        raise HTTPException(status_code=404, detail=message)
    return row


def get_instancia_id(conn) -> str | None:
    row = fetch_one(
        conn,
        "SELECT valor FROM servidor_meta WHERE clave = 'instancia_id'",
    )
    return row["valor"] if row else None


def perfil_json(row: dict) -> dict:
    return {
        "id": row["id"],
        "rol_id": row["rol_id"],
        "rol": row.get("rol"),
        "nombre_completo": row["nombre_completo"],
        "correo": row["correo"],
        "activo": row["activo"],
        "creado_en": jsonable(row["creado_en"]),
    }


def materia_json(row: dict) -> dict:
    return {
        "id": row["id"],
        "docente_id": row["docente_id"],
        "docente_nombre": row.get("docente_nombre"),
        "nombre": row["nombre"],
        "descripcion": row["descripcion"],
        "codigo_acceso": row["codigo_acceso"],
        "periodo_academico": row["periodo_academico"],
        "icono": row["icono"],
        "color": row["color"],
        "activa": row["activa"],
        "version_contenido": int(row.get("version_contenido") or 1),
        "creado_en": jsonable(row["creado_en"]),
        "estudiantes_inscritos": int(row.get("estudiantes_inscritos") or 0),
        "dominio_promedio": num(row.get("dominio_promedio")) or 0,
        "estudiantes_activos_hoy": int(row.get("estudiantes_activos_hoy") or 0),
        "total_intentos": int(row.get("total_intentos") or 0),
        "porcentaje_acierto": num(row.get("porcentaje_acierto")) or 0,
    }


def get_materia(conn, materia_id: int) -> dict:
    return require_one(
        fetch_one(conn, MATERIA_SELECT + " WHERE ma.id = %s", (materia_id,)),
        "Materia no encontrada.",
    )


def get_perfil(conn, usuario_id: int) -> dict:
    return require_one(
        fetch_one(
            conn,
            """
            SELECT u.*, r.nombre AS rol
            FROM usuarios u JOIN roles r ON r.id = u.rol_id
            WHERE u.id = %s
            """,
            (usuario_id,),
        ),
        "Perfil no encontrado.",
    )


def require_docente_dueno(conn, materia_id: int, docente_id: int) -> dict:
    materia = get_materia(conn, materia_id)
    if materia["docente_id"] != docente_id:
        raise HTTPException(
            status_code=403,
            detail="Solo el docente dueño puede modificar esta materia.",
        )
    return materia


def require_inscrito(conn, materia_id: int, estudiante_id: int) -> None:
    row = fetch_one(
        conn,
        """
        SELECT 1 AS ok FROM materia_estudiantes
        WHERE materia_id = %s AND estudiante_id = %s
        """,
        (materia_id, estudiante_id),
    )
    if row is None:
        raise HTTPException(
            status_code=403,
            detail="El estudiante no está inscrito en la materia.",
        )


def get_progreso(conn, usuario_id: int, modulo_id: int) -> dict:
    row = fetch_one(
        conn,
        """
        SELECT * FROM progreso_modulo_usuario
        WHERE usuario_id = %s AND modulo_id = %s
        """,
        (usuario_id, modulo_id),
    )
    if row is None:
        return {
            "usuario_id": usuario_id,
            "modulo_id": modulo_id,
            "nivel_dominio": 20.0,
            "dificultad_actual": 1,
            "racha_errores_consecutivos": 0,
            "estado": "EN_PROGRESO",
        }
    return row


def dominio_estudiante_materia(conn, materia_id: int, usuario_id: int) -> float:
    row = fetch_one(
        conn,
        """
        SELECT AVG(p.nivel_dominio) AS promedio
        FROM modulos m
        JOIN progreso_modulo_usuario p ON p.modulo_id = m.id
        WHERE m.materia_id = %s AND m.activo = TRUE AND p.usuario_id = %s
        """,
        (materia_id, usuario_id),
    )
    return num(row["promedio"] if row else None) or 20.0


def get_gamificacion(conn, usuario_id: int) -> dict:
    row = fetch_one(
        conn,
        "SELECT * FROM gamificacion_usuario WHERE usuario_id = %s",
        (usuario_id,),
    )
    if row is None:
        return {
            "usuario_id": usuario_id,
            "xp_total": 0,
            "nivel_actual": 1,
            "racha_dias_actual": 0,
            "mejor_racha_dias": 0,
            "ultima_fecha_practica": None,
        }
    return row


def gamificacion_json(row: dict) -> dict:
    return {
        "usuario_id": row["usuario_id"],
        "xp_total": row["xp_total"],
        "nivel_actual": row["nivel_actual"],
        "racha_dias_actual": row["racha_dias_actual"],
        "mejor_racha_dias": row["mejor_racha_dias"],
        "ultima_fecha_practica": jsonable(row.get("ultima_fecha_practica")),
    }


def progreso_json(row: dict) -> dict:
    return {
        "usuario_id": row["usuario_id"],
        "modulo_id": row["modulo_id"],
        "nivel_dominio": num(row["nivel_dominio"]),
        "dificultad_actual": row["dificultad_actual"],
        "racha_errores_consecutivos": row["racha_errores_consecutivos"],
        "estado": row["estado"],
    }


def modulo_json(row: dict) -> dict:
    return {
        "id": row["id"],
        "materia_id": row["materia_id"],
        "titulo": row["titulo"],
        "descripcion": row["descripcion"],
        "orden": row["orden"],
        "icono": row["icono"],
        "activo": row["activo"],
        "nivel_dominio": num(row.get("nivel_dominio")) or 20,
        "dificultad_actual": row.get("dificultad_actual") or 1,
        "estado": row.get("estado") or "EN_PROGRESO",
    }


def leccion_json(row: dict, bloqueada: bool) -> dict:
    total = int(row["total_ejercicios"] or 0)
    correctos = int(row["correctos"] or 0)
    completada = total > 0 and correctos >= total
    return {
        "id": row["id"],
        "modulo_id": row["modulo_id"],
        "titulo": row["titulo"],
        "resumen_teorico": row["resumen_teorico"],
        "orden": row["orden"],
        "xp_recompensa": row["xp_recompensa"],
        "activo": row["activo"],
        "total_ejercicios": total,
        "correctos": correctos,
        "completada": completada,
        "bloqueada": bloqueada,
    }


def respuesta_correcta(conn, exercise: dict) -> str:
    if exercise["tipo_ejercicio"] == "ORDER_QUERY":
        rows = conn.execute(
            """
            SELECT texto_opcion FROM opciones_ejercicio
            WHERE ejercicio_id = %s ORDER BY orden_correcto
            """,
            (exercise["id"],),
        ).fetchall()
        return " → ".join(row["texto_opcion"] for row in rows)
    row = fetch_one(
        conn,
        """
        SELECT texto_opcion FROM opciones_ejercicio
        WHERE ejercicio_id = %s AND es_correcta ORDER BY id LIMIT 1
        """,
        (exercise["id"],),
    )
    return row["texto_opcion"] if row else ""


def otorgar_insignia(conn, usuario_id: int, codigo: str) -> dict | None:
    row = fetch_one(
        conn,
        """
        INSERT INTO usuario_insignias (usuario_id, insignia_id)
        SELECT %s, i.id FROM insignias i WHERE i.codigo = %s
        ON CONFLICT (usuario_id, insignia_id) DO NOTHING
        RETURNING insignia_id
        """,
        (usuario_id, codigo),
    )
    if row is None:
        return None
    return fetch_one(
        conn,
        "SELECT id, codigo, nombre, descripcion, icono FROM insignias WHERE id = %s",
        (row["insignia_id"],),
    )


def upsert_opciones_ejercicio(
    conn, ejercicio_id: int, opciones: list[OpcionCreate]
) -> None:
    """Actualiza opciones conservando sus IDs para no romper intentos offline."""
    existing_rows = conn.execute(
        "SELECT id FROM opciones_ejercicio WHERE ejercicio_id = %s ORDER BY id",
        (ejercicio_id,),
    ).fetchall()
    existing_ids = [row["id"] for row in existing_rows]
    existing_set = set(existing_ids)

    has_explicit_ids = any(opt.id is not None for opt in opciones)
    paired: list[tuple[int | None, OpcionCreate]] = []
    if has_explicit_ids:
        for opt in opciones:
            target_id = opt.id if opt.id in existing_set else None
            paired.append((target_id, opt))
    else:
        for idx, opt in enumerate(opciones):
            target_id = existing_ids[idx] if idx < len(existing_ids) else None
            paired.append((target_id, opt))

    kept_ids = [target_id for target_id, _ in paired if target_id is not None]
    removed_ids = [eid for eid in existing_ids if eid not in set(kept_ids)]
    if removed_ids:
        conn.execute(
            "DELETE FROM opciones_ejercicio WHERE id = ANY(%s)",
            (removed_ids,),
        )

    # Evitar colisiones transitorias con uq_opciones_orden al reordenar bloques.
    if kept_ids:
        conn.execute(
            "UPDATE opciones_ejercicio SET orden_correcto = NULL WHERE id = ANY(%s)",
            (kept_ids,),
        )

    for target_id, opt in paired:
        if target_id is not None:
            conn.execute(
                """
                UPDATE opciones_ejercicio
                   SET texto_opcion = %s,
                       es_correcta = %s,
                       orden_correcto = %s
                 WHERE id = %s AND ejercicio_id = %s
                """,
                (
                    opt.texto_opcion,
                    opt.es_correcta,
                    opt.orden_correcto,
                    target_id,
                    ejercicio_id,
                ),
            )
        else:
            conn.execute(
                """
                INSERT INTO opciones_ejercicio
                    (ejercicio_id, texto_opcion, es_correcta, orden_correcto)
                VALUES (%s, %s, %s, %s)
                """,
                (
                    ejercicio_id,
                    opt.texto_opcion,
                    opt.es_correcta,
                    opt.orden_correcto,
                ),
            )


def _intento_response(
    conn, attempt: dict, exercise: dict, explanation: str
) -> dict:
    progress = get_progreso(conn, attempt["usuario_id"], exercise["modulo_id"])
    gamification = get_gamificacion(conn, attempt["usuario_id"])
    correct_answer = respuesta_correcta(conn, exercise)
    return {
        "intento": jsonable(attempt),
        "decision": {
            "delta_dominio": float(
                num(attempt["dominio_despues"]) - num(attempt["dominio_antes"])
            ),
            "dominio_actual": num(attempt["dominio_despues"]),
            "dificultad_objetivo": progress["dificultad_actual"],
            "errores_consecutivos": progress["racha_errores_consecutivos"],
            "refuerzo": progress["racha_errores_consecutivos"] >= 2,
            "xp_ganado": attempt["xp_ganado"],
        },
        "es_correcto": bool(attempt["es_correcto"]),
        "explicacion": explanation,
        "respuesta_correcta": correct_answer,
        "progreso": progreso_json(progress),
        "gamificacion": gamificacion_json(gamification),
    }


def aplicar_intento(
    conn,
    *,
    usuario_id: int,
    ejercicio_id: int,
    sesion_id: str,
    contexto: str,
    tiempo_respuesta_ms: int,
    opcion_id: int | None = None,
    orden_opciones: list[int] | None = None,
    attempt_uuid: str | None = None,
    origen: str = "ONLINE",
    fecha_intento: datetime | None = None,
    allow_inactive_exercise: bool = False,
) -> tuple[dict, str]:
    """Valida e inserta un intento; devuelve (respuesta, 'APLICADA'|'DUPLICADA')."""
    active_filter = "" if allow_inactive_exercise else "AND e.activo = TRUE"
    exercise = require_one(
        fetch_one(
            conn,
            f"""
            SELECT e.*, l.modulo_id, m.materia_id
            FROM ejercicios e
            JOIN lecciones l ON l.id = e.leccion_id
            JOIN modulos m ON m.id = l.modulo_id
            WHERE e.id = %s {active_filter}
            """,
            (ejercicio_id,),
        ),
        "Ejercicio no encontrado.",
    )
    require_inscrito(conn, exercise["materia_id"], usuario_id)

    resolved_uuid = attempt_uuid or str(uuid_lib.uuid4())
    existing = fetch_one(
        conn,
        "SELECT * FROM intentos_ejercicio WHERE uuid = %s::uuid",
        (resolved_uuid,),
    )
    if existing is not None:
        return (
            _intento_response(
                conn, existing, exercise, exercise["explicacion_pedagogica"]
            ),
            "DUPLICADA",
        )

    if exercise["tipo_ejercicio"] == "ORDER_QUERY":
        rows = conn.execute(
            """
            SELECT id FROM opciones_ejercicio
            WHERE ejercicio_id = %s
            ORDER BY orden_correcto
            """,
            (ejercicio_id,),
        ).fetchall()
        correct_order = [row["id"] for row in rows]
        if orden_opciones is None:
            raise HTTPException(status_code=400, detail="Falta el orden elegido.")
        is_correct = orden_opciones == correct_order
    else:
        if opcion_id is None:
            raise HTTPException(status_code=400, detail="Falta la opción elegida.")
        option = fetch_one(
            conn,
            """
            SELECT es_correcta FROM opciones_ejercicio
            WHERE id = %s AND ejercicio_id = %s
            """,
            (opcion_id, ejercicio_id),
        )
        if option is None:
            raise HTTPException(
                status_code=400, detail="Opción inválida o modificada."
            )
        is_correct = bool(option["es_correcta"])

    if fecha_intento is not None:
        attempt = fetch_one(
            conn,
            """
            INSERT INTO intentos_ejercicio (
                uuid, usuario_id, ejercicio_id, sesion_id, contexto, es_correcto,
                tiempo_respuesta_ms, dificultad_al_momento, origen, fecha_intento
            )
            VALUES (%s::uuid, %s, %s, %s::uuid, %s, %s, %s, %s, %s, %s)
            RETURNING id
            """,
            (
                resolved_uuid,
                usuario_id,
                ejercicio_id,
                sesion_id,
                contexto,
                is_correct,
                tiempo_respuesta_ms,
                exercise["nivel_dificultad"],
                origen,
                fecha_intento,
            ),
        )
    else:
        attempt = fetch_one(
            conn,
            """
            INSERT INTO intentos_ejercicio (
                uuid, usuario_id, ejercicio_id, sesion_id, contexto, es_correcto,
                tiempo_respuesta_ms, dificultad_al_momento, origen
            )
            VALUES (%s::uuid, %s, %s, %s::uuid, %s, %s, %s, %s, %s)
            RETURNING id
            """,
            (
                resolved_uuid,
                usuario_id,
                ejercicio_id,
                sesion_id,
                contexto,
                is_correct,
                tiempo_respuesta_ms,
                exercise["nivel_dificultad"],
                origen,
            ),
        )
    attempt = fetch_one(
        conn, "SELECT * FROM intentos_ejercicio WHERE id = %s", (attempt["id"],)
    )
    return (
        _intento_response(
            conn, attempt, exercise, exercise["explicacion_pedagogica"]
        ),
        "APLICADA",
    )


def aplicar_finalizacion_sesion(
    conn,
    *,
    sesion_id: str,
    usuario_id: int,
    leccion_id: int,
    vidas_restantes: int,
) -> dict:
    lesson = require_one(
        fetch_one(
            conn,
            """
            SELECT l.*, m.id AS modulo_id, m.titulo AS modulo_titulo,
                   m.materia_id, ma.nombre AS materia_nombre
            FROM lecciones l
            JOIN modulos m ON m.id = l.modulo_id
            JOIN materias ma ON ma.id = m.materia_id
            WHERE l.id = %s
            """,
            (leccion_id,),
        ),
        "Lección no encontrada.",
    )
    require_inscrito(conn, lesson["materia_id"], usuario_id)

    attempts = conn.execute(
        """
        SELECT i.*, e.enunciado, e.explicacion_pedagogica, e.tipo_ejercicio
        FROM intentos_ejercicio i
        JOIN ejercicios e ON e.id = i.ejercicio_id
        WHERE i.sesion_id = %s::uuid AND i.usuario_id = %s
        ORDER BY i.id
        """,
        (sesion_id, usuario_id),
    ).fetchall()
    if not attempts:
        raise HTTPException(status_code=404, detail="La sesión no tiene intentos.")

    completion = fetch_one(
        conn,
        """
        SELECT
            COUNT(*) AS total,
            COUNT(*) FILTER (WHERE EXISTS (
                SELECT 1 FROM intentos_ejercicio i2
                WHERE i2.usuario_id = %s
                  AND i2.ejercicio_id = e.id
                  AND i2.es_correcto = TRUE
            )) AS correctos
        FROM ejercicios e
        WHERE e.leccion_id = %s AND e.activo = TRUE
        """,
        (usuario_id, leccion_id),
    )
    total_exercises = int(completion["total"] or 0)
    correct_exercises = int(completion["correctos"] or 0)
    completed = total_exercises > 0 and correct_exercises >= total_exercises

    xp_session = sum(int(attempt["xp_ganado"]) for attempt in attempts)
    xp_bonus = 0
    new_badges: list[dict] = []

    if completed:
        reward = fetch_one(
            conn,
            """
            INSERT INTO recompensas_leccion (usuario_id, leccion_id, xp_bonus)
            VALUES (%s, %s, %s)
            ON CONFLICT (usuario_id, leccion_id) DO NOTHING
            RETURNING xp_bonus
            """,
            (usuario_id, leccion_id, lesson["xp_recompensa"]),
        )
        if reward is not None:
            xp_bonus = int(reward["xp_bonus"])
            fetch_one(
                conn,
                """
                UPDATE gamificacion_usuario
                SET xp_total = xp_total + %s,
                    nivel_actual = 1 + ((xp_total + %s) / 100)
                WHERE usuario_id = %s
                RETURNING usuario_id
                """,
                (xp_bonus, xp_bonus, usuario_id),
            )

        total_rewards = fetch_one(
            conn,
            "SELECT COUNT(*) AS total FROM recompensas_leccion WHERE usuario_id = %s",
            (usuario_id,),
        )
        if int(total_rewards["total"]) == 1:
            badge = otorgar_insignia(conn, usuario_id, "PRIMER_PASO")
            if badge:
                new_badges.append(badge)

        module_completion = fetch_one(
            conn,
            """
            SELECT
                COUNT(*) AS total,
                COUNT(*) FILTER (WHERE EXISTS (
                    SELECT 1 FROM recompensas_leccion r
                    WHERE r.usuario_id = %s AND r.leccion_id = l.id
                )) AS hechas
            FROM lecciones l
            WHERE l.modulo_id = %s AND l.activo = TRUE
            """,
            (usuario_id, lesson["modulo_id"]),
        )
        if (
            int(module_completion["total"] or 0) > 0
            and int(module_completion["hechas"] or 0)
            >= int(module_completion["total"])
        ):
            badge = otorgar_insignia(conn, usuario_id, "EXPLORADOR_BD")
            if badge:
                new_badges.append(badge)
            if lesson["modulo_titulo"].startswith("SQL"):
                badge = otorgar_insignia(conn, usuario_id, "MAESTRO_SQL")
                if badge:
                    new_badges.append(badge)

    progress = get_progreso(conn, usuario_id, lesson["modulo_id"])
    gamification = get_gamificacion(conn, usuario_id)

    attempts_json = []
    for attempt in attempts:
        exercise = fetch_one(
            conn, "SELECT * FROM ejercicios WHERE id = %s", (attempt["ejercicio_id"],)
        )
        attempts_json.append(
            {
                "ejercicio_id": attempt["ejercicio_id"],
                "enunciado": attempt["enunciado"],
                "es_correcto": attempt["es_correcto"],
                "tiempo_respuesta_ms": attempt["tiempo_respuesta_ms"],
                "dificultad_al_momento": attempt["dificultad_al_momento"],
                "explicacion": attempt["explicacion_pedagogica"],
                "respuesta_correcta": respuesta_correcta(conn, exercise),
            }
        )

    return {
        "sesion_id": sesion_id,
        "usuario_id": usuario_id,
        "leccion": {
            "id": lesson["id"],
            "modulo_id": lesson["modulo_id"],
            "titulo": lesson["titulo"],
            "xp_recompensa": lesson["xp_recompensa"],
        },
        "materia": {
            "id": lesson["materia_id"],
            "nombre": lesson["materia_nombre"],
        },
        "leccion_completada": completed,
        "xp_sesion": xp_session,
        "xp_bonus": xp_bonus,
        "xp_total": xp_session + xp_bonus,
        "respuestas_totales": len(attempts),
        "respuestas_correctas": sum(
            1 for attempt in attempts if attempt["es_correcto"]
        ),
        "dominio_antes": num(attempts[0]["dominio_antes"]),
        "dominio_despues": num(attempts[-1]["dominio_despues"]),
        "dificultad_antes": attempts[0]["dificultad_al_momento"],
        "dificultad_despues": progress["dificultad_actual"],
        "vidas_restantes": vidas_restantes,
        "intentos": attempts_json,
        "nuevas_insignias": new_badges,
        "gamificacion": gamificacion_json(gamification),
    }


def aplicar_finalizacion_repaso(
    conn,
    *,
    sesion_id: str,
    usuario_id: int,
    vidas_restantes: int,
) -> dict:
    attempts = conn.execute(
        """
        SELECT i.*, e.enunciado, e.explicacion_pedagogica
        FROM intentos_ejercicio i
        JOIN ejercicios e ON e.id = i.ejercicio_id
        WHERE i.sesion_id = %s::uuid AND i.usuario_id = %s
        ORDER BY i.id
        """,
        (sesion_id, usuario_id),
    ).fetchall()
    if not attempts:
        raise HTTPException(status_code=404, detail="La sesión no tiene intentos.")

    first_exercise = fetch_one(
        conn,
        """
        SELECT e.id, l.modulo_id, m.materia_id, ma.nombre AS materia_nombre
        FROM ejercicios e
        JOIN lecciones l ON l.id = e.leccion_id
        JOIN modulos m ON m.id = l.modulo_id
        JOIN materias ma ON ma.id = m.materia_id
        WHERE e.id = %s
        """,
        (attempts[0]["ejercicio_id"],),
    )
    progress = get_progreso(conn, usuario_id, first_exercise["modulo_id"])
    gamification = get_gamificacion(conn, usuario_id)
    xp_session = sum(int(attempt["xp_ganado"]) for attempt in attempts)

    attempts_json = []
    for attempt in attempts:
        exercise = fetch_one(
            conn, "SELECT * FROM ejercicios WHERE id = %s", (attempt["ejercicio_id"],)
        )
        attempts_json.append(
            {
                "ejercicio_id": attempt["ejercicio_id"],
                "enunciado": attempt["enunciado"],
                "es_correcto": attempt["es_correcto"],
                "tiempo_respuesta_ms": attempt["tiempo_respuesta_ms"],
                "dificultad_al_momento": attempt["dificultad_al_momento"],
                "explicacion": attempt["explicacion_pedagogica"],
                "respuesta_correcta": respuesta_correcta(conn, exercise),
            }
        )

    return {
        "sesion_id": sesion_id,
        "usuario_id": usuario_id,
        "leccion": None,
        "materia": {
            "id": first_exercise["materia_id"],
            "nombre": first_exercise["materia_nombre"],
        },
        "leccion_completada": False,
        "xp_sesion": xp_session,
        "xp_bonus": 0,
        "xp_total": xp_session,
        "respuestas_totales": len(attempts),
        "respuestas_correctas": sum(
            1 for attempt in attempts if attempt["es_correcto"]
        ),
        "dominio_antes": num(attempts[0]["dominio_antes"]),
        "dominio_despues": num(attempts[-1]["dominio_despues"]),
        "dificultad_antes": attempts[0]["dificultad_al_momento"],
        "dificultad_despues": progress["dificultad_actual"],
        "vidas_restantes": vidas_restantes,
        "intentos": attempts_json,
        "nuevas_insignias": [],
        "gamificacion": gamificacion_json(gamification),
    }
