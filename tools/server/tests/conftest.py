"""Fixtures de integración para la API y los triggers de Solzen.

Levanta un PostgreSQL 16 temporal con los scripts de `database/`, de modo que
las pruebas no tocan la base de desarrollo del servidor local.
"""

from __future__ import annotations

import os
import shutil
import socket
import subprocess
import sys
import tempfile
import time
from pathlib import Path

import pytest

SERVER_DIR = Path(__file__).resolve().parents[1]
REPO_DIR = Path(__file__).resolve().parents[3]
DATABASE_DIR = REPO_DIR / "database"
PG_BIN = SERVER_DIR / "pgsql" / "bin"

sys.path.insert(0, str(SERVER_DIR))

NO_WINDOW = subprocess.CREATE_NO_WINDOW if os.name == "nt" else 0


def _exe(name: str) -> str:
    return f"{name}.exe" if os.name == "nt" else name


def _run(
    args: list[str | Path],
    check: bool = True,
    log_file: Path | None = None,
) -> subprocess.CompletedProcess:
    env = os.environ.copy()
    env["PGCLIENTENCODING"] = "UTF8"
    command = [str(arg) for arg in args]

    # pg_ctl deja el proceso de PostgreSQL heredando los descriptores. Si se
    # usa capture_output, el pipe nunca cierra y subprocess.run se queda
    # esperando indefinidamente. Por eso el arranque y la parada escriben a un
    # archivo en lugar de a pipes.
    if log_file is not None:
        with log_file.open("ab") as stream:
            result = subprocess.run(
                command,
                stdout=stream,
                stderr=subprocess.STDOUT,
                creationflags=NO_WINDOW,
                env=env,
                timeout=180,
            )
    else:
        result = subprocess.run(
            command,
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            creationflags=NO_WINDOW,
            env=env,
            timeout=180,
        )

    if check and result.returncode != 0:
        detail = ""
        if result.stdout:
            detail += f"\n{result.stdout}"
        if result.stderr:
            detail += f"\n{result.stderr}"
        if log_file is not None:
            detail += f"\nRevisa {log_file}"
        raise RuntimeError(
            f"Falló {' '.join(command)}:{detail}"
        )
    return result


def _free_port() -> int:
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as sock:
        sock.bind(("127.0.0.1", 0))
        return int(sock.getsockname()[1])


def _apply_sql(psql: Path, port: int, database: str, filename: str) -> None:
    _run(
        [
            psql,
            "-h",
            "127.0.0.1",
            "-p",
            str(port),
            "-U",
            "postgres",
            "-d",
            database,
            "-v",
            "ON_ERROR_STOP=1",
            "-f",
            DATABASE_DIR / filename,
        ]
    )


@pytest.fixture(scope="session")
def database_url() -> str:
    """DSN de una base temporal con esquema, triggers, seed y vistas."""
    external = os.environ.get("SOLZEN_TEST_DATABASE_URL")
    if external:
        os.environ["SOLZEN_DATABASE_URL"] = external
        yield external
        return

    if not PG_BIN.is_dir():
        pytest.skip(
            "No se encontró tools/server/pgsql. Ejecuta una vez el servidor "
            "portable o define SOLZEN_TEST_DATABASE_URL."
        )

    workdir = Path(tempfile.mkdtemp(prefix="solzen-test-pg-"))
    data = workdir / "data"
    log = workdir / "postgres.log"
    control_log = workdir / "pg_ctl.log"
    port = _free_port()
    initdb = PG_BIN / _exe("initdb")
    pg_ctl = PG_BIN / _exe("pg_ctl")
    createdb = PG_BIN / _exe("createdb")
    psql = PG_BIN / _exe("psql")

    try:
        _run(
            [
                initdb,
                "-D",
                data,
                "-U",
                "postgres",
                "-A",
                "trust",
                "--encoding=UTF8",
                "--locale=C",
            ]
        )
        _run(
            [
                pg_ctl,
                "-D",
                data,
                "-l",
                log,
                "-o",
                f"-p {port} -c listen_addresses=127.0.0.1 -c fsync=off",
                "-w",
                "start",
            ],
            log_file=control_log,
        )
        _run(
            [
                createdb,
                "-h",
                "127.0.0.1",
                "-p",
                str(port),
                "-U",
                "postgres",
                "solzen_test",
            ]
        )
        _apply_sql(psql, port, "solzen_test", "01_schema.sql")
        _apply_sql(psql, port, "solzen_test", "04_triggers.sql")
        _apply_sql(psql, port, "solzen_test", "05_sync.sql")
        _apply_sql(psql, port, "solzen_test", "03_seed.sql")
        _apply_sql(psql, port, "solzen_test", "02_views.sql")

        dsn = f"postgresql://postgres@127.0.0.1:{port}/solzen_test"
        os.environ["SOLZEN_DATABASE_URL"] = dsn
        yield dsn
    finally:
        _run(
            [pg_ctl, "-D", data, "-m", "fast", "-w", "stop"],
            check=False,
            log_file=control_log,
        )
        time.sleep(0.2)
        shutil.rmtree(workdir, ignore_errors=True)


@pytest.fixture(scope="session")
def client(database_url: str):
    from fastapi.testclient import TestClient

    from app.main import app

    with TestClient(app) as test_client:
        yield test_client


@pytest.fixture()
def db(database_url: str):
    import psycopg
    from psycopg.rows import dict_row

    conn = psycopg.connect(database_url, row_factory=dict_row)
    try:
        yield conn
    finally:
        conn.close()
