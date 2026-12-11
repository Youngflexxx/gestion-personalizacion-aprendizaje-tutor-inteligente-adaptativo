"""Endpoints de sincronización Offline-First (Pull / Push)."""

from __future__ import annotations

from datetime import datetime, timedelta, timezone
from typing import Any, Literal

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field

from .db import get_db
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
    get_perfil,
    jsonable,
    materia_json,
    perfil_json,
    progreso_json,
)

router = APIRouter(prefix="/api/sync", tags=["sync"])

MAX_ATTEMPTS_PER_PULL = 2000
MAX_OPS_PER_PUSH = 100
MAX_FUTURE_DRIFT = timedelta(minutes=5)


class SyncPullRequest(BaseModel):
    usuario_id: int
    versiones: dict[int, int] = Field(default_factory=dict)
    cursor_intentos: int = Field(default=0, ge=0)


class SyncOp(BaseModel):
    op_id: str
    tipo: Literal["INTENTO", "FINALIZAR_SESION", "FINALIZAR_REPASO"]
    payload: dict[str, Any]


class SyncPushRequest(BaseModel):
    usuario_id: int
    instancia_id: str
    ops: list[SyncOp] = Field(default_factory=list, max_length=MAX_OPS_PER_PUSH)


@router.post("/pull")
def sync_pull(payload: SyncPullRequest, conn=Depends(get_db)):
    """Descarga consistente (REPEATABLE READ) de contenido versionado y delta de intentos."""
    conn.execute("SET TRANSACTION ISOLATION LEVEL REPEATABLE READ")

    perfil = get_perfil(conn, payload.usuario_id)

    if perfil["rol"] in ("DOCENTE", "ADMIN"):
        materias_rows = conn.execute(
            MATERIA_SELECT
            + " WHERE ma.docente_id = %s AND ma.activa = TRUE ORDER BY ma.id",
            (payload.usuario_id,),
        ).fetchall()
    else:
        materias_rows = conn.execute(
            MATERIA_SELECT
            + """
            JOIN materia_estudiantes me ON me.materia_id = ma.id
            WHERE me.estudiante_id = %s AND ma.activa = TRUE
            ORDER BY ma.id
            """,
            (payload.usuario_id,),
        ).fetchall()
        for row in materias_rows:
            row["dominio_promedio"] = dominio_estudiante_materia(
                conn, row["id"], payload.usuario_id
            )

    active_ids = {int(row["id"]) for row in materias_rows}
    materias_removidas = sorted(
        int(mid) for mid in payload.versiones.keys() if int(mid) not in active_ids
    )

    contenido: dict[str, dict] = {}
    for row in materias_rows:
        materia_id = int(row["id"])
        server_version = int(row["version_contenido"])
        client_version = payload.versiones.get(materia_id)
        if client_version == server_version:
            continue

        modulos = conn.execute(
            """
            SELECT id, materia_id, titulo, descripcion, orden, icono, activo
            FROM modulos
            WHERE materia_id = %s AND activo = TRUE
            ORDER BY orden, id
            """,
            (materia_id,),
        ).fetchall()

        lecciones = conn.execute(
            """
            SELECT l.id, l.modulo_id, l.titulo, l.resumen_teorico,
                   l.orden, l.xp_recompensa, l.activo
            FROM lecciones l
            JOIN modulos m ON m.id = l.modulo_id
            WHERE m.materia_id = %s AND m.activo = TRUE AND l.activo = TRUE
            ORDER BY l.modulo_id, l.orden, l.id
            """,
            (materia_id,),
        ).fetchall()

        ejercicios = conn.execute(
            """
            SELECT e.id, e.leccion_id, e.tipo_ejercicio, e.nivel_dificultad,
                   e.enunciado, e.fragmento_codigo, e.tiempo_estimado_seg,
                   e.explicacion_pedagogica, e.activo
            FROM ejercicios e
            JOIN lecciones l ON l.id = e.leccion_id
            JOIN modulos m ON m.id = l.modulo_id
            WHERE m.materia_id = %s
              AND m.activo = TRUE
              AND l.activo = TRUE
              AND e.activo = TRUE
            ORDER BY e.leccion_id, e.id
            """,
            (materia_id,),
        ).fetchall()

        opciones = conn.execute(
            """
            SELECT o.id, o.ejercicio_id, o.texto_opcion,
                   o.es_correcta, o.orden_correcto
            FROM opciones_ejercicio o
            JOIN ejercicios e ON e.id = o.ejercicio_id
            JOIN lecciones l ON l.id = e.leccion_id
            JOIN modulos m ON m.id = l.modulo_id
            WHERE m.materia_id = %s
              AND m.activo = TRUE
              AND l.activo = TRUE
              AND e.activo = TRUE
            ORDER BY o.ejercicio_id, o.id
            """,
            (materia_id,),
        ).fetchall()

        contenido[str(materia_id)] = {
            "version_contenido": server_version,
            "modulos": [jsonable(item) for item in modulos],
            "lecciones": [jsonable(item) for item in lecciones],
            "ejercicios": [jsonable(item) for item in ejercicios],
            "opciones": [jsonable(item) for item in opciones],
        }

    catalogo_insignias = conn.execute(
        "SELECT id, codigo, nombre, descripcion, icono FROM insignias ORDER BY id"
    ).fetchall()

    if active_ids:
        progreso_rows = conn.execute(
            """
            SELECT p.*
            FROM progreso_modulo_usuario p
            JOIN modulos m ON m.id = p.modulo_id
            WHERE p.usuario_id = %s
              AND m.materia_id = ANY(%s)
              AND m.activo = TRUE
            ORDER BY p.modulo_id
            """,
            (payload.usuario_id, sorted(active_ids)),
        ).fetchall()
    else:
        progreso_rows = []

    gamificacion = get_gamificacion(conn, payload.usuario_id)
    usuario_insignias = conn.execute(
        """
        SELECT insignia_id, fecha_obtencion
        FROM usuario_insignias
        WHERE usuario_id = %s
        ORDER BY insignia_id
        """,
        (payload.usuario_id,),
    ).fetchall()
    recompensas = conn.execute(
        """
        SELECT leccion_id, xp_bonus, otorgado_en
        FROM recompensas_leccion
        WHERE usuario_id = %s
        ORDER BY leccion_id
        """,
        (payload.usuario_id,),
    ).fetchall()

    intentos_rows = conn.execute(
        """
        SELECT
            id, uuid, usuario_id, ejercicio_id, sesion_id, contexto,
            es_correcto, tiempo_respuesta_ms, dificultad_al_momento,
            dominio_antes, dominio_despues, xp_ganado, origen, fecha_intento
        FROM intentos_ejercicio
        WHERE usuario_id = %s AND id > %s
        ORDER BY id ASC
        LIMIT %s
        """,
        (payload.usuario_id, payload.cursor_intentos, MAX_ATTEMPTS_PER_PULL + 1),
    ).fetchall()

    hay_mas_intentos = len(intentos_rows) > MAX_ATTEMPTS_PER_PULL
    if hay_mas_intentos:
        intentos_rows = intentos_rows[:MAX_ATTEMPTS_PER_PULL]

    nuevo_cursor = (
        int(intentos_rows[-1]["id"])
        if intentos_rows
        else payload.cursor_intentos
    )

    return {
        "instancia_id": get_instancia_id(conn),
        "protocolo_sync": SYNC_PROTOCOL_VERSION,
        "hora_servidor": datetime.now(timezone.utc).isoformat(),
        "perfil": perfil_json(perfil),
        "materias": [materia_json(row) for row in materias_rows],
        "materias_removidas": materias_removidas,
        "contenido": contenido,
        "catalogo_insignias": [jsonable(row) for row in catalogo_insignias],
        "estado": {
            "progreso": [progreso_json(row) for row in progreso_rows],
            "gamificacion": gamificacion_json(gamificacion),
            "insignias": [jsonable(row) for row in usuario_insignias],
            "recompensas": [jsonable(row) for row in recompensas],
        },
        "intentos": [jsonable(row) for row in intentos_rows],
        "nuevo_cursor": nuevo_cursor,
        "hay_mas_intentos": hay_mas_intentos,
    }


def _parse_utc(raw: str | None) -> datetime | None:
    if not raw:
        return None
    normalized = raw.replace("Z", "+00:00")
    dt = datetime.fromisoformat(normalized)
    if dt.tzinfo is None:
        dt = dt.replace(tzinfo=timezone.utc)
    return dt.astimezone(timezone.utc)


def _clamp_attempt_timestamp(
    conn, usuario_id: int, ejercicio_id: int, raw_ts: str | None
) -> datetime:
    now = datetime.now(timezone.utc)
    dt = _parse_utc(raw_ts) or now
    if dt > now + MAX_FUTURE_DRIFT:
        dt = now

    enrollment = fetch_one(
        conn,
        """
        SELECT me.fecha_inscripcion
        FROM ejercicios e
        JOIN lecciones l ON l.id = e.leccion_id
        JOIN modulos m ON m.id = l.modulo_id
        JOIN materia_estudiantes me
          ON me.materia_id = m.materia_id
         AND me.estudiante_id = %s
        WHERE e.id = %s
        """,
        (usuario_id, ejercicio_id),
    )
    if enrollment is not None and enrollment["fecha_inscripcion"] is not None:
        enrolled_at = enrollment["fecha_inscripcion"].astimezone(timezone.utc)
        if dt < enrolled_at:
            dt = enrolled_at
    return dt


def _op_sort_key(indexed_op: tuple[int, SyncOp]) -> tuple[int, datetime, int]:
    idx, op = indexed_op
    priority = 0 if op.tipo == "INTENTO" else 1
    ts = (
        _parse_utc(op.payload.get("fecha_intento_utc"))
        or datetime.min.replace(tzinfo=timezone.utc)
    )
    return (priority, ts, idx)


@router.post("/push")
def sync_push(payload: SyncPushRequest, conn=Depends(get_db)):
    """Procesa un lote de operaciones offline en orden con SAVEPOINT por operación."""
    server_instance = get_instancia_id(conn)
    if server_instance is None or payload.instancia_id != server_instance:
        raise HTTPException(
            status_code=409,
            detail="INSTANCIA_CAMBIADA",
        )

    get_perfil(conn, payload.usuario_id)

    ordered = sorted(enumerate(payload.ops), key=_op_sort_key)
    results_by_id: dict[str, dict] = {}

    for _, op in ordered:
        existing_op = fetch_one(
            conn,
            "SELECT estado, motivo FROM sync_operaciones WHERE op_id = %s::uuid",
            (op.op_id,),
        )
        if existing_op is not None:
            results_by_id[op.op_id] = {
                "op_id": op.op_id,
                "estado": (
                    "DUPLICADA"
                    if existing_op["estado"] == "APLICADA"
                    else "RECHAZADA"
                ),
                "motivo": existing_op["motivo"],
            }
            continue

        try:
            with conn.transaction():
                body = op.payload
                if op.tipo == "INTENTO":
                    ejercicio_id = int(body["ejercicio_id"])
                    clamped_ts = _clamp_attempt_timestamp(
                        conn,
                        payload.usuario_id,
                        ejercicio_id,
                        body.get("fecha_intento_utc"),
                    )
                    res, status = aplicar_intento(
                        conn,
                        usuario_id=payload.usuario_id,
                        ejercicio_id=ejercicio_id,
                        sesion_id=str(body["sesion_id"]),
                        contexto=str(body.get("contexto", "LECCION")),
                        tiempo_respuesta_ms=int(body["tiempo_respuesta_ms"]),
                        opcion_id=(
                            int(body["opcion_id"])
                            if body.get("opcion_id") is not None
                            else None
                        ),
                        orden_opciones=(
                            [int(x) for x in body["orden_opciones"]]
                            if body.get("orden_opciones") is not None
                            else None
                        ),
                        attempt_uuid=str(body.get("uuid") or op.op_id),
                        origen="OFFLINE",
                        fecha_intento=clamped_ts,
                        allow_inactive_exercise=True,
                    )
                    conn.execute(
                        """
                        INSERT INTO sync_operaciones (op_id, usuario_id, tipo, estado)
                        VALUES (%s::uuid, %s, %s, 'APLICADA')
                        ON CONFLICT (op_id) DO NOTHING
                        """,
                        (op.op_id, payload.usuario_id, op.tipo),
                    )
                    results_by_id[op.op_id] = {
                        "op_id": op.op_id,
                        "estado": status,
                        "servidor_id": res["intento"]["id"],
                    }

                elif op.tipo == "FINALIZAR_SESION":
                    aplicar_finalizacion_sesion(
                        conn,
                        sesion_id=str(body["sesion_id"]),
                        usuario_id=payload.usuario_id,
                        leccion_id=int(body["leccion_id"]),
                        vidas_restantes=int(body.get("vidas_restantes", 0)),
                    )
                    conn.execute(
                        """
                        INSERT INTO sync_operaciones (op_id, usuario_id, tipo, estado)
                        VALUES (%s::uuid, %s, %s, 'APLICADA')
                        ON CONFLICT (op_id) DO NOTHING
                        """,
                        (op.op_id, payload.usuario_id, op.tipo),
                    )
                    results_by_id[op.op_id] = {
                        "op_id": op.op_id,
                        "estado": "APLICADA",
                    }

                elif op.tipo == "FINALIZAR_REPASO":
                    aplicar_finalizacion_repaso(
                        conn,
                        sesion_id=str(body["sesion_id"]),
                        usuario_id=payload.usuario_id,
                        vidas_restantes=int(body.get("vidas_restantes", 0)),
                    )
                    conn.execute(
                        """
                        INSERT INTO sync_operaciones (op_id, usuario_id, tipo, estado)
                        VALUES (%s::uuid, %s, %s, 'APLICADA')
                        ON CONFLICT (op_id) DO NOTHING
                        """,
                        (op.op_id, payload.usuario_id, op.tipo),
                    )
                    results_by_id[op.op_id] = {
                        "op_id": op.op_id,
                        "estado": "APLICADA",
                    }
        except (HTTPException, KeyError, ValueError) as exc:
            motivo = (
                exc.detail
                if isinstance(exc, HTTPException)
                else f"Payload inválido: {exc}"
            )
            conn.execute(
                """
                INSERT INTO sync_operaciones (op_id, usuario_id, tipo, estado, motivo)
                VALUES (%s::uuid, %s, %s, 'RECHAZADA', %s)
                ON CONFLICT (op_id) DO NOTHING
                """,
                (op.op_id, payload.usuario_id, op.tipo, str(motivo)),
            )
            results_by_id[op.op_id] = {
                "op_id": op.op_id,
                "estado": "RECHAZADA",
                "motivo": str(motivo),
            }

    return {
        "instancia_id": server_instance,
        "hora_servidor": datetime.now(timezone.utc).isoformat(),
        "resultados": [results_by_id[op.op_id] for op in payload.ops],
    }
