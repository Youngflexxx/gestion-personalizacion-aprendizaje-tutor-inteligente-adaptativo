"""Pruebas de integración de la Fase 1 (POST /api/sync/pull)."""

from __future__ import annotations

import uuid

DEMO_CODE = "SABD-2026-D2"


def _create_profile(client, rol: str, prefix: str) -> dict:
    resp = client.post(
        "/api/perfiles",
        json={"nombre_completo": f"{prefix} {uuid.uuid4().hex[:8]}", "rol": rol},
    )
    assert resp.status_code == 201, resp.text
    return resp.json()


def test_sync_pull_inicial_e_incremental(client):
    student = _create_profile(client, "ESTUDIANTE", "Estudiante Pull")
    join = client.post(
        "/api/materias/unirse",
        json={"estudiante_id": student["id"], "codigo_acceso": DEMO_CODE},
    )
    assert join.status_code == 200, join.text
    materia_id = join.json()["id"]

    # 1. Pull inicial completo
    r1 = client.post(
        "/api/sync/pull",
        json={
            "usuario_id": student["id"],
            "versiones": {},
            "cursor_intentos": 0,
        },
    )
    assert r1.status_code == 200, r1.text
    data1 = r1.json()

    assert data1["protocolo_sync"] == 1
    assert uuid.UUID(data1["instancia_id"])
    assert data1["perfil"]["id"] == student["id"]
    assert len(data1["materias"]) == 1
    assert data1["materias_removidas"] == []
    assert str(materia_id) in data1["contenido"]

    pack = data1["contenido"][str(materia_id)]
    assert len(pack["modulos"]) >= 5
    assert len(pack["lecciones"]) >= 10
    assert len(pack["ejercicios"]) >= 30
    assert len(pack["opciones"]) >= 60
    # Confirmación Q1: opciones incluyen es_correcta y orden_correcto
    assert "es_correcta" in pack["opciones"][0]
    assert "orden_correcto" in pack["opciones"][0]
    assert "explicacion_pedagogica" in pack["ejercicios"][0]

    assert len(data1["catalogo_insignias"]) >= 4
    assert len(data1["estado"]["progreso"]) >= 5
    assert data1["estado"]["gamificacion"]["usuario_id"] == student["id"]
    assert data1["intentos"] == []
    assert data1["nuevo_cursor"] == 0
    assert data1["hay_mas_intentos"] is False

    # 2. Pull incremental sin cambios -> contenido vacío
    versiones = {str(m["id"]): m["version_contenido"] for m in data1["materias"]}
    r2 = client.post(
        "/api/sync/pull",
        json={
            "usuario_id": student["id"],
            "versiones": versiones,
            "cursor_intentos": data1["nuevo_cursor"],
        },
    )
    assert r2.status_code == 200, r2.text
    data2 = r2.json()
    assert data2["contenido"] == {}
    assert data2["intentos"] == []
    assert data2["materias_removidas"] == []


def test_sync_pull_detecta_cambio_de_contenido_y_materia_removida(client):
    teacher = _create_profile(client, "DOCENTE", "Docente Pull")
    student = _create_profile(client, "ESTUDIANTE", "Alumno Pull")
    code = f"PUL-{uuid.uuid4().hex[:6].upper()}"

    materia_id = client.post(
        "/api/materias",
        json={
            "docente_id": teacher["id"],
            "nombre": "Materia Pull",
            "codigo_acceso": code,
        },
    ).json()["id"]
    client.post(
        "/api/materias/unirse",
        json={"estudiante_id": student["id"], "codigo_acceso": code},
    )

    # Pull inicial
    p1 = client.post(
        "/api/sync/pull",
        json={"usuario_id": student["id"], "versiones": {}, "cursor_intentos": 0},
    ).json()
    versiones = {str(m["id"]): m["version_contenido"] for m in p1["materias"]}
    assert str(materia_id) in p1["contenido"]

    # Docente agrega un módulo -> sube version_contenido
    mod = client.post(
        f"/api/materias/{materia_id}/modulos",
        params={"docente_id": teacher["id"]},
        json={"titulo": "Nuevo Módulo"},
    )
    assert mod.status_code == 201, mod.text

    # Pull incremental -> solo baja la materia que cambió
    p2 = client.post(
        "/api/sync/pull",
        json={"usuario_id": student["id"], "versiones": versiones, "cursor_intentos": 0},
    ).json()
    assert str(materia_id) in p2["contenido"]
    assert len(p2["contenido"][str(materia_id)]["modulos"]) == 1

    # Docente desactiva la materia -> aparece en materias_removidas
    versiones2 = {str(m["id"]): m["version_contenido"] for m in p2["materias"]}
    del_resp = client.delete(
        f"/api/materias/{materia_id}",
        params={"docente_id": teacher["id"]},
    )
    assert del_resp.status_code == 204, del_resp.text

    p3 = client.post(
        "/api/sync/pull",
        json={"usuario_id": student["id"], "versiones": versiones2, "cursor_intentos": 0},
    ).json()
    assert materia_id in p3["materias_removidas"]
    assert p3["materias"] == []


def test_sync_pull_delta_intentos_y_404_perfil(client, db):
    # Usuario inexistente -> 404
    missing = client.post(
        "/api/sync/pull",
        json={"usuario_id": 999999, "versiones": {}, "cursor_intentos": 0},
    )
    assert missing.status_code == 404

    student = _create_profile(client, "ESTUDIANTE", "Alumno Delta")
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

    # Registrar un intento online
    client.post(
        "/api/intentos",
        json={
            "usuario_id": student["id"],
            "ejercicio_id": opt["ejercicio_id"],
            "sesion_id": str(uuid.uuid4()),
            "contexto": "LECCION",
            "tiempo_respuesta_ms": 4000,
            "opcion_id": opt["opcion_id"],
        },
    )

    p1 = client.post(
        "/api/sync/pull",
        json={"usuario_id": student["id"], "versiones": {}, "cursor_intentos": 0},
    ).json()
    assert len(p1["intentos"]) == 1
    assert p1["nuevo_cursor"] == p1["intentos"][0]["id"]

    # Segundo pull con el nuevo cursor -> 0 intentos nuevos
    p2 = client.post(
        "/api/sync/pull",
        json={
            "usuario_id": student["id"],
            "versiones": {str(m["id"]): m["version_contenido"] for m in p1["materias"]},
            "cursor_intentos": p1["nuevo_cursor"],
        },
    ).json()
    assert p2["intentos"] == []
    assert p2["nuevo_cursor"] == p1["nuevo_cursor"]
