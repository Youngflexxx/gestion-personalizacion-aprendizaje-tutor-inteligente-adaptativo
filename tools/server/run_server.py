"""Servidor portable de Solzen.

Un solo comando levanta PostgreSQL, prepara la base, aplica el seed y arranca
la API que consume la app Android.

Uso:
    python run_server.py
    python run_server.py --api-port 8000 --pg-port 55432
    python run_server.py --reset
"""

from __future__ import annotations

import argparse
import atexit
import json
import os
import shutil
import signal
import socket
import subprocess
import sys
import time
import zipfile
from pathlib import Path

APP_NAME = "Solzen Server"
DB_NAME = "solzen"
DB_USER = "postgres"
DEFAULT_API_PORT = 8000
DEFAULT_PG_PORT = 55432
NO_WINDOW = subprocess.CREATE_NO_WINDOW if os.name == "nt" else 0
os.environ.setdefault("PGCLIENTENCODING", "UTF8")

BASE_DIR = (
    Path(sys.executable).resolve().parent
    if getattr(sys, "frozen", False)
    else Path(__file__).resolve().parent
)
ROOT_DIR = BASE_DIR.parent.parent if not getattr(sys, "frozen", False) else BASE_DIR


def _candidate_database_dirs() -> list[Path]:
    candidates = []
    env = os.environ.get("SOLZEN_DATABASE_DIR")
    if env:
        candidates.append(Path(env))
    candidates += [
        BASE_DIR / "database",
        BASE_DIR / "_internal" / "database",
        ROOT_DIR / "database",
        Path.cwd() / "database",
    ]
    if getattr(sys, "_MEIPASS", None):
        candidates.append(Path(sys._MEIPASS) / "database")
    return candidates


def find_database_dir() -> Path:
    for candidate in _candidate_database_dirs():
        if (candidate / "01_schema.sql").is_file():
            return candidate
    raise RuntimeError(
        "No se encontró la carpeta database/ con los scripts SQL. "
        "Colócala junto al servidor o define SOLZEN_DATABASE_DIR."
    )


def load_config() -> dict:
    config = {
        "api_port": DEFAULT_API_PORT,
        "pg_port": DEFAULT_PG_PORT,
        "bind_host": "0.0.0.0",
        "reset": False,
    }
    for path in (BASE_DIR / "config.json", BASE_DIR / "config.example.json"):
        if path.is_file():
            try:
                config.update(json.loads(path.read_text(encoding="utf-8")))
            except Exception:
                pass
            break
    return config


def find_pg_bin() -> Path | None:
    for candidate in (
        BASE_DIR / "pgsql" / "bin",
        ROOT_DIR / "tools" / "server" / "pgsql" / "bin",
    ):
        if (candidate / ("pg_ctl.exe" if os.name == "nt" else "pg_ctl")).is_file():
            return candidate
    found = shutil.which("pg_ctl.exe" if os.name == "nt" else "pg_ctl")
    return Path(found).parent if found else None


def extract_portable_pgsql() -> Path | None:
    pg_dir = BASE_DIR / "pgsql"
    if (pg_dir / "bin").is_dir():
        return pg_dir / "bin"

    zip_candidates = [
        BASE_DIR / "vendor" / "pgsql16.zip",
        BASE_DIR / "vendor" / "pgsql.zip",
        BASE_DIR / "pgsql16.zip",
    ]
    zip_path = next((path for path in zip_candidates if path.is_file()), None)
    if zip_path is None:
        return None

    print(f"Extrayendo PostgreSQL portable desde {zip_path.name}...")
    with zipfile.ZipFile(zip_path) as archive:
        archive.extractall(BASE_DIR)

    # El ZIP oficial trae una carpeta pgsql/; si trae otro nombre, la buscamos.
    if (pg_dir / "bin").is_dir():
        return pg_dir / "bin"
    for child in BASE_DIR.iterdir():
        if child.is_dir() and (child / "bin" / "pg_ctl.exe").is_file():
            if child != pg_dir:
                child.rename(pg_dir)
            return pg_dir / "bin"
    return None


def exe(name: str) -> str:
    return f"{name}.exe" if os.name == "nt" else name


def run(args: list[str | Path], timeout: int = 120) -> subprocess.CompletedProcess:
    result = subprocess.run(
        [str(arg) for arg in args],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        timeout=timeout,
        creationflags=NO_WINDOW,
    )
    return result


def check(result: subprocess.CompletedProcess, step: str) -> None:
    if result.returncode != 0:
        detail = (result.stderr or result.stdout or "").strip()
        raise RuntimeError(f"{step} falló:\n{detail}")


def port_open(host: str, port: int) -> bool:
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as sock:
        sock.settimeout(0.5)
        return sock.connect_ex((host, port)) == 0


def lan_ips() -> list[str]:
    ips: set[str] = set()
    try:
        for info in socket.getaddrinfo(socket.gethostname(), None, socket.AF_INET):
            ip = info[4][0]
            if not ip.startswith("127."):
                ips.add(ip)
    except OSError:
        pass
    return sorted(ips)


class SolzenServer:
    def __init__(self, api_port: int, pg_port: int, bind_host: str, reset: bool):
        self.api_port = api_port
        self.pg_port = pg_port
        self.bind_host = bind_host
        self.reset = reset
        self.database_dir = find_database_dir()
        self.data_dir = BASE_DIR / "data"
        self.pg_log = self.data_dir.parent / "postgres.log"
        self.pg_bin = extract_portable_pgsql() or find_pg_bin()
        self.started_here = False

        if self.pg_bin is None:
            raise RuntimeError(
                "No se encontró PostgreSQL portable.\n"
                "Coloca pgsql16.zip en tools/server/vendor/ o una carpeta "
                "pgsql/bin junto al servidor.\n"
                "También puedes instalar PostgreSQL y tener pg_ctl en el PATH."
            )

    def _pg(self, name: str) -> Path:
        return self.pg_bin / exe(name)

    def _psql(self, args: list[str], timeout: int = 300) -> subprocess.CompletedProcess:
        return run(
            [
                self._pg("psql"),
                "-h",
                "127.0.0.1",
                "-p",
                str(self.pg_port),
                "-U",
                DB_USER,
                *args,
            ],
            timeout=timeout,
        )

    def db_running(self) -> bool:
        if not (self.data_dir / "PG_VERSION").exists():
            return False
        result = run([self._pg("pg_ctl"), "-D", self.data_dir, "status"])
        return result.returncode == 0

    def start_db(self) -> None:
        if not (self.data_dir / "PG_VERSION").exists():
            print("Primera vez: creando el almacenamiento de PostgreSQL...")
            check(
                run(
                    [
                        self._pg("initdb"),
                        "-D",
                        self.data_dir,
                        "-U",
                        DB_USER,
                        "-A",
                        "trust",
                        "-E",
                        "UTF8",
                        "--locale=C",
                    ],
                    timeout=300,
                ),
                "initdb",
            )

        if self.db_running():
            print(f"PostgreSQL ya está activo en el puerto {self.pg_port}.")
            return

        print(f"Iniciando PostgreSQL en 127.0.0.1:{self.pg_port}...")
        result = subprocess.run(
            [
                str(self._pg("pg_ctl")),
                "-D",
                str(self.data_dir),
                "-l",
                str(self.pg_log),
                "-o",
                f"-p {self.pg_port} -c listen_addresses=127.0.0.1",
                "-w",
                "start",
            ],
            stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            timeout=180,
            creationflags=NO_WINDOW,
        )
        if result.returncode != 0:
            raise RuntimeError(
                f"PostgreSQL no arrancó. Revisa el log: {self.pg_log}"
            )
        self.started_here = True

    def stop_db(self) -> None:
        if not self.db_running():
            return
        print("Deteniendo PostgreSQL...")
        result = run([self._pg("pg_ctl"), "-D", self.data_dir, "stop", "-m", "fast", "-w"])
        if result.returncode != 0:
            print((result.stderr or result.stdout or "").strip())

    def _database_exists(self) -> bool:
        result = self._psql(
            [
                "-d",
                "postgres",
                "-tAc",
                f"SELECT 1 FROM pg_database WHERE datname = '{DB_NAME}'",
            ]
        )
        check(result, "consulta de base de datos")
        return result.stdout.strip() == "1"

    def _schema_exists(self) -> bool:
        result = self._psql(
            [
                "-d",
                DB_NAME,
                "-tAc",
                "SELECT 1 FROM information_schema.tables "
                "WHERE table_schema='public' AND table_name='materias'",
            ]
        )
        return result.returncode == 0 and result.stdout.strip() == "1"

    def _sync_schema_exists(self) -> bool:
        result = self._psql(
            [
                "-d",
                DB_NAME,
                "-tAc",
                "SELECT 1 FROM information_schema.tables "
                "WHERE table_schema='public' AND table_name='servidor_meta'",
            ]
        )
        return result.returncode == 0 and result.stdout.strip() == "1"

    def prepare_database(self) -> None:
        if self.reset and self._database_exists():
            print("Eliminando la base anterior (--reset)...")
            check(
                run(
                    [
                        self._pg("dropdb"),
                        "-h",
                        "127.0.0.1",
                        "-p",
                        self.pg_port,
                        "-U",
                        DB_USER,
                        "--if-exists",
                        DB_NAME,
                    ]
                ),
                "dropdb",
            )

        if not self._database_exists():
            print(f"Creando la base '{DB_NAME}'...")
            check(
                run(
                    [
                        self._pg("createdb"),
                        "-h",
                        "127.0.0.1",
                        "-p",
                        self.pg_port,
                        "-U",
                        DB_USER,
                        DB_NAME,
                    ]
                ),
                "createdb",
            )

        if self._schema_exists() and not self.reset:
            if not self._sync_schema_exists():
                sync_path = self.database_dir / "05_sync.sql"
                if sync_path.is_file():
                    print("Actualizando base existente con 05_sync.sql...")
                    check(
                        self._psql(
                            ["-d", DB_NAME, "-v", "ON_ERROR_STOP=1", "-f", str(sync_path)],
                            timeout=300,
                        ),
                        "carga de 05_sync.sql",
                    )
            print("La base ya tiene el esquema de Solzen.")
            return

        scripts = [
            "01_schema.sql",
            "04_triggers.sql",
            "05_sync.sql",
            "03_seed.sql",
            "02_views.sql",
        ]
        print("Aplicando esquema, triggers, seed y vistas...")
        for script in scripts:
            path = self.database_dir / script
            if not path.is_file():
                raise RuntimeError(f"Falta el script {path}")
            print(f"  - {script}")
            check(
                self._psql(
                    ["-d", DB_NAME, "-v", "ON_ERROR_STOP=1", "-f", str(path)],
                    timeout=600,
                ),
                f"carga de {script}",
            )

    def run(self) -> None:
        self.start_db()
        self.prepare_database()

        dsn = f"postgresql://{DB_USER}@127.0.0.1:{self.pg_port}/{DB_NAME}"
        os.environ["SOLZEN_DATABASE_URL"] = dsn
        sys.path.insert(0, str(BASE_DIR))

        from app.main import app  # noqa: PLC0415

        import uvicorn  # noqa: PLC0415

        print("")
        print("=" * 68)
        print(f" {APP_NAME} · Solzen")
        print("=" * 68)
        print(f" API local:   http://127.0.0.1:{self.api_port}")
        for ip in lan_ips():
            print(f" API LAN:     http://{ip}:{self.api_port}")
        print(f" Docs:        http://127.0.0.1:{self.api_port}/docs")
        if (BASE_DIR / "web" / "index.html").is_file():
            print(f" App web PC:  http://127.0.0.1:{self.api_port}/")
        print(f" PostgreSQL:  127.0.0.1:{self.pg_port}/{DB_NAME}")
        print("")
        print(" Para el teléfono con ADB:")
        print(f"   adb reverse tcp:{self.api_port} tcp:{self.api_port}")
        print(f"   URL en la app: http://127.0.0.1:{self.api_port}")
        print("")
        print(" Ctrl+C para detener el servidor y PostgreSQL.")
        print("=" * 68)
        print("")

        uvicorn.run(
            app,
            host=self.bind_host,
            port=self.api_port,
            log_level="info",
        )


def parse_args() -> argparse.Namespace:
    config = load_config()
    parser = argparse.ArgumentParser(description="Servidor portable de Solzen")
    parser.add_argument("--api-port", type=int, default=int(config["api_port"]))
    parser.add_argument("--pg-port", type=int, default=int(config["pg_port"]))
    parser.add_argument("--bind-host", default=str(config["bind_host"]))
    parser.add_argument(
        "--reset",
        action="store_true",
        default=bool(config.get("reset", False)),
        help="Elimina y recrea la base de datos.",
    )
    return parser.parse_args()


def main() -> None:
    args = parse_args()
    server = SolzenServer(
        api_port=args.api_port,
        pg_port=args.pg_port,
        bind_host=args.bind_host,
        reset=args.reset,
    )

    atexit.register(server.stop_db)

    def shutdown(_signum=None, _frame=None):
        server.stop_db()
        raise SystemExit(0)

    signal.signal(signal.SIGINT, shutdown)
    signal.signal(signal.SIGTERM, shutdown)

    try:
        server.run()
    except KeyboardInterrupt:
        pass
    finally:
        server.stop_db()


if __name__ == "__main__":
    main()
