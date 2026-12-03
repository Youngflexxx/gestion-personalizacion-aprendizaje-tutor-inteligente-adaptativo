# Servidor local de Solzen

Servidor portable que levanta PostgreSQL y la API que consume la app Android.

```
Android APK  ---HTTP--->  FastAPI  ---psycopg--->  PostgreSQL 16
```

## Inicio rápido (desde el repo)

```powershell
python tools\server\run_server.py
```

La primera vez:

1. Extrae `vendor/pgsql16.zip` en `tools/server/pgsql/` (si existe).
2. Crea el data dir en `tools/server/data/`.
3. Crea la base `solzen`.
4. Aplica `01_schema.sql`, `04_triggers.sql`, `03_seed.sql` y `02_views.sql`.
5. Arranca la API en `http://127.0.0.1:8000`.

Si no tienes el ZIP, coloca los binarios en `tools/server/pgsql/bin` o instala
PostgreSQL y deja `pg_ctl` en el `PATH`.

## Con el teléfono

Con ADB wireless o USB:

```powershell
adb reverse tcp:8000 tcp:8000
```

En la app, la URL por defecto es `http://127.0.0.1:8000`. También puedes usar
la IP de la PC (`http://192.168.x.x:8000`) si ambos están en la misma red.

## Puertos

Edita `config.json` o usa argumentos:

```powershell
python tools\server\run_server.py --api-port 8001 --pg-port 55433
```

En la app, cambia el puerto desde **Configuración del servidor**.

## Reiniciar datos demo

```powershell
python tools\server\run_server.py --reset
```

Esto elimina la base `solzen` y vuelve a cargar el seed.

## Endpoints

- `GET /api/health`
- `GET /docs` (Swagger)
- `GET /api/perfiles`
- `GET /api/materias`
- `GET /api/materias/{id}/contenido?usuario_id=`
- `POST /api/intentos`
- `POST /api/sesiones/{id}/finalizar`
- `GET /api/estudiantes/{id}/analisis?materia_id=`
- `GET /api/estudiantes/{id}/repaso?materia_id=`
- `GET /api/materias/{id}/analitica?docente_id=`

## Pruebas

Las pruebas de integración levantan un PostgreSQL 16 temporal, aplican
`database/` y ejercitan la API y los triggers. No tocan la base de desarrollo.

```powershell
python -m pip install -r tools\server\requirements-dev.txt
cd tools\server
python -m pytest tests -q
```

También puedes usar `run_tests.ps1`. Si ya tienes una base de prueba preparada,
define `SOLZEN_TEST_DATABASE_URL` para reutilizarla.

## Empaquetado

El paquete combinado de la app (PC + Android) se genera desde la raíz:

```powershell
powershell -ExecutionPolicy Bypass -File tools\delivery\build_all.ps1
```

El resultado es `dist\SolzenDelta-v0.4.0.zip`.
