"""Pruebas de integración de la Fase 2 y casos borde de POST /api/sync/push."""

from __future__ import annotations

import uuid
from datetime import datetime, timedelta, timezone

DEMO_CODE = "SABD-2026-D2"


def _create_profile(client, rol: str, prefix: str) -> dict:
    resp = client.post(
        "/api/perfiles",
        json={"nombre_completo": f"{prefix} {uuid.uuid4().hex[:8]}", "rol": rol},
    )
    assert resp.status_code == 201, resp.text
    return resp.json()


def _instancia_id(client) -> str:
    return client.get("/api/health").json()["instancia_id"]


def test_sync_push_leccion_completa_e_idempotencia(client, db):
    student = _create_profile(client, "ESTUDIANTE", "Alumno Push")
    client.post(
        "/api/materias/unirse",
        json={"estudiante_id": student["id"], "codigo_acceso": DEMO_CODE},
    )
    inst_id = _instancia_id(client)

    # Tomar todos los ejercicios activos de la lección 1 y sus respuestas correctas
    exercises = db.execute(
        """
        SELECT id, tipo_ejercicio
        FROM ejercicios
        WHERE leccion_id = 1 AND activo = TRUE
        ORDER BY id
        """
    ).fetchall()
    assert len(exercises) > 0

    sesion_id = str(uuid.uuid4())
    ops = []
    base_time = datetime.now(timezone.utc) - timedelta(minutes=10)
    for idx, ej in enumerate(exercises):
        op_id = str(uuid.uuid4())
        payload: dict = {
            "uuid": op_id,
            "ejercicio_id": ej["id"],
            "sesion_id": sesion_id,
            "contexto": "LECCION",
            "tiempo_respuesta_ms": 5000,
            "fecha_intento_utc": (base_time + timedelta(seconds=idx * 10)).isoformat(),
        }
        if ej["tipo_ejercicio"] == "ORDER_QUERY":
            rows = db.execute(
                "SELECT id FROM opciones_ejercicio WHERE ejercicio_id = %s ORDER BY orden_correcto",
                (ej["id"],),
            ).fetchall()
            payload["orden_opciones"] = [r["id"] for r in rows]
        else:
            row = db.execute(
                "SELECT id FROM opciones_ejercicio WHERE ejercicio_id = %s AND es_correcta = TRUE LIMIT 1",
                (ej["id"],),
            ).fetchone()
            payload["opcion_id"] = row["id"]
        ops.append({"op_id": op_id, "tipo": "INTENTO", "payload": payload})

    fin_op_id = str(uuid.uuid4())
    ops.append(
        {
            "op_id": fin_op_id,
            "tipo": "FINALIZAR_SESION",
            "payload": {
                "sesion_id": sesion_id,
                "leccion_id": 1,
                "vidas_restantes": 3,
            },
        }
    )

    r1 = client.post(
        "/api/sync/push",
        json={
            "usuario_id": student["id"],
            "instancia_id": inst_id,
            "ops": ops,
        },
    )
    assert r1.status_code == 200, r1.text
    res1 = r1.json()["resultados"]
    assert all(item["estado"] == "APLICADA" for item in res1)

    # Verificar origen = OFFLINE, bonus pagado y XP acumulado
    offline_count = db.execute(
        "SELECT COUNT(*) AS total FROM intentos_ejercicio WHERE usuario_id = %s AND origen = 'OFFLINE'",
        (student["id"],),
    ).fetchone()["total"]
    assert offline_count == len(exercises)

    reward = db.execute(
        "SELECT xp_bonus FROM recompensas_leccion WHERE usuario_id = %s AND leccion_id = 1",
        (student["id"],),
    ).fetchone()
    assert reward is not None and reward["xp_bonus"] > 0

    gam1 = client.get(f"/api/estudiantes/{student['id']}/gamificacion").json()
    assert gam1["xp_total"] > reward["xp_bonus"]

    # Reenviar el mismo lote -> todas DUPLICADA y XP intacto
    r2 = client.post(
        "/api/sync/push",
        json={
            "usuario_id": student["id"],
            "instancia_id": inst_id,
            "ops": ops,
        },
    )
    assert r2.status_code == 200, r2.text
    assert all(item["estado"] == "DUPLICADA" for item in r2.json()["resultados"])

    gam2 = client.get(f"/api/estudiantes/{student['id']}/gamificacion").json()
    assert gam2["xp_total"] == gam1["xp_total"]


def test_sync_push_instancia_invalida_devuelve_409(client):
    student = _create_profile(client, "ESTUDIANTE", "Alumno 409")
    resp = client.post(
        "/api/sync/push",
        json={
            "usuario_id": student["id"],
            "instancia_id": str(uuid.uuid4()),
            "ops": [],
        },
    )
    assert resp.status_code == 409
    assert resp.json()["detail"] == "INSTANCIA_CAMBIADA"


def test_sync_push_acepta_ejercicio_desactivado_y_no_bloquea_con_rechazada(client, db):
    teacher = _create_profile(client, "DOCENTE", "Docente Edge")
    student = _create_profile(client, "ESTUDIANTE", "Alumno Edge")
    code = f"EDG-{uuid.uuid4().hex[:6].upper()}"
    inst_id = _instancia_id(client)

    materia_id = client.post(
        "/api/materias",
        json={
            "docente_id": teacher["id"],
            "nombre": "Materia Edge",
            "codigo_acceso": code,
        },
    ).json()["id"]
    modulo_id = client.post(
        f"/api/materias/{materia_id}/modulos",
        params={"docente_id": teacher["id"]},
        json={"titulo": "Mod Edge"},
    ).json()["id"]
    leccion_id = client.post(
        f"/api/modulos/{modulo_id}/lecciones",
        params={"docente_id": teacher["id"]},
        json={"titulo": "Lec Edge"},
    ).json()["id"]
    ej = client.post(
        f"/api/lecciones/{leccion_id}/ejercicios",
        params={"docente_id": teacher["id"]},
        json={
            "tipo_ejercicio": "TRUE_FALSE",
            "nivel_dificultad": 1,
            "enunciado": "ACID garantiza atomicidad.",
            "explicacion_pedagogica": "La A de ACID es atomicidad.",
            "opciones": [
                {"texto_opcion": "Verdadero", "es_correcta": True},
                {"texto_opcion": "Falso", "es_correcta": False},
            ],
        },
    ).json()
    correct_opt_id = next(o["id"] for o in ej["opciones"] if o["es_correcta"])

    client.post(
        "/api/materias/unirse",
        json={"estudiante_id": student["id"], "codigo_acceso": code},
    )

    # El docente desactiva el ejercicio después de que el alumno lo descargó
    client.delete(
        f"/api/ejercicios/{ej['id']}",
        params={"docente_id": teacher["id"]},
    )

    sesion_id = str(uuid.uuid4())
    bad_op = str(uuid.uuid4())
    good_op = str(uuid.uuid4())
    future_ts = (datetime.now(timezone.utc) + timedelta(hours=3)).isoformat()

    resp = client.post(
        "/api/sync/push",
        json={
            "usuario_id": student["id"],
            "instancia_id": inst_id,
            "ops": [
                {
                    "op_id": bad_op,
                    "tipo": "INTENTO",
                    "payload": {
                        "uuid": bad_op,
                        "ejercicio_id": ej["id"],
                        "sesion_id": sesion_id,
                        "contexto": "LECCION",
                        "tiempo_respuesta_ms": 3000,
                        "opcion_id": 99999999,  # opción inexistente -> RECHAZADA
                    },
                },
                {
                    "op_id": good_op,
                    "tipo": "INTENTO",
                    "payload": {
                        "uuid": good_op,
                        "ejercicio_id": ej["id"],
                        "sesion_id": sesion_id,
                        "contexto": "LECCION",
                        "tiempo_respuesta_ms": 3000,
                        "opcion_id": correct_opt_id,
                        "fecha_intento_utc": future_ts,  # reloj adelantado -> se acota a now()
                    },
                },
            ],
        },
    )
    assert resp.status_code == 200, resp.text
    by_id = {r["op_id"]: r for r in resp.json()["resultados"]}
    assert by_id[bad_op]["estado"] == "RECHAZADA"
    assert by_id[good_op]["estado"] == "APLICADA"

    # Verificar que la fecha adelantada +3h fue acotada a <= now() + 1 min
    row = db.execute(
        "SELECT fecha_intento FROM intentos_ejercicio WHERE uuid = %s::uuid",
        (good_op,),
    ).fetchone()
    assert row["fecha_intento"] <= datetime.now(timezone.utc) + timedelta(minutes=1)
