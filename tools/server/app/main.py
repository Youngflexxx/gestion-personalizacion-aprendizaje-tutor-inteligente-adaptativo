"""API local de Solzen.

La app Android consume esta API; PostgreSQL queda detrás del servidor.
"""

from __future__ import annotations

import random
import uuid
from datetime import date, datetime
from decimal import Decimal
from pathlib import Path
import os
from typing import Any

import psycopg
from fastapi import Depends, FastAPI, HTTPException, Query
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import FileResponse, JSONResponse

from .db import get_db
from .schemas import (
    EjercicioCreate,
    FinalizarRepasoRequest,
    FinalizarRequest,
    IntentoCreate,
    LeccionCreate,
    LeccionUpdate,
    MateriaCreate,
    MateriaUpdate,
    ModuloCreate,
    ModuloUpdate,
    PerfilCreate,
    UnirseRequest,
)

APP_VERSION = "0.4.0-delta"

app = FastAPI(
    title="Solzen API",
    version=APP_VERSION,
    description="Servidor local del tutor adaptativo Solzen.",
)
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)


# ---------------------------------------------------------------------------
# Utilidades
# ---------------------------------------------------------------------------
def num(value: Any) -> float | None:
    if value is None:
        return None
    if isinstance(value, Decimal):
        return float(value)
    return value


def jsonable(value: Any) -> Any:
    if isinstance(value, (datetime, date)):
        return value.isoformat()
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
        "creado_en": jsonable(row["creado_en"]),
        "estudiantes_inscritos": int(row.get("estudiantes_inscritos") or 0),
        "dominio_promedio": num(row.get("dominio_promedio")) or 0,
        "estudiantes_activos_hoy": int(row.get("estudiantes_activos_hoy") or 0),
        "total_intentos": int(row.get("total_intentos") or 0),
        "porcentaje_acierto": num(row.get("porcentaje_acierto")) or 0,
    }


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
            status_code=403, detail="El estudiante no está inscrito en la materia."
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


def student_exercise_json(conn, exercise: dict, rng: random.Random) -> dict:
    options = conn.execute(
        """
        SELECT id, texto_opcion
        FROM opciones_ejercicio
        WHERE ejercicio_id = %s
        ORDER BY id
        """,
        (exercise["id"],),
    ).fetchall()
    if exercise["tipo_ejercicio"] == "TRUE_FALSE":
        # Verdadero siempre a la izquierda, Falso a la derecha.
        options.sort(
            key=lambda option: 0
            if "verdader" in option["texto_opcion"].lower()
            else 1
        )
    else:
        rng.shuffle(options)
    return {
        "id": exercise["id"],
        "leccion_id": exercise["leccion_id"],
        "tipo_ejercicio": exercise["tipo_ejercicio"],
        "nivel_dificultad": exercise["nivel_dificultad"],
        "enunciado": exercise["enunciado"],
        "fragmento_codigo": exercise["fragmento_codigo"],
        "tiempo_estimado_seg": exercise["tiempo_estimado_seg"],
        "opciones": [
            {"id": option["id"], "texto_opcion": option["texto_opcion"]}
            for option in options
        ],
    }


def teacher_exercise_json(conn, exercise: dict) -> dict:
    options = conn.execute(
        """
        SELECT id, texto_opcion, es_correcta, orden_correcto
        FROM opciones_ejercicio
        WHERE ejercicio_id = %s
        ORDER BY id
        """,
        (exercise["id"],),
    ).fetchall()
    return {
        "id": exercise["id"],
        "leccion_id": exercise["leccion_id"],
        "tipo_ejercicio": exercise["tipo_ejercicio"],
        "nivel_dificultad": exercise["nivel_dificultad"],
        "enunciado": exercise["enunciado"],
        "fragmento_codigo": exercise["fragmento_codigo"],
        "tiempo_estimado_seg": exercise["tiempo_estimado_seg"],
        "explicacion_pedagogica": exercise["explicacion_pedagogica"],
        "activo": exercise["activo"],
        "opciones": options,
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
    insignia = fetch_one(
        conn,
        "SELECT id, codigo, nombre, descripcion, icono FROM insignias WHERE id = %s",
        (row["insignia_id"],),
    )
    return insignia


# ---------------------------------------------------------------------------
# Health
# ---------------------------------------------------------------------------
@app.get("/api/health")
def health(conn=Depends(get_db)):
    version = fetch_one(conn, "SELECT version() AS version")
    tables = fetch_one(
        conn,
        """
        SELECT COUNT(*) AS total FROM information_schema.tables
        WHERE table_schema = 'public' AND table_type = 'BASE TABLE'
        """,
    )
    return {
        "status": "ok",
        "db": "ok",
        "app_version": APP_VERSION,
        "postgres": version["version"].split(",")[0] if version else None,
        "tablas": int(tables["total"]) if tables else 0,
    }


# ---------------------------------------------------------------------------
# Perfiles
# ---------------------------------------------------------------------------
@app.get("/api/perfiles")
def listar_perfiles(
    rol: str | None = Query(default=None),
    conn=Depends(get_db),
):
    rows = conn.execute(
        """
        SELECT u.*, r.nombre AS rol
        FROM usuarios u JOIN roles r ON r.id = u.rol_id
        WHERE u.activo = TRUE
          AND (%s::text IS NULL OR r.nombre = %s::text)
        ORDER BY u.id
        """,
        (rol, rol),
    ).fetchall()
    return [perfil_json(row) for row in rows]


@app.post("/api/perfiles", status_code=201)
def crear_perfil(payload: PerfilCreate, conn=Depends(get_db)):
    rol_id = 1 if payload.rol == "ESTUDIANTE" else 2
    correo = f"perfil-{uuid.uuid4().hex[:12]}@solzen.local"
    row = fetch_one(
        conn,
        """
        INSERT INTO usuarios (rol_id, nombre_completo, correo, password_hash)
        VALUES (%s, %s, %s, NULL)
        RETURNING id
        """,
        (rol_id, payload.nombre_completo.strip(), correo),
    )
    conn.commit()
    return perfil_json(get_perfil(conn, row["id"]))


@app.get("/api/perfiles/{usuario_id}")
def obtener_perfil(usuario_id: int, conn=Depends(get_db)):
    return perfil_json(get_perfil(conn, usuario_id))


@app.get("/api/estudiantes/{estudiante_id}/gamificacion")
def gamificacion_estudiante(estudiante_id: int, conn=Depends(get_db)):
    return gamificacion_json(get_gamificacion(conn, estudiante_id))


# ---------------------------------------------------------------------------
# Materias
# ---------------------------------------------------------------------------
@app.get("/api/materias")
def listar_materias(
    docente_id: int | None = Query(default=None),
    estudiante_id: int | None = Query(default=None),
    conn=Depends(get_db),
):
    if docente_id is not None:
        rows = conn.execute(
            MATERIA_SELECT + " WHERE ma.docente_id = %s AND ma.activa ORDER BY ma.id",
            (docente_id,),
        ).fetchall()
    elif estudiante_id is not None:
        rows = conn.execute(
            MATERIA_SELECT
            + """
            JOIN materia_estudiantes me ON me.materia_id = ma.id
            WHERE me.estudiante_id = %s AND ma.activa
            ORDER BY ma.id
            """,
            (estudiante_id,),
        ).fetchall()
        for row in rows:
            row["dominio_promedio"] = dominio_estudiante_materia(
                conn, row["id"], estudiante_id
            )
    else:
        rows = conn.execute(
            MATERIA_SELECT + " WHERE ma.activa ORDER BY ma.id"
        ).fetchall()
    return [materia_json(row) for row in rows]


@app.post("/api/materias", status_code=201)
def crear_materia(payload: MateriaCreate, conn=Depends(get_db)):
    docente = get_perfil(conn, payload.docente_id)
    if docente["rol"] not in ("DOCENTE", "ADMIN"):
        raise HTTPException(status_code=403, detail="El perfil no es docente.")
    code = payload.codigo_acceso.strip().upper()
    row = fetch_one(
        conn,
        """
        INSERT INTO materias (
            docente_id, nombre, descripcion, codigo_acceso,
            periodo_academico, icono, color
        )
        VALUES (%s, %s, %s, %s, %s, %s, %s)
        RETURNING id
        """,
        (
            payload.docente_id,
            payload.nombre.strip(),
            payload.descripcion,
            code,
            payload.periodo_academico,
            payload.icono,
            payload.color,
        ),
    )
    return materia_json(get_materia(conn, row["id"]))


@app.get("/api/materias/{materia_id}")
def obtener_materia(materia_id: int, conn=Depends(get_db)):
    return materia_json(get_materia(conn, materia_id))


@app.put("/api/materias/{materia_id}")
def actualizar_materia(
    materia_id: int,
    payload: MateriaUpdate,
    docente_id: int = Query(...),
    conn=Depends(get_db),
):
    require_docente_dueno(conn, materia_id, docente_id)
    conn.execute(
        """
        UPDATE materias SET
            nombre = COALESCE(%s, nombre),
            descripcion = COALESCE(%s, descripcion),
            periodo_academico = COALESCE(%s, periodo_academico),
            icono = COALESCE(%s, icono),
            color = COALESCE(%s, color),
            activa = COALESCE(%s, activa)
        WHERE id = %s
        """,
        (
            payload.nombre,
            payload.descripcion,
            payload.periodo_academico,
            payload.icono,
            payload.color,
            payload.activa,
            materia_id,
        ),
    )
    return materia_json(get_materia(conn, materia_id))


@app.delete("/api/materias/{materia_id}", status_code=204)
def desactivar_materia(
    materia_id: int,
    docente_id: int = Query(...),
    conn=Depends(get_db),
):
    require_docente_dueno(conn, materia_id, docente_id)
    conn.execute("UPDATE materias SET activa = FALSE WHERE id = %s", (materia_id,))
    return None


@app.post("/api/materias/unirse")
def unirse_materia(payload: UnirseRequest, conn=Depends(get_db)):
    code = payload.codigo_acceso.strip().upper()
    materia = require_one(
        fetch_one(
            conn,
            MATERIA_SELECT + " WHERE ma.codigo_acceso = %s AND ma.activa",
            (code,),
        ),
        "No existe una materia activa con ese código.",
    )
    estudiante = get_perfil(conn, payload.estudiante_id)
    if estudiante["rol"] != "ESTUDIANTE":
        raise HTTPException(status_code=403, detail="El perfil no es estudiante.")
    conn.execute(
        """
        INSERT INTO materia_estudiantes (materia_id, estudiante_id)
        VALUES (%s, %s)
        ON CONFLICT (materia_id, estudiante_id) DO NOTHING
        """,
        (materia["id"], payload.estudiante_id),
    )
    conn.commit()
    return materia_json(get_materia(conn, materia["id"]))


@app.get("/api/materias/{materia_id}/alumnos")
def alumnos_materia(
    materia_id: int,
    docente_id: int = Query(...),
    conn=Depends(get_db),
):
    require_docente_dueno(conn, materia_id, docente_id)
    rows = conn.execute(
        """
        SELECT * FROM vw_semaforo_estudiantes
        WHERE materia_id = %s
        ORDER BY dominio_promedio ASC, nombre_completo
        """,
        (materia_id,),
    ).fetchall()
    return [jsonable(row) for row in rows]


# ---------------------------------------------------------------------------
# Contenido (estudiante y docente)
# ---------------------------------------------------------------------------
@app.get("/api/materias/{materia_id}/contenido")
def contenido_materia(
    materia_id: int,
    usuario_id: int = Query(default=0),
    conn=Depends(get_db),
):
    materia = get_materia(conn, materia_id)
    if usuario_id > 0:
        materia["dominio_promedio"] = dominio_estudiante_materia(
            conn, materia_id, usuario_id
        )
    modules = conn.execute(
        """
        SELECT
            m.*,
            COALESCE(p.nivel_dominio, 20) AS nivel_dominio,
            COALESCE(p.dificultad_actual, 1) AS dificultad_actual,
            COALESCE(p.estado, 'EN_PROGRESO') AS estado
        FROM modulos m
        LEFT JOIN progreso_modulo_usuario p
          ON p.modulo_id = m.id AND p.usuario_id = %s
        WHERE m.materia_id = %s AND m.activo = TRUE
        ORDER BY m.orden
        """,
        (usuario_id, materia_id),
    ).fetchall()

    result = []
    for module in modules:
        lessons = conn.execute(
            """
            SELECT
                l.id, l.modulo_id, l.titulo, l.resumen_teorico, l.orden,
                l.xp_recompensa, l.activo,
                COUNT(e.id) AS total_ejercicios,
                COUNT(e.id) FILTER (WHERE EXISTS (
                    SELECT 1 FROM intentos_ejercicio i
                    WHERE i.usuario_id = %s
                      AND i.ejercicio_id = e.id
                      AND i.es_correcto = TRUE
                )) AS correctos
            FROM lecciones l
            LEFT JOIN ejercicios e ON e.leccion_id = l.id AND e.activo = TRUE
            WHERE l.modulo_id = %s AND l.activo = TRUE
            GROUP BY l.id
            ORDER BY l.orden
            """,
            (usuario_id, module["id"]),
        ).fetchall()

        lessons_json = []
        previous_completed = True
        for lesson in lessons:
            item = leccion_json(lesson, bloqueada=not previous_completed)
            lessons_json.append(item)
            previous_completed = item["completada"]

        result.append(
            {
                **modulo_json(module),
                "lecciones": lessons_json,
            }
        )

    return {
        "materia": materia_json(materia),
        "modulos": result,
    }


@app.get("/api/lecciones/{leccion_id}/sesion")
def sesion_leccion(
    leccion_id: int,
    usuario_id: int = Query(...),
    conn=Depends(get_db),
):
    lesson = require_one(
        fetch_one(
            conn,
            """
            SELECT l.*, m.id AS modulo_id, m.materia_id,
                   ma.nombre AS materia_nombre
            FROM lecciones l
            JOIN modulos m ON m.id = l.modulo_id
            JOIN materias ma ON ma.id = m.materia_id
            WHERE l.id = %s AND l.activo = TRUE
            """,
            (leccion_id,),
        ),
        "Lección no encontrada.",
    )
    require_inscrito(conn, lesson["materia_id"], usuario_id)
    progress = get_progreso(conn, usuario_id, lesson["modulo_id"])
    exercises = conn.execute(
        """
        SELECT * FROM ejercicios
        WHERE leccion_id = %s AND activo = TRUE
        ORDER BY ABS(nivel_dificultad - %s), nivel_dificultad, id
        """,
        (leccion_id, progress["dificultad_actual"]),
    ).fetchall()

    rng = random.Random()
    return {
        "leccion": {
            "id": lesson["id"],
            "modulo_id": lesson["modulo_id"],
            "titulo": lesson["titulo"],
            "resumen_teorico": lesson["resumen_teorico"],
            "orden": lesson["orden"],
            "xp_recompensa": lesson["xp_recompensa"],
        },
        "materia_id": lesson["materia_id"],
        "materia_nombre": lesson["materia_nombre"],
        "modulo_id": lesson["modulo_id"],
        "dominio_actual": num(progress["nivel_dominio"]),
        "dificultad_objetivo": progress["dificultad_actual"],
        "refuerzo": progress["racha_errores_consecutivos"] >= 2,
        "ejercicios": [
            student_exercise_json(conn, exercise, rng) for exercise in exercises
        ],
    }


@app.get("/api/lecciones/{leccion_id}/ejercicios")
def ejercicios_leccion(
    leccion_id: int,
    docente_id: int = Query(...),
    conn=Depends(get_db),
):
    lesson = require_one(
        fetch_one(
            conn,
            """
            SELECT l.*, m.materia_id
            FROM lecciones l JOIN modulos m ON m.id = l.modulo_id
            WHERE l.id = %s
            """,
            (leccion_id,),
        ),
        "Lección no encontrada.",
    )
    require_docente_dueno(conn, lesson["materia_id"], docente_id)
    exercises = conn.execute(
        """
        SELECT * FROM ejercicios
        WHERE leccion_id = %s
        ORDER BY id
        """,
        (leccion_id,),
    ).fetchall()
    return [teacher_exercise_json(conn, exercise) for exercise in exercises]


# ---------------------------------------------------------------------------
# CRUD de módulos, lecciones y ejercicios
# ---------------------------------------------------------------------------
@app.post("/api/materias/{materia_id}/modulos", status_code=201)
def crear_modulo(
    materia_id: int,
    payload: ModuloCreate,
    docente_id: int = Query(...),
    conn=Depends(get_db),
):
    require_docente_dueno(conn, materia_id, docente_id)
    order = payload.orden
    if order is None:
        row = fetch_one(
            conn,
            "SELECT COALESCE(MAX(orden), 0) + 1 AS next FROM modulos WHERE materia_id = %s",
            (materia_id,),
        )
        order = row["next"]
    module = fetch_one(
        conn,
        """
        INSERT INTO modulos (materia_id, titulo, descripcion, orden, icono)
        VALUES (%s, %s, %s, %s, %s)
        RETURNING *
        """,
        (
            materia_id,
            payload.titulo.strip(),
            payload.descripcion,
            order,
            payload.icono,
        ),
    )
    return modulo_json(module)


@app.put("/api/modulos/{modulo_id}")
def actualizar_modulo(
    modulo_id: int,
    payload: ModuloUpdate,
    docente_id: int = Query(...),
    conn=Depends(get_db),
):
    module = require_one(
        fetch_one(conn, "SELECT * FROM modulos WHERE id = %s", (modulo_id,)),
        "Módulo no encontrado.",
    )
    require_docente_dueno(conn, module["materia_id"], docente_id)
    updated = fetch_one(
        conn,
        """
        UPDATE modulos SET
            titulo = COALESCE(%s, titulo),
            descripcion = COALESCE(%s, descripcion),
            orden = COALESCE(%s, orden),
            icono = COALESCE(%s, icono),
            activo = COALESCE(%s, activo)
        WHERE id = %s
        RETURNING *
        """,
        (
            payload.titulo,
            payload.descripcion,
            payload.orden,
            payload.icono,
            payload.activo,
            modulo_id,
        ),
    )
    return modulo_json(updated)


@app.delete("/api/modulos/{modulo_id}", status_code=204)
def desactivar_modulo(
    modulo_id: int,
    docente_id: int = Query(...),
    conn=Depends(get_db),
):
    module = require_one(
        fetch_one(conn, "SELECT * FROM modulos WHERE id = %s", (modulo_id,)),
        "Módulo no encontrado.",
    )
    require_docente_dueno(conn, module["materia_id"], docente_id)
    conn.execute("UPDATE modulos SET activo = FALSE WHERE id = %s", (modulo_id,))
    return None


@app.post("/api/modulos/{modulo_id}/lecciones", status_code=201)
def crear_leccion(
    modulo_id: int,
    payload: LeccionCreate,
    docente_id: int = Query(...),
    conn=Depends(get_db),
):
    module = require_one(
        fetch_one(conn, "SELECT * FROM modulos WHERE id = %s", (modulo_id,)),
        "Módulo no encontrado.",
    )
    require_docente_dueno(conn, module["materia_id"], docente_id)
    order = payload.orden
    if order is None:
        row = fetch_one(
            conn,
            "SELECT COALESCE(MAX(orden), 0) + 1 AS next FROM lecciones WHERE modulo_id = %s",
            (modulo_id,),
        )
        order = row["next"]
    lesson = fetch_one(
        conn,
        """
        INSERT INTO lecciones
            (modulo_id, titulo, resumen_teorico, orden, xp_recompensa)
        VALUES (%s, %s, %s, %s, %s)
        RETURNING *
        """,
        (
            modulo_id,
            payload.titulo.strip(),
            payload.resumen_teorico,
            order,
            payload.xp_recompensa,
        ),
    )
    return {
        "id": lesson["id"],
        "modulo_id": lesson["modulo_id"],
        "titulo": lesson["titulo"],
        "resumen_teorico": lesson["resumen_teorico"],
        "orden": lesson["orden"],
        "xp_recompensa": lesson["xp_recompensa"],
        "activo": lesson["activo"],
        "total_ejercicios": 0,
        "correctos": 0,
        "completada": False,
        "bloqueada": False,
    }


@app.put("/api/lecciones/{leccion_id}")
def actualizar_leccion(
    leccion_id: int,
    payload: LeccionUpdate,
    docente_id: int = Query(...),
    conn=Depends(get_db),
):
    lesson = require_one(
        fetch_one(
            conn,
            """
            SELECT l.*, m.materia_id
            FROM lecciones l JOIN modulos m ON m.id = l.modulo_id
            WHERE l.id = %s
            """,
            (leccion_id,),
        ),
        "Lección no encontrada.",
    )
    require_docente_dueno(conn, lesson["materia_id"], docente_id)
    updated = fetch_one(
        conn,
        """
        UPDATE lecciones SET
            titulo = COALESCE(%s, titulo),
            resumen_teorico = COALESCE(%s, resumen_teorico),
            orden = COALESCE(%s, orden),
            xp_recompensa = COALESCE(%s, xp_recompensa),
            activo = COALESCE(%s, activo)
        WHERE id = %s
        RETURNING *
        """,
        (
            payload.titulo,
            payload.resumen_teorico,
            payload.orden,
            payload.xp_recompensa,
            payload.activo,
            leccion_id,
        ),
    )
    return updated


@app.delete("/api/lecciones/{leccion_id}", status_code=204)
def desactivar_leccion(
    leccion_id: int,
    docente_id: int = Query(...),
    conn=Depends(get_db),
):
    lesson = require_one(
        fetch_one(
            conn,
            """
            SELECT l.*, m.materia_id
            FROM lecciones l JOIN modulos m ON m.id = l.modulo_id
            WHERE l.id = %s
            """,
            (leccion_id,),
        ),
        "Lección no encontrada.",
    )
    require_docente_dueno(conn, lesson["materia_id"], docente_id)
    conn.execute("UPDATE lecciones SET activo = FALSE WHERE id = %s", (leccion_id,))
    return None


@app.post("/api/lecciones/{leccion_id}/ejercicios", status_code=201)
def crear_ejercicio(
    leccion_id: int,
    payload: EjercicioCreate,
    docente_id: int = Query(...),
    conn=Depends(get_db),
):
    lesson = require_one(
        fetch_one(
            conn,
            """
            SELECT l.*, m.materia_id
            FROM lecciones l JOIN modulos m ON m.id = l.modulo_id
            WHERE l.id = %s
            """,
            (leccion_id,),
        ),
        "Lección no encontrada.",
    )
    require_docente_dueno(conn, lesson["materia_id"], docente_id)
    exercise = fetch_one(
        conn,
        """
        INSERT INTO ejercicios (
            leccion_id, tipo_ejercicio, nivel_dificultad, enunciado,
            fragmento_codigo, tiempo_estimado_seg, explicacion_pedagogica
        )
        VALUES (%s, %s, %s, %s, %s, %s, %s)
        RETURNING *
        """,
        (
            leccion_id,
            payload.tipo_ejercicio,
            payload.nivel_dificultad,
            payload.enunciado,
            payload.fragmento_codigo,
            payload.tiempo_estimado_seg,
            payload.explicacion_pedagogica,
        ),
    )
    with conn.cursor() as cur:
        cur.executemany(
            """
            INSERT INTO opciones_ejercicio
                (ejercicio_id, texto_opcion, es_correcta, orden_correcto)
            VALUES (%s, %s, %s, %s)
            """,
            [
                (
                    exercise["id"],
                    option.texto_opcion,
                    option.es_correcta,
                    option.orden_correcto,
                )
                for option in payload.opciones
            ],
        )
    conn.execute(
        "SELECT fn_validar_opciones_de_ejercicio(%s)", (exercise["id"],)
    )
    return teacher_exercise_json(conn, exercise)


@app.put("/api/ejercicios/{ejercicio_id}")
def actualizar_ejercicio(
    ejercicio_id: int,
    payload: EjercicioCreate,
    docente_id: int = Query(...),
    conn=Depends(get_db),
):
    exercise = require_one(
        fetch_one(
            conn,
            """
            SELECT e.*, m.materia_id
            FROM ejercicios e
            JOIN lecciones l ON l.id = e.leccion_id
            JOIN modulos m ON m.id = l.modulo_id
            WHERE e.id = %s
            """,
            (ejercicio_id,),
        ),
        "Ejercicio no encontrado.",
    )
    require_docente_dueno(conn, exercise["materia_id"], docente_id)
    fetch_one(
        conn,
        """
        UPDATE ejercicios SET
            tipo_ejercicio = %s,
            nivel_dificultad = %s,
            enunciado = %s,
            fragmento_codigo = %s,
            tiempo_estimado_seg = %s,
            explicacion_pedagogica = %s,
            activo = TRUE
        WHERE id = %s
        RETURNING id
        """,
        (
            payload.tipo_ejercicio,
            payload.nivel_dificultad,
            payload.enunciado,
            payload.fragmento_codigo,
            payload.tiempo_estimado_seg,
            payload.explicacion_pedagogica,
            ejercicio_id,
        ),
    )
    conn.execute(
        "DELETE FROM opciones_ejercicio WHERE ejercicio_id = %s", (ejercicio_id,)
    )
    with conn.cursor() as cur:
        cur.executemany(
            """
            INSERT INTO opciones_ejercicio
                (ejercicio_id, texto_opcion, es_correcta, orden_correcto)
            VALUES (%s, %s, %s, %s)
            """,
            [
                (
                    ejercicio_id,
                    option.texto_opcion,
                    option.es_correcta,
                    option.orden_correcto,
                )
                for option in payload.opciones
            ],
        )
    conn.execute("SELECT fn_validar_opciones_de_ejercicio(%s)", (ejercicio_id,))
    updated = fetch_one(conn, "SELECT * FROM ejercicios WHERE id = %s", (ejercicio_id,))
    return teacher_exercise_json(conn, updated)


@app.delete("/api/ejercicios/{ejercicio_id}", status_code=204)
def desactivar_ejercicio(
    ejercicio_id: int,
    docente_id: int = Query(...),
    conn=Depends(get_db),
):
    exercise = require_one(
        fetch_one(
            conn,
            """
            SELECT e.*, m.materia_id
            FROM ejercicios e
            JOIN lecciones l ON l.id = e.leccion_id
            JOIN modulos m ON m.id = l.modulo_id
            WHERE e.id = %s
            """,
            (ejercicio_id,),
        ),
        "Ejercicio no encontrado.",
    )
    require_docente_dueno(conn, exercise["materia_id"], docente_id)
    conn.execute("UPDATE ejercicios SET activo = FALSE WHERE id = %s", (ejercicio_id,))
    return None


# ---------------------------------------------------------------------------
# Aprendizaje: intentos y cierre de sesión
# ---------------------------------------------------------------------------
@app.post("/api/intentos")
def registrar_intento(payload: IntentoCreate, conn=Depends(get_db)):
    exercise = require_one(
        fetch_one(
            conn,
            """
            SELECT e.*, l.modulo_id, m.materia_id
            FROM ejercicios e
            JOIN lecciones l ON l.id = e.leccion_id
            JOIN modulos m ON m.id = l.modulo_id
            WHERE e.id = %s AND e.activo = TRUE
            """,
            (payload.ejercicio_id,),
        ),
        "Ejercicio no encontrado.",
    )
    require_inscrito(conn, exercise["materia_id"], payload.usuario_id)

    if exercise["tipo_ejercicio"] == "ORDER_QUERY":
        rows = conn.execute(
            """
            SELECT id FROM opciones_ejercicio
            WHERE ejercicio_id = %s
            ORDER BY orden_correcto
            """,
            (payload.ejercicio_id,),
        ).fetchall()
        correct_order = [row["id"] for row in rows]
        if payload.orden_opciones is None:
            raise HTTPException(status_code=400, detail="Falta el orden elegido.")
        is_correct = payload.orden_opciones == correct_order
    else:
        if payload.opcion_id is None:
            raise HTTPException(status_code=400, detail="Falta la opción elegida.")
        option = fetch_one(
            conn,
            """
            SELECT es_correcta FROM opciones_ejercicio
            WHERE id = %s AND ejercicio_id = %s
            """,
            (payload.opcion_id, payload.ejercicio_id),
        )
        if option is None:
            raise HTTPException(status_code=400, detail="Opción inválida.")
        is_correct = bool(option["es_correcta"])

    attempt = fetch_one(
        conn,
        """
        INSERT INTO intentos_ejercicio (
            usuario_id, ejercicio_id, sesion_id, contexto, es_correcto,
            tiempo_respuesta_ms, dificultad_al_momento
        )
        VALUES (%s, %s, %s::uuid, %s, %s, %s, %s)
        RETURNING id
        """,
        (
            payload.usuario_id,
            payload.ejercicio_id,
            payload.sesion_id,
            payload.contexto,
            is_correct,
            payload.tiempo_respuesta_ms,
            exercise["nivel_dificultad"],
        ),
    )
    attempt = fetch_one(
        conn, "SELECT * FROM intentos_ejercicio WHERE id = %s", (attempt["id"],)
    )
    progress = get_progreso(conn, payload.usuario_id, exercise["modulo_id"])
    gamification = get_gamificacion(conn, payload.usuario_id)
    explanation = exercise["explicacion_pedagogica"]
    correct_answer = respuesta_correcta(conn, exercise)
    conn.commit()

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
        "es_correcto": is_correct,
        "explicacion": explanation,
        "respuesta_correcta": correct_answer,
        "progreso": progreso_json(progress),
        "gamificacion": gamificacion_json(gamification),
    }


@app.post("/api/sesiones/{sesion_id}/finalizar")
def finalizar_sesion(
    sesion_id: str,
    payload: FinalizarRequest,
    conn=Depends(get_db),
):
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
            (payload.leccion_id,),
        ),
        "Lección no encontrada.",
    )
    require_inscrito(conn, lesson["materia_id"], payload.usuario_id)

    attempts = conn.execute(
        """
        SELECT i.*, e.enunciado, e.explicacion_pedagogica, e.tipo_ejercicio
        FROM intentos_ejercicio i
        JOIN ejercicios e ON e.id = i.ejercicio_id
        WHERE i.sesion_id = %s::uuid AND i.usuario_id = %s
        ORDER BY i.id
        """,
        (sesion_id, payload.usuario_id),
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
        (payload.usuario_id, payload.leccion_id),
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
            (payload.usuario_id, payload.leccion_id, lesson["xp_recompensa"]),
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
                (xp_bonus, xp_bonus, payload.usuario_id),
            )

        total_rewards = fetch_one(
            conn,
            "SELECT COUNT(*) AS total FROM recompensas_leccion WHERE usuario_id = %s",
            (payload.usuario_id,),
        )
        if int(total_rewards["total"]) == 1:
            badge = otorgar_insignia(conn, payload.usuario_id, "PRIMER_PASO")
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
            (payload.usuario_id, lesson["modulo_id"]),
        )
        if (
            int(module_completion["total"] or 0) > 0
            and int(module_completion["hechas"] or 0)
            >= int(module_completion["total"])
        ):
            badge = otorgar_insignia(conn, payload.usuario_id, "EXPLORADOR_BD")
            if badge:
                new_badges.append(badge)
            if lesson["modulo_titulo"].startswith("SQL"):
                badge = otorgar_insignia(conn, payload.usuario_id, "MAESTRO_SQL")
                if badge:
                    new_badges.append(badge)

    progress = get_progreso(conn, payload.usuario_id, lesson["modulo_id"])
    gamification = get_gamificacion(conn, payload.usuario_id)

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

    conn.commit()
    return {
        "sesion_id": sesion_id,
        "usuario_id": payload.usuario_id,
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
        "vidas_restantes": payload.vidas_restantes,
        "intentos": attempts_json,
        "nuevas_insignias": new_badges,
        "gamificacion": gamificacion_json(gamification),
    }


@app.post("/api/sesiones/{sesion_id}/finalizar-repaso")
def finalizar_repaso(
    sesion_id: str,
    payload: FinalizarRepasoRequest,
    conn=Depends(get_db),
):
    attempts = conn.execute(
        """
        SELECT i.*, e.enunciado, e.explicacion_pedagogica
        FROM intentos_ejercicio i
        JOIN ejercicios e ON e.id = i.ejercicio_id
        WHERE i.sesion_id = %s::uuid AND i.usuario_id = %s
        ORDER BY i.id
        """,
        (sesion_id, payload.usuario_id),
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
    progress = get_progreso(conn, payload.usuario_id, first_exercise["modulo_id"])
    gamification = get_gamificacion(conn, payload.usuario_id)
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
        "usuario_id": payload.usuario_id,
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
        "vidas_restantes": payload.vidas_restantes,
        "intentos": attempts_json,
        "nuevas_insignias": [],
        "gamificacion": gamificacion_json(gamification),
    }


# ---------------------------------------------------------------------------
# Progreso del estudiante y repaso
# ---------------------------------------------------------------------------
def review_stats_query() -> str:
    return """
        WITH stats AS (
            SELECT
                i.ejercicio_id,
                COUNT(*) AS total_intentos,
                COUNT(*) FILTER (WHERE i.es_correcto = FALSE) AS errores,
                COUNT(*) FILTER (WHERE i.es_correcto = TRUE) AS aciertos,
                (ARRAY_AGG(i.es_correcto ORDER BY i.fecha_intento DESC))[1]
                    AS ultimo_correcto
            FROM intentos_ejercicio i
            JOIN ejercicios e ON e.id = i.ejercicio_id
            JOIN lecciones l ON l.id = e.leccion_id
            JOIN modulos m ON m.id = l.modulo_id
            WHERE i.usuario_id = %s AND m.materia_id = %s
            GROUP BY i.ejercicio_id
        )
    """


@app.get("/api/estudiantes/{estudiante_id}/analisis")
def analisis_estudiante(
    estudiante_id: int,
    materia_id: int = Query(...),
    conn=Depends(get_db),
):
    require_inscrito(conn, materia_id, estudiante_id)
    rows = conn.execute(
        """
        SELECT * FROM vw_progreso_leccion_usuario
        WHERE usuario_id = %s AND materia_id = %s
        ORDER BY porcentaje_acierto DESC
        """,
        (estudiante_id, materia_id),
    ).fetchall()

    fortalezas = [
        jsonable(row)
        for row in rows
        if int(row["total_intentos"]) >= 3
        and float(num(row["porcentaje_acierto"]) or 0) >= 80
    ][:5]
    debilidades = [
        jsonable(row)
        for row in rows
        if int(row["total_intentos"]) >= 1
        and (
            float(num(row["porcentaje_acierto"]) or 0) < 60
            or int(row["errores"]) >= 1
            or row["ultimo_es_correcto"] is False
        )
    ][:5]

    review_count = fetch_one(
        conn,
        review_stats_query()
        + """
        SELECT COUNT(*) AS total
        FROM stats s
        WHERE s.ultimo_correcto = FALSE
          AND s.errores >= 1
        """,
        (estudiante_id, materia_id),
    )
    promedio = fetch_one(
        conn,
        """
        SELECT AVG(p.nivel_dominio) AS promedio
        FROM modulos m
        JOIN progreso_modulo_usuario p ON p.modulo_id = m.id
        WHERE m.materia_id = %s AND p.usuario_id = %s
        """,
        (materia_id, estudiante_id),
    )
    return {
        "estudiante_id": estudiante_id,
        "materia_id": materia_id,
        "dominio_promedio": num(promedio["promedio"] if promedio else None) or 0,
        "fortalezas": fortalezas,
        "debilidades": debilidades,
        "repaso_pendiente": int(review_count["total"]) if review_count else 0,
    }


@app.get("/api/estudiantes/{estudiante_id}/repaso")
def repaso_estudiante(
    estudiante_id: int,
    materia_id: int = Query(...),
    limit: int = Query(default=7, ge=1, le=20),
    conn=Depends(get_db),
):
    require_inscrito(conn, materia_id, estudiante_id)
    rows = conn.execute(
        review_stats_query()
        + """
        SELECT
            e.id, e.leccion_id, e.tipo_ejercicio, e.nivel_dificultad,
            e.enunciado, e.fragmento_codigo, e.tiempo_estimado_seg,
            s.total_intentos, s.errores
        FROM stats s
        JOIN ejercicios e ON e.id = s.ejercicio_id
        WHERE e.activo = TRUE
          AND s.ultimo_correcto = FALSE
          AND s.errores >= 1
        ORDER BY s.errores DESC, s.total_intentos DESC, e.id
        LIMIT %s
        """,
        (estudiante_id, materia_id, limit),
    ).fetchall()

    rng = random.Random()
    exercises = []
    for row in rows:
        item = student_exercise_json(conn, row, rng)
        item["errores"] = row["errores"]
        item["total_intentos"] = row["total_intentos"]
        exercises.append(item)

    return {
        "estudiante_id": estudiante_id,
        "materia_id": materia_id,
        "materia_nombre": (
            fetch_one(
                conn,
                "SELECT nombre FROM materias WHERE id = %s",
                (materia_id,),
            )
            or {}
        ).get("nombre", ""),
        "titulo": "Repaso personalizado",
        "ejercicios": exercises,
    }


# ---------------------------------------------------------------------------
# Analítica docente
# ---------------------------------------------------------------------------
@app.get("/api/materias/{materia_id}/analitica")
def analitica_materia(
    materia_id: int,
    docente_id: int = Query(...),
    conn=Depends(get_db),
):
    require_docente_dueno(conn, materia_id, docente_id)
    kpi = fetch_one(
        conn,
        "SELECT * FROM vw_kpi_materia WHERE materia_id = %s",
        (materia_id,),
    )
    deficiencias = conn.execute(
        """
        SELECT * FROM vw_deficiencias_por_materia
        WHERE materia_id = %s
          AND total_intentos > 0
          AND total_errores > 0
        ORDER BY porcentaje_error DESC, total_errores DESC
        LIMIT 12
        """,
        (materia_id,),
    ).fetchall()
    semaforo = conn.execute(
        """
        SELECT * FROM vw_semaforo_estudiantes
        WHERE materia_id = %s
        ORDER BY dominio_promedio ASC, nombre_completo
        """,
        (materia_id,),
    ).fetchall()
    return {
        "materia_id": materia_id,
        "kpis": jsonable(kpi) if kpi else None,
        "deficiencias": [jsonable(row) for row in deficiencias],
        "semaforo": [jsonable(row) for row in semaforo],
    }


# ---------------------------------------------------------------------------
# Manejo de errores de base de datos
# ---------------------------------------------------------------------------
@app.exception_handler(psycopg.Error)
async def database_error_handler(request, exc: psycopg.Error):
    return JSONResponse(status_code=400, content={"detail": str(exc)})


# ---------------------------------------------------------------------------
# App web para PC (misma API, misma base)
# ---------------------------------------------------------------------------
WEB_DIR = Path(
    os.environ.get(
        "SOLZEN_WEB_DIR",
        Path(__file__).resolve().parent.parent / "web",
    )
)

if WEB_DIR.is_dir():

    @app.get("/{full_path:path}", include_in_schema=False)
    def servir_web(full_path: str):
        if full_path.startswith("api/"):
            raise HTTPException(status_code=404, detail="Ruta no encontrada.")
        candidate = (WEB_DIR / full_path).resolve()
        try:
            candidate.relative_to(WEB_DIR.resolve())
        except ValueError:
            raise HTTPException(status_code=404, detail="Ruta no encontrada.")
        if candidate.is_file():
            return FileResponse(candidate)
        index = WEB_DIR / "index.html"
        if index.is_file():
            return FileResponse(index)
        raise HTTPException(status_code=404, detail="App web no encontrada.")
