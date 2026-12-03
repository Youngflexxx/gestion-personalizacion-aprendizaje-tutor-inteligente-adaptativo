"""Conexión a PostgreSQL para el servidor local de Solzen."""

from __future__ import annotations

import os

import psycopg
from psycopg.rows import dict_row

DEFAULT_DSN = "postgresql://postgres@127.0.0.1:55432/solzen"


def database_url() -> str:
    """DSN activo. Se lee en cada conexión para permitir tests y configuración."""
    return os.environ.get("SOLZEN_DATABASE_URL", DEFAULT_DSN)


def get_db():
    """Dependencia FastAPI: una conexión por petición."""
    conn = psycopg.connect(database_url(), row_factory=dict_row)
    try:
        yield conn
        conn.commit()
    except Exception:
        conn.rollback()
        raise
    finally:
        conn.close()
