"""Pruebas de integración de la API de Solzen sobre PostgreSQL real."""

from __future__ import annotations

import uuid

DEMO_CODE = "SABD-2026-D2"
DEMO_MATERIA_ID = 1
DEMO_LECCION_ID = 1


def _unique_name(prefix: str) -> str:
    return f"{prefix} {uuid.uuid4().hex[:8]}"


def _create_profile(client, rol: str, prefix: str) -> dict:
    response = client.post(
        "/api/perfiles",
        json={"nombre_completo": _unique_name(prefix), "rol": rol},
    )
    assert response.status_code == 201, response.text
    return response.json()


def _create_student(client) -> dict:
    return _create_profile(client, "ESTUDIANTE", "Estudiante")


def _create_teacher(client) -> dict:
    return _create_profile(client, "DOCENTE", "Docente")


def _join(client, student_id: int, code: str = DEMO_CODE) -> dict:
    response = client.post(
        "/api/materias/unirse",
        json={"estudiante_id": student_id, "codigo_acceso": code},
    )
    assert response.status_code == 200, response.text
    return response.json()


def _session(client, lesson_id: int, student_id: int) -> dict:
    response = client.get(
        f"/api/lecciones/{lesson_id}/sesion",
        params={"usuario_id": student_id},
    )
    assert response.status_code == 200, response.text
    return response.json()


def _correct_option(db, exercise_id: int) -> int:
    row = db.execute(
        """
        SELECT id FROM opciones_ejercicio
        WHERE ejercicio_id = %s AND es_correcta = TRUE
        ORDER BY id LIMIT 1
        """,
        (exercise_id,),
    ).fetchone()
    assert row is not None
    return int(row["id"])


def _wrong_option(db, exercise_id: int) -> int:
    row = db.execute(
        """
        SELECT id FROM opciones_ejercicio
        WHERE ejercicio_id = %s AND es_correcta = FALSE
        ORDER BY id LIMIT 1
        """,
        (exercise_id,),
    ).fetchone()
    assert row is not None
    return int(row["id"])


def _order(db, exercise_id: int, correct: bool = True) -> list[int]:
    rows = db.execute(
        """
        SELECT id FROM opciones_ejercicio
        WHERE ejercicio_id = %s
        ORDER BY orden_correcto
        """,
        (exercise_id,),
    ).fetchall()
    ids = [int(row["id"]) for row in rows]
    return ids if correct else list(reversed(ids))


def _answer(db, exercise: dict, correct: bool = True) -> dict:
    if exercise["tipo_ejercicio"] == "ORDER_QUERY":
        return {"orden_opciones": _order(db, exercise["id"], correct)}
    option = (
        _correct_option(db, exercise["id"])
        if correct
        else _wrong_option(db, exercise["id"])
    )
    return {"opcion_id": option}


def _attempt(
    client,
    db,
    *,
    student_id: int,
    exercise: dict,
    session_id: str,
    correct: bool = True,
    tiempo_ms: int = 500,
    contexto: str = "LECCION",
) -> dict:
    payload = {
        "usuario_id": student_id,
        "ejercicio_id": exercise["id"],
        "sesion_id": session_id,
        "contexto": contexto,
        "tiempo_respuesta_ms": tiempo_ms,
        **_answer(db, exercise, correct),
    }
    response = client.post("/api/intentos", json=payload)
    assert response.status_code == 200, response.text
    return response.json()


def test_health_y_seed(client):
    response = client.get("/api/health")
    assert response.status_code == 200
    data = response.json()
    assert data["status"] == "ok"
    assert data["db"] == "ok"
    assert data["app_version"].startswith("0.4.0")
    assert data["tablas"] >= 14

    perfiles = client.get("/api/perfiles").json()
    assert any(perfil["nombre_completo"] == "Prof. Edwin Flores" for perfil in perfiles)
    assert any(perfil["nombre_completo"] == "María González" for perfil in perfiles)


def test_estudiante_se_une_y_ve_contenido_bloqueado(client):
    student = _create_student(client)
    subject = _join(client, student["id"])
    assert subject["codigo_acceso"] == DEMO_CODE

    response = client.get(
        f"/api/materias/{DEMO_MATERIA_ID}/contenido",
        params={"usuario_id": student["id"]},
    )
    assert response.status_code == 200, response.text
    content = response.json()
    first_module = content["modulos"][0]
    assert first_module["lecciones"][0]["bloqueada"] is False
    assert first_module["lecciones"][1]["bloqueada"] is True

    session = _session(client, DEMO_LECCION_ID, student["id"])
    assert session["ejercicios"]
    for exercise in session["ejercicios"]:
        assert "es_correcta" not in exercise
        if exercise["tipo_ejercicio"] == "TRUE_FALSE":
            texts = [option["texto_opcion"].lower() for option in exercise["opciones"]]
            assert "verdader" in texts[0]
            assert "falso" in texts[1]


def test_acierto_actualiza_dominio_y_xp(client, db):
    student = _create_student(client)
    _join(client, student["id"])
    session = _session(client, DEMO_LECCION_ID, student["id"])
    exercise = session["ejercicios"][0]
    difficulty = exercise["nivel_dificultad"]

    result = _attempt(
        client,
        db,
        student_id=student["id"],
        exercise=exercise,
        session_id=str(uuid.uuid4()),
        correct=True,
    )
    assert result["es_correcto"] is True
    expected_domain = 20 + 6 + difficulty
    assert result["decision"]["dominio_actual"] == expected_domain
    assert result["decision"]["xp_ganado"] == 10 + 2 * difficulty + 3
    assert result["progreso"]["nivel_dominio"] == expected_domain
    assert result["gamificacion"]["xp_total"] == result["decision"]["xp_ganado"]
    assert result["gamificacion"]["racha_dias_actual"] == 1


def test_dos_errores_activan_refuerzo(client, db):
    student = _create_student(client)
    _join(client, student["id"])
    session = _session(client, DEMO_LECCION_ID, student["id"])
    exercise = session["ejercicios"][0]

    first = _attempt(
        client,
        db,
        student_id=student["id"],
        exercise=exercise,
        session_id=str(uuid.uuid4()),
        correct=False,
    )
    second = _attempt(
        client,
        db,
        student_id=student["id"],
        exercise=exercise,
        session_id=str(uuid.uuid4()),
        correct=False,
    )

    assert first["decision"]["xp_ganado"] == 0
    assert second["decision"]["xp_ganado"] == 0
    assert second["decision"]["errores_consecutivos"] == 2
    assert second["decision"]["refuerzo"] is True
    assert second["progreso"]["racha_errores_consecutivos"] == 2
    assert second["progreso"]["dificultad_actual"] >= 1


def test_dos_errores_bajan_la_dificultad(client, db):
    student = _create_student(client)
    _join(client, student["id"])
    session = _session(client, DEMO_LECCION_ID, student["id"])
    exercise = next(
        item for item in session["ejercicios"] if item["nivel_dificultad"] >= 2
    )

    db.execute(
        """
        UPDATE progreso_modulo_usuario
        SET nivel_dominio = 50, dificultad_actual = 3,
            racha_errores_consecutivos = 1
        WHERE usuario_id = %s AND modulo_id = 1
        """,
        (student["id"],),
    )
    db.commit()

    result = _attempt(
        client,
        db,
        student_id=student["id"],
        exercise=exercise,
        session_id=str(uuid.uuid4()),
        correct=False,
    )
    assert result["decision"]["errores_consecutivos"] == 2
    assert result["decision"]["refuerzo"] is True
    assert result["progreso"]["nivel_dominio"] < 50
    assert result["progreso"]["dificultad_actual"] <= 2


def test_clamp_del_dominio_en_100(client, db):
    student = _create_student(client)
    _join(client, student["id"])
    session = _session(client, DEMO_LECCION_ID, student["id"])
    exercise = session["ejercicios"][0]

    last = None
    for _ in range(15):
        last = _attempt(
            client,
            db,
            student_id=student["id"],
            exercise=exercise,
            session_id=str(uuid.uuid4()),
            correct=True,
        )
    assert last is not None
    assert last["decision"]["dominio_actual"] == 100
    assert last["progreso"]["nivel_dominio"] == 100


def test_fallo_entra_a_repaso_y_sale_al_acertar(client, db):
    student = _create_student(client)
    _join(client, student["id"])
    session = _session(client, DEMO_LECCION_ID, student["id"])
    exercise = session["ejercicios"][0]

    _attempt(
        client,
        db,
        student_id=student["id"],
        exercise=exercise,
        session_id=str(uuid.uuid4()),
        correct=False,
    )
    review = client.get(
        f"/api/estudiantes/{student['id']}/repaso",
        params={"materia_id": DEMO_MATERIA_ID},
    )
    assert review.status_code == 200, review.text
    ids = [item["id"] for item in review.json()["ejercicios"]]
    assert exercise["id"] in ids

    _attempt(
        client,
        db,
        student_id=student["id"],
        exercise=exercise,
        session_id=str(uuid.uuid4()),
        correct=True,
    )
    review_after = client.get(
        f"/api/estudiantes/{student['id']}/repaso",
        params={"materia_id": DEMO_MATERIA_ID},
    )
    ids_after = [item["id"] for item in review_after.json()["ejercicios"]]
    assert exercise["id"] not in ids_after


def test_finalizar_leccion_otorga_bonus_e_insignia(client, db):
    student = _create_student(client)
    _join(client, student["id"])
    session = _session(client, DEMO_LECCION_ID, student["id"])
    session_id = str(uuid.uuid4())
    xp_acumulada = 0

    for exercise in session["ejercicios"]:
        result = _attempt(
            client,
            db,
            student_id=student["id"],
            exercise=exercise,
            session_id=session_id,
            correct=True,
        )
        xp_acumulada += result["decision"]["xp_ganado"]

    response = client.post(
        f"/api/sesiones/{session_id}/finalizar",
        json={
            "usuario_id": student["id"],
            "leccion_id": DEMO_LECCION_ID,
            "contexto": "LECCION",
            "vidas_restantes": 2,
        },
    )
    assert response.status_code == 200, response.text
    summary = response.json()
    assert summary["leccion_completada"] is True
    assert summary["xp_bonus"] == 20
    assert summary["xp_total"] == xp_acumulada + 20
    assert any(
        badge["codigo"] == "PRIMER_PASO" for badge in summary["nuevas_insignias"]
    )

    gamification = client.get(
        f"/api/estudiantes/{student['id']}/gamificacion"
    ).json()
    assert gamification["xp_total"] == xp_acumulada + 20


def test_analitica_docente_y_permisos(client):
    response = client.get(
        f"/api/materias/{DEMO_MATERIA_ID}/analitica",
        params={"docente_id": 1},
    )
    assert response.status_code == 200, response.text
    data = response.json()
    assert data["kpis"] is not None
    assert data["kpis"]["estudiantes_inscritos"] >= 3
    assert isinstance(data["semaforo"], list)
    assert isinstance(data["deficiencias"], list)
    assert all(
        item["total_intentos"] > 0 and item["total_errores"] > 0
        for item in data["deficiencias"]
    )

    forbidden = client.get(
        f"/api/materias/{DEMO_MATERIA_ID}/analitica",
        params={"docente_id": 2},
    )
    assert forbidden.status_code == 403


def test_docente_crea_contenido_y_valida_opciones(client):
    teacher = _create_teacher(client)
    code = f"TEST-{uuid.uuid4().hex[:8].upper()}"
    subject_response = client.post(
        "/api/materias",
        json={
            "docente_id": teacher["id"],
            "nombre": "Materia de prueba",
            "descripcion": "Contenido temporal para pruebas.",
            "codigo_acceso": code,
            "periodo_academico": "2026-II",
        },
    )
    assert subject_response.status_code == 201, subject_response.text
    subject = subject_response.json()

    module_response = client.post(
        f"/api/materias/{subject['id']}/modulos",
        params={"docente_id": teacher["id"]},
        json={"titulo": "Módulo de prueba", "descripcion": "Temporal"},
    )
    assert module_response.status_code == 201, module_response.text
    module = module_response.json()

    lesson_response = client.post(
        f"/api/modulos/{module['id']}/lecciones",
        params={"docente_id": teacher["id"]},
        json={"titulo": "Lección de prueba", "xp_recompensa": 15},
    )
    assert lesson_response.status_code == 201, lesson_response.text
    lesson = lesson_response.json()

    valid_exercise = client.post(
        f"/api/lecciones/{lesson['id']}/ejercicios",
        params={"docente_id": teacher["id"]},
        json={
            "tipo_ejercicio": "TRUE_FALSE",
            "nivel_dificultad": 2,
            "enunciado": "Una clave primaria identifica cada fila.",
            "explicacion_pedagogica": "La clave primaria es única y no nula.",
            "tiempo_estimado_seg": 20,
            "opciones": [
                {"texto_opcion": "Verdadero", "es_correcta": True},
                {"texto_opcion": "Falso", "es_correcta": False},
            ],
        },
    )
    assert valid_exercise.status_code == 201, valid_exercise.text
    assert len(valid_exercise.json()["opciones"]) == 2

    invalid_exercise = client.post(
        f"/api/lecciones/{lesson['id']}/ejercicios",
        params={"docente_id": teacher["id"]},
        json={
            "tipo_ejercicio": "TRUE_FALSE",
            "nivel_dificultad": 2,
            "enunciado": "Este ejercicio tiene tres opciones y debe fallar.",
            "explicacion_pedagogica": "El trigger exige exactamente dos opciones.",
            "tiempo_estimado_seg": 20,
            "opciones": [
                {"texto_opcion": "Verdadero", "es_correcta": True},
                {"texto_opcion": "Falso", "es_correcta": False},
                {"texto_opcion": "Tal vez", "es_correcta": False},
            ],
        },
    )
    assert invalid_exercise.status_code == 400

    exercises = client.get(
        f"/api/lecciones/{lesson['id']}/ejercicios",
        params={"docente_id": teacher["id"]},
    )
    assert exercises.status_code == 200
    assert len(exercises.json()) == 1
