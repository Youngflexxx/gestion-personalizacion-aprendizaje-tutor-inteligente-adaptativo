"""API local de Solzen.

La app Android consume esta API; PostgreSQL queda detrás del servidor.
"""

from __future__ import annotations

import random
import uuid
from datetime import date, datetime, timezone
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
from .services import (
    MATERIA_SELECT,
    SYNC_PROTOCOL_VERSION,
    aplicar_finalizacion_repaso,
    aplicar_finalizacion_sesion,
    aplicar_intento,
    dominio_estudiante_materia,
    fetch_one,
    gamificacion_json,
    get_gamificacion,
    get_instancia_id,
    get_materia,
    get_perfil,
    get_progreso,
    jsonable,
    leccion_json,
    materia_json,
    modulo_json,
    num,
    otorgar_insignia,
    perfil_json,
    progreso_json,
    require_docente_dueno,
    require_inscrito,
    require_one,
    respuesta_correcta,
    upsert_opciones_ejercicio,
)

from .sync import router as sync_router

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
app.include_router(sync_router)


# ---------------------------------------------------------------------------
# Utilidades de formato para ejercicios
# ---------------------------------------------------------------------------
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
        "instancia_id": get_instancia_id(conn),
        "protocolo_sync": SYNC_PROTOCOL_VERSION,
        "hora_servidor": datetime.now(timezone.utc).isoformat(),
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
    upsert_opciones_ejercicio(conn, ejercicio_id, payload.opciones)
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
    result, _ = aplicar_intento(
        conn,
        usuario_id=payload.usuario_id,
        ejercicio_id=payload.ejercicio_id,
        sesion_id=payload.sesion_id,
        contexto=payload.contexto,
        tiempo_respuesta_ms=payload.tiempo_respuesta_ms,
        opcion_id=payload.opcion_id,
        orden_opciones=payload.orden_opciones,
        attempt_uuid=payload.uuid,
        origen="ONLINE",
    )
    conn.commit()
    return result


@app.post("/api/sesiones/{sesion_id}/finalizar")
def finalizar_sesion(
    sesion_id: str,
    payload: FinalizarRequest,
    conn=Depends(get_db),
):
    result = aplicar_finalizacion_sesion(
        conn,
        sesion_id=sesion_id,
        usuario_id=payload.usuario_id,
        leccion_id=payload.leccion_id,
        vidas_restantes=payload.vidas_restantes,
    )
    conn.commit()
    return result


@app.post("/api/sesiones/{sesion_id}/finalizar-repaso")
def finalizar_repaso(
    sesion_id: str,
    payload: FinalizarRepasoRequest,
    conn=Depends(get_db),
):
    return aplicar_finalizacion_repaso(
        conn,
        sesion_id=sesion_id,
        usuario_id=payload.usuario_id,
        vidas_restantes=payload.vidas_restantes,
    )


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
