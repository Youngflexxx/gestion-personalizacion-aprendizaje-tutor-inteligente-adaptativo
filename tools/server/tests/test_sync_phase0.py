"""Pruebas de integración de la Fase 0 (cimientos backend para Offline-First)."""

from __future__ import annotations

import uuid
from datetime import date, datetime, timezone
from pathlib import Path

from app.services import aplicar_intento

REPO_DIR = Path(__file__).resolve().parents[3]
SYNC_SQL_PATH = REPO_DIR / "database" / "05_sync.sql"
DEMO_CODE = "SABD-2026-D2"


def _create_profile(client, rol: str, prefix: str) -> dict:
    resp = client.post(
        "/api/perfiles",
        json={"nombre_completo": f"{prefix} {uuid.uuid4().hex[:8]}", "rol": rol},
    )
    assert resp.status_code == 201, resp.text
    return resp.json()


def test_health_incluye_metadatos_sync(client):
    resp = client.get("/api/health")
    assert resp.status_code == 200, resp.text
    data = resp.json()

    assert data["status"] == "ok"
    assert data["db"] == "ok"
    assert data["protocolo_sync"] == 1
    assert data["tablas"] >= 15

    # instancia_id debe ser un UUID válido y persistente entre peticiones
    instancia_1 = uuid.UUID(data["instancia_id"])
    resp2 = client.get("/api/health")
    assert uuid.UUID(resp2.json()["instancia_id"]) == instancia_1

    # hora_servidor debe ser un timestamp ISO-8601 UTC válido
    hora = datetime.fromisoformat(data["hora_servidor"])
    assert hora.tzinfo is not None
    assert abs((datetime.now(timezone.utc) - hora).total_seconds()) < 30


def test_05_sync_es_idempotente(db):
    before_meta = db.execute(
        "SELECT valor FROM servidor_meta WHERE clave = 'instancia_id'"
    ).fetchone()
    before_uuids = db.execute(
        "SELECT id, uuid FROM intentos_ejercicio ORDER BY id LIMIT 10"
    ).fetchall()

    # Ejecutar 05_sync.sql una segunda vez sobre la BD ya migrada
    sql = SYNC_SQL_PATH.read_text(encoding="utf-8")
    db.execute(sql)
    db.commit()

    after_meta = db.execute(
        "SELECT valor FROM servidor_meta WHERE clave = 'instancia_id'"
    ).fetchone()
    after_uuids = db.execute(
        "SELECT id, uuid FROM intentos_ejercicio ORDER BY id LIMIT 10"
    ).fetchall()

    assert after_meta["valor"] == before_meta["valor"]
    assert after_uuids == before_uuids


def test_version_contenido_sube_al_editar(client, db):
    teacher = _create_profile(client, "DOCENTE", "Docente Version")
    code = f"VER-{uuid.uuid4().hex[:6].upper()}"
    mat_resp = client.post(
        "/api/materias",
        json={
            "docente_id": teacher["id"],
            "nombre": "Materia Versionada",
            "codigo_acceso": code,
        },
    )
    assert mat_resp.status_code == 201, mat_resp.text
    materia_id = mat_resp.json()["id"]

    def current_version() -> int:
        row = db.execute(
            "SELECT version_contenido FROM materias WHERE id = %s",
            (materia_id,),
        ).fetchone()
        return int(row["version_contenido"])

    v0 = current_version()

    # 1. Editar metadatos de la materia
    r = client.put(
        f"/api/materias/{materia_id}",
        params={"docente_id": teacher["id"]},
        json={"descripcion": "Descripción actualizada"},
    )
    assert r.status_code == 200, r.text
    v1 = current_version()
    assert v1 > v0

    # 2. Crear módulo
    mod_resp = client.post(
        f"/api/materias/{materia_id}/modulos",
        params={"docente_id": teacher["id"]},
        json={"titulo": "Módulo 1"},
    )
    assert mod_resp.status_code == 201, mod_resp.text
    modulo_id = mod_resp.json()["id"]
    v2 = current_version()
    assert v2 > v1

    # 3. Crear lección
    lec_resp = client.post(
        f"/api/modulos/{modulo_id}/lecciones",
        params={"docente_id": teacher["id"]},
        json={"titulo": "Lección 1"},
    )
    assert lec_resp.status_code == 201, lec_resp.text
    leccion_id = lec_resp.json()["id"]
    v3 = current_version()
    assert v3 > v2

    # 4. Crear ejercicio (con opciones)
    ej_resp = client.post(
        f"/api/lecciones/{leccion_id}/ejercicios",
        params={"docente_id": teacher["id"]},
        json={
            "tipo_ejercicio": "MULTIPLE_CHOICE",
            "nivel_dificultad": 1,
            "enunciado": "¿Qué es una clave primaria?",
            "explicacion_pedagogica": "Identifica de forma única cada fila.",
            "opciones": [
                {"texto_opcion": "Identificador único", "es_correcta": True},
                {"texto_opcion": "Un índice opcional", "es_correcta": False},
            ],
        },
    )
    assert ej_resp.status_code == 201, ej_resp.text
    ejercicio_id = ej_resp.json()["id"]
    v4 = current_version()
    assert v4 > v3

    # 5. Desactivar ejercicio
    del_resp = client.delete(
        f"/api/ejercicios/{ejercicio_id}",
        params={"docente_id": teacher["id"]},
    )
    assert del_resp.status_code == 204, del_resp.text
    v5 = current_version()
    assert v5 > v4


def test_put_ejercicio_conserva_opcion_ids(client):
    teacher = _create_profile(client, "DOCENTE", "Docente Opciones")
    code = f"OPT-{uuid.uuid4().hex[:6].upper()}"
    materia_id = client.post(
        "/api/materias",
        json={
            "docente_id": teacher["id"],
            "nombre": "Materia Opciones",
            "codigo_acceso": code,
        },
    ).json()["id"]
    modulo_id = client.post(
        f"/api/materias/{materia_id}/modulos",
        params={"docente_id": teacher["id"]},
        json={"titulo": "Módulo Opciones"},
    ).json()["id"]
    leccion_id = client.post(
        f"/api/modulos/{modulo_id}/lecciones",
        params={"docente_id": teacher["id"]},
        json={"titulo": "Lección Opciones"},
    ).json()["id"]

    # Caso A: MULTIPLE_CHOICE con IDs explícitos
    created = client.post(
        f"/api/lecciones/{leccion_id}/ejercicios",
        params={"docente_id": teacher["id"]},
        json={
            "tipo_ejercicio": "MULTIPLE_CHOICE",
            "nivel_dificultad": 2,
            "enunciado": "¿Cuál cláusula filtra filas?",
            "explicacion_pedagogica": "WHERE filtra filas antes de agrupar.",
            "opciones": [
                {"texto_opcion": "WHERE", "es_correcta": True},
                {"texto_opcion": "GROUP BY", "es_correcta": False},
                {"texto_opcion": "ORDER BY", "es_correcta": False},
            ],
        },
    ).json()
    orig_opts = created["opciones"]
    orig_ids = [o["id"] for o in orig_opts]

    # Editar conservando las dos primeras (con sus IDs), eliminando la tercera y añadiendo una nueva
    updated = client.put(
        f"/api/ejercicios/{created['id']}",
        params={"docente_id": teacher["id"]},
        json={
            "tipo_ejercicio": "MULTIPLE_CHOICE",
            "nivel_dificultad": 2,
            "enunciado": "¿Cuál cláusula filtra filas en SQL?",
            "explicacion_pedagogica": "WHERE filtra filas individuales.",
            "opciones": [
                {
                    "id": orig_opts[0]["id"],
                    "texto_opcion": "WHERE (editada)",
                    "es_correcta": True,
                },
                {
                    "id": orig_opts[1]["id"],
                    "texto_opcion": "HAVING",
                    "es_correcta": False,
                },
                {"texto_opcion": "LIMIT", "es_correcta": False},
            ],
        },
    )
    assert updated.status_code == 200, updated.text
    new_opts = updated.json()["opciones"]
    new_ids = [o["id"] for o in new_opts]

    assert orig_ids[0] in new_ids
    assert orig_ids[1] in new_ids
    assert orig_ids[2] not in new_ids
    assert len(new_ids) == 3

    # Caso B: PUT sin IDs explícitos (cliente legacy) también conserva IDs por posición
    updated_legacy = client.put(
        f"/api/ejercicios/{created['id']}",
        params={"docente_id": teacher["id"]},
        json={
            "tipo_ejercicio": "MULTIPLE_CHOICE",
            "nivel_dificultad": 2,
            "enunciado": "¿Cuál cláusula filtra filas en SQL?",
            "explicacion_pedagogica": "WHERE filtra filas individuales.",
            "opciones": [
                {"texto_opcion": "WHERE", "es_correcta": True},
                {"texto_opcion": "HAVING", "es_correcta": False},
                {"texto_opcion": "LIMIT", "es_correcta": False},
            ],
        },
    )
    assert updated_legacy.status_code == 200, updated_legacy.text
    assert [o["id"] for o in updated_legacy.json()["opciones"]] == new_ids

    # Caso C: ORDER_QUERY intercambiando orden_correcto sin violar uq_opciones_orden
    order_ej = client.post(
        f"/api/lecciones/{leccion_id}/ejercicios",
        params={"docente_id": teacher["id"]},
        json={
            "tipo_ejercicio": "ORDER_QUERY",
            "nivel_dificultad": 3,
            "enunciado": "Ordena la consulta SELECT",
            "explicacion_pedagogica": "SELECT va antes que FROM.",
            "opciones": [
                {"texto_opcion": "SELECT *", "orden_correcto": 1},
                {"texto_opcion": "FROM usuarios", "orden_correcto": 2},
            ],
        },
    ).json()
    o1, o2 = order_ej["opciones"]

    swapped = client.put(
        f"/api/ejercicios/{order_ej['id']}",
        params={"docente_id": teacher["id"]},
        json={
            "tipo_ejercicio": "ORDER_QUERY",
            "nivel_dificultad": 3,
            "enunciado": "Ordena la consulta SELECT",
            "explicacion_pedagogica": "SELECT va antes que FROM.",
            "opciones": [
                {"id": o1["id"], "texto_opcion": "FROM usuarios", "orden_correcto": 2},
                {"id": o2["id"], "texto_opcion": "SELECT *", "orden_correcto": 1},
            ],
        },
    )
    assert swapped.status_code == 200, swapped.text
    assert {o["id"] for o in swapped.json()["opciones"]} == {o1["id"], o2["id"]}


def test_racha_usa_zona_horaria_caracas(client, db):
    student = _create_profile(client, "ESTUDIANTE", "Estudiante Racha")
    join = client.post(
        "/api/materias/unirse",
        json={"estudiante_id": student["id"], "codigo_acceso": DEMO_CODE},
    )
    assert join.status_code == 200, join.text

    # Buscar un ejercicio con opción correcta
    opt = db.execute(
        """
        SELECT e.id AS ejercicio_id, o.id AS opcion_id
        FROM ejercicios e
        JOIN opciones_ejercicio o ON o.ejercicio_id = e.id
        WHERE e.tipo_ejercicio = 'MULTIPLE_CHOICE' AND o.es_correcta = TRUE
        LIMIT 1
        """
    ).fetchone()
    sesion_id = str(uuid.uuid4())

    # 1) 2026-12-10 23:30 UTC == 2026-12-10 19:30 Caracas (día 10)
    aplicar_intento(
        db,
        usuario_id=student["id"],
        ejercicio_id=opt["ejercicio_id"],
        sesion_id=sesion_id,
        contexto="LECCION",
        tiempo_respuesta_ms=5000,
        opcion_id=opt["opcion_id"],
        origen="OFFLINE",
        fecha_intento=datetime(2026, 12, 10, 23, 30, tzinfo=timezone.utc),
    )
    db.commit()
    g1 = db.execute(
        "SELECT racha_dias_actual, ultima_fecha_practica FROM gamificacion_usuario WHERE usuario_id = %s",
        (student["id"],),
    ).fetchone()
    assert g1["racha_dias_actual"] == 1
    assert g1["ultima_fecha_practica"] == date(2026, 12, 10)

    # 2) 2026-12-11 01:30 UTC == 2026-12-10 21:30 Caracas (sigue siendo día 10 en Venezuela)
    aplicar_intento(
        db,
        usuario_id=student["id"],
        ejercicio_id=opt["ejercicio_id"],
        sesion_id=sesion_id,
        contexto="LECCION",
        tiempo_respuesta_ms=5000,
        opcion_id=opt["opcion_id"],
        origen="OFFLINE",
        fecha_intento=datetime(2026, 12, 11, 1, 30, tzinfo=timezone.utc),
    )
    db.commit()
    g2 = db.execute(
        "SELECT racha_dias_actual, ultima_fecha_practica FROM gamificacion_usuario WHERE usuario_id = %s",
        (student["id"],),
    ).fetchone()
    assert g2["racha_dias_actual"] == 1
    assert g2["ultima_fecha_practica"] == date(2026, 12, 10)

    # 3) 2026-12-11 04:30 UTC == 2026-12-11 00:30 Caracas (día 11 en Venezuela -> racha sube a 2)
    aplicar_intento(
        db,
        usuario_id=student["id"],
        ejercicio_id=opt["ejercicio_id"],
        sesion_id=sesion_id,
        contexto="LECCION",
        tiempo_respuesta_ms=5000,
        opcion_id=opt["opcion_id"],
        origen="OFFLINE",
        fecha_intento=datetime(2026, 12, 11, 4, 30, tzinfo=timezone.utc),
    )
    db.commit()
    g3 = db.execute(
        "SELECT racha_dias_actual, ultima_fecha_practica FROM gamificacion_usuario WHERE usuario_id = %s",
        (student["id"],),
    ).fetchone()
    assert g3["racha_dias_actual"] == 2
    assert g3["ultima_fecha_practica"] == date(2026, 12, 11)


def test_intento_idempotente_por_uuid(client, db):
    student = _create_profile(client, "ESTUDIANTE", "Estudiante Idempotente")
    client.post(
        "/api/materias/unirse",
        json={"estudiante_id": student["id"], "codigo_acceso": DEMO_CODE},
    )
    opt = db.execute(
        """
        SELECT e.id AS ejercicio_id, o.id AS opcion_id
        FROM ejercicios e
        JOIN opciones_ejercicio o ON o.ejercicio_id = e.id
        WHERE e.tipo_ejercicio = 'MULTIPLE_CHOICE' AND o.es_correcta = TRUE
        LIMIT 1
        """
    ).fetchone()

    attempt_uuid = str(uuid.uuid4())
    payload = {
        "usuario_id": student["id"],
        "ejercicio_id": opt["ejercicio_id"],
        "sesion_id": str(uuid.uuid4()),
        "contexto": "LECCION",
        "tiempo_respuesta_ms": 4000,
        "opcion_id": opt["opcion_id"],
        "uuid": attempt_uuid,
    }

    r1 = client.post("/api/intentos", json=payload)
    assert r1.status_code == 200, r1.text
    r2 = client.post("/api/intentos", json=payload)
    assert r2.status_code == 200, r2.text

    assert r1.json()["intento"]["id"] == r2.json()["intento"]["id"]
    assert r1.json()["gamificacion"]["xp_total"] == r2.json()["gamificacion"]["xp_total"]

    count = db.execute(
        "SELECT COUNT(*) AS total FROM intentos_ejercicio WHERE uuid = %s::uuid",
        (attempt_uuid,),
    ).fetchone()["total"]
    assert count == 1
