"""Pruebas directas de los triggers de integridad y adaptación."""

from __future__ import annotations

import uuid

import psycopg
import pytest
from psycopg.rows import dict_row


def _exercise(conn, tipo: str, dificultad: int = 2) -> int:
    row = conn.execute(
        """
        INSERT INTO ejercicios (
            leccion_id, tipo_ejercicio, nivel_dificultad, enunciado,
            tiempo_estimado_seg, explicacion_pedagogica
        )
        VALUES (1, %s, %s, %s, 20, %s)
        RETURNING id
        """,
        (
            tipo,
            dificultad,
            f"Ejercicio de prueba {uuid.uuid4().hex[:8]}",
            "Explicación de prueba para el trigger.",
        ),
    ).fetchone()
    assert row is not None
    return int(row["id"])


def test_true_false_con_tres_opciones_se_rechaza(database_url):
    conn = psycopg.connect(database_url, row_factory=dict_row)
    try:
        exercise_id = _exercise(conn, "TRUE_FALSE")
        conn.execute(
            """
            INSERT INTO opciones_ejercicio
                (ejercicio_id, texto_opcion, es_correcta)
            VALUES
                (%s, 'Verdadero', TRUE),
                (%s, 'Falso', FALSE),
                (%s, 'Tal vez', FALSE)
            """,
            (exercise_id, exercise_id, exercise_id),
        )
        with pytest.raises(psycopg.errors.RaiseException):
            conn.commit()
    finally:
        conn.rollback()
        conn.close()


def test_order_query_exige_orden_en_todos_los_bloques(database_url):
    conn = psycopg.connect(database_url, row_factory=dict_row)
    try:
        exercise_id = _exercise(conn, "ORDER_QUERY")
        conn.execute(
            """
            INSERT INTO opciones_ejercicio
                (ejercicio_id, texto_opcion, es_correcta, orden_correcto)
            VALUES
                (%s, 'SELECT *', FALSE, 1),
                (%s, 'FROM estudiantes', FALSE, NULL)
            """,
            (exercise_id, exercise_id),
        )
        with pytest.raises(psycopg.errors.RaiseException):
            conn.commit()
    finally:
        conn.rollback()
        conn.close()


def test_opciones_validas_se_aceptan(database_url):
    conn = psycopg.connect(database_url, row_factory=dict_row)
    exercise_id = None
    try:
        exercise_id = _exercise(conn, "TRUE_FALSE")
        conn.execute(
            """
            INSERT INTO opciones_ejercicio
                (ejercicio_id, texto_opcion, es_correcta)
            VALUES
                (%s, 'Verdadero', TRUE),
                (%s, 'Falso', FALSE)
            """,
            (exercise_id, exercise_id),
        )
        conn.commit()

        total = conn.execute(
            "SELECT COUNT(*) AS total FROM opciones_ejercicio WHERE ejercicio_id = %s",
            (exercise_id,),
        ).fetchone()["total"]
        assert total == 2
    finally:
        if exercise_id is not None:
            conn.execute("DELETE FROM ejercicios WHERE id = %s", (exercise_id,))
            conn.commit()
        conn.close()
