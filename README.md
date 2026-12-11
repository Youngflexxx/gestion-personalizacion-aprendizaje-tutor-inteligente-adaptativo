# Solzen — Tutor Inteligente de Micro-Aprendizaje Adaptativo

> Proyecto académico de la asignatura **Sistemas Administradores de Bases de Datos (SABD)**, UNEFA — Núcleo Falcón, Extensión Punto Fijo (sección `08S-2630-D2`).

Solzen es un tutor de micro-aprendizaje gamificado (estilo Duolingo) para SABD. Los docentes crean materias, módulos, lecciones y ejercicios; los estudiantes se unen con un código, aprenden a su ritmo y reciben repaso personalizado de lo que fallan.

- **Nombre comercial:** Solzen, de la unión de *Solarium* y *Zenith*: la idea de que el cielo también se puede alcanzar.
- **Versión actual:** `0.4.0` · etapa **Delta**.
- **Identificador interno:** `tutor_adaptativo_sabd`.
- **Frontend:** Flutter 3.x + Dart (Android APK; diseño responsive).
- **Diseño:** Material 3 sobrio, tipografía Fraunces + DM Sans, wordmark tipográfico y tema claro/oscuro.
- **Estado:** Riverpod · **Navegación:** GoRouter · **Arquitectura:** feature-first.
- **Backend local:** Python FastAPI + PostgreSQL 16 portable.
- **Documento vivo de la beta:** [`docs/plan_beta_solzen.md`](docs/plan_beta_solzen.md).

## Arquitectura

```text
Android APK (Flutter)
        │ HTTP/JSON
        ▼
Servidor Python local (FastAPI)
        │ psycopg
        ▼
PostgreSQL 16 portable
```

La app **no habla directo con PostgreSQL**: consume la API local. El servidor administra la base, los triggers adaptativos, el seed y las vistas analíticas. Todo funciona sin internet en una sola PC; el teléfono se conecta por `adb reverse` o por la red local.

## Inicio rápido

### 1. Servidor en la PC

```powershell
python tools\server\run_server.py
```

La primera vez extrae `tools/server/vendor/pgsql16.zip`, crea la base `solzen`, aplica esquema/triggers/seed/vistas y levanta la API en `http://127.0.0.1:8000`.

Si no tienes el ZIP de PostgreSQL, coloca los binarios en `tools/server/pgsql/bin` o instala PostgreSQL y deja `pg_ctl` en el `PATH`.

### 2. Teléfono

```powershell
adb reverse tcp:8000 tcp:8000
adb install -r app\build\app\outputs\flutter-apk\app-release.apk
```

La app usa `http://127.0.0.1:8000` por defecto, que con `adb reverse` apunta a la PC. También puedes configurar la IP de la PC desde **Servidor local**.

### 3. Primer uso

1. Crea un perfil con tu nombre y elige **Estudiante** o **Docente**.
2. Como estudiante, únete con el código **`SABD-2026-D2`**.
3. Como docente, crea tu materia o entra a una existente.

Hay una segunda materia demo: **`PROG-2026-I`** (Fundamentos de Programación).

## Paquete de entrega

El paquete oficial para probar es uno solo, combinado:

```text
dist/SolzenDelta-v0.4.0.zip
```

Incluye **PC web + Android** con el mismo servidor:

- `servidor/` con Python 3.13 embebido, API, PostgreSQL 16 portable y la app web.
- `Solzen-0.4.0.apk`.
- `run_solzen.bat` (menú PC/Android), `run_pc.bat`, `run_android.bat`.
- `LEEME.txt`.

**PC:** ejecuta `run_solzen.bat` y elige 1. Se abre `http://127.0.0.1:8000/`.

**Android:** conecta ADB y ejecuta `run_solzen.bat`, opción 2.

**Tamaño y checksum:** 351.973.741 bytes · SHA-256
`D0A6C8A418AC6B879B41E74FC2315F5ED596459D6188BBC5A745EFFB2E83BF30`.

## Contenido demo

- **SABD — Sistemas Administradores de Bases de Datos** (`SABD-2026-D2`):
  5 módulos, 11 lecciones y 55 ejercicios.
- **Fundamentos de Programación** (`PROG-2026-I`): 1 módulo, 2 lecciones y 10 ejercicios.
- Docentes demo: Prof. Edwin Flores y Prof. Ana Torres.
- Estudiantes demo: Carlos Pérez (avanzado), Ana Rodríguez (necesita repaso) y María González (desde cero).

## Funcionalidades de la beta

- Perfiles locales con nombre y rol; sin contraseñas.
- Materias con código de acceso, módulos, lecciones y ejercicios.
- 4 tipos de ejercicio: opción múltiple, verdadero/falso, completar SQL y ordenar consulta.
- Lección adaptativa con vidas, temporizador, XP, racha e insignias.
- Al perder una lección: resumen de fallos con respuesta correcta y explicación.
- Repaso inmediato de fallos y lección personalizada con preguntas recurrentes.
- Dashboard de fortalezas/debilidades por materia, módulo y lección.
- Panel docente con KPIs, radar de errores y semáforo de estudiantes.
- Configuración de servidor (host/puerto) desde la app.
- Persistencia real en PostgreSQL.

## Estructura del repositorio

```text
.
├── AGENTS.md                  # Especificación del proyecto
├── docs/
│   ├── plan_beta_solzen.md    # Plan, hallazgos y seguimiento de la beta
│   ├── modelo_base_datos_sabd.md
│   └── ...
├── database/
│   ├── 01_schema.sql          # Tablas, restricciones e índices
│   ├── 02_views.sql           # Vistas analíticas
│   ├── 03_seed.sql            # Seed generado (SABD + Programación)
│   ├── 04_triggers.sql        # Funciones y triggers
│   └── 05_sync.sql            # Migración idempotente Offline-First (uuid, versiones, outbox)
├── tools/
│   ├── content/               # Generador del seed curricular
│   └── server/                # API FastAPI + PostgreSQL portable
└── app/
    ├── lib/
    │   ├── core/              # Config, red, router, tema, widgets
    │   └── features/
    │       ├── auth/          # Perfiles y sesión
    │       ├── subjects/      # Materias, contenido y editor
    │       ├── learning/      # Sesiones, intentos y repaso
    │       ├── analytics/     # Progreso y panel docente
    │       └── settings/      # Servidor local
    └── test/
```

## Base de datos

El esquema v2 está normalizado en 3FN e incluye:

- `materias`, `materia_estudiantes`, `modulos`, `lecciones`, `ejercicios`, `opciones_ejercicio`.
- `intentos_ejercicio` con `sesion_id`, contexto `LECCION`/`REPASO` y trazabilidad de dominio.
- `progreso_modulo_usuario`, `gamificacion_usuario`, `insignias`, `usuario_insignias` y `recompensas_leccion`.
- Vistas `vw_kpi_materia`, `vw_deficiencias_por_materia`, `vw_semaforo_estudiantes` y `vw_progreso_leccion_usuario`.
- Triggers que calculan dominio, dificultad, errores consecutivos, XP, nivel, racha (`America/Caracas`) e insignias.
- Soporte **Offline-First** (`database/05_sync.sql`): `servidor_meta` (`instancia_id`), `sync_operaciones`, `version_contenido` en `materias`, y columnas `uuid`/`origen`/`recibido_en` en `intentos_ejercicio`. En Android/Desktop la app usa **Drift (SQLite)** con sincronización bidireccional mediante `POST /api/sync/pull` y `POST /api/sync/push`; en Web se mantiene modo solo-online.

El seed se regenera con:

```powershell
python tools\content\generate_seed.py
```

## Motor adaptativo

Fórmulas implementadas en `app/lib/features/adaptive_engine/domain/adaptive_calculator.dart` y en el trigger `fn_procesar_intento_adaptativo` de PostgreSQL:

| Caso | Ajuste del dominio M |
| --- | --- |
| Acierto rápido (t ≤ t_ref) | +(6 + d) |
| Acierto lento (t > t_ref) | +(3 + 0.5·d) |
| Error | −(8 − d) |

`M_nuevo = clamp(M + ΔM, 0, 100)`. Dificultad: M < 25 → 1; < 45 → 2; < 65 → 3; < 85 → 4; ≥ 85 → 5. Dos errores consecutivos bajan la dificultad y activan refuerzo. El repaso otorga 50% de XP.

## Pruebas

Flutter:

```powershell
cd app
flutter analyze
flutter test
```

Servidor (integración real con PostgreSQL temporal):

```powershell
python -m pip install -r tools\server\requirements-dev.txt
cd tools\server
python -m pytest tests -q
```

Las 13 pruebas levantan un clúster PostgreSQL 16 aislado con `database/`,
aplican los triggers y verifican API, dominio, XP, repaso, insignias, analítica
y restricciones de integridad. El servidor también expone `/docs` (Swagger) y
`/api/health` para pruebas manuales. Flutter mantiene 9 pruebas del cálculo
adaptativo.

## Documentación

- [`docs/plan_beta_solzen.md`](docs/plan_beta_solzen.md): plan, decisiones, hallazgos y seguimiento.
- [`docs/modelo_base_datos_sabd.md`](docs/modelo_base_datos_sabd.md): modelo relacional y defensa.
- [`tools/server/README.md`](tools/server/README.md): servidor portable y puertos.

## Limitaciones conocidas

- No hay autenticación real: los perfiles son locales y el control de rol es de prototipo.
- En Android/Desktop el flujo del estudiante (materias, lecciones, repaso y progreso) funciona **sin conexión** tras la hidratación inicial y sincroniza al reconectar con el servidor. Crear perfiles, unirse a materias y editar contenido docente requieren conexión.
- **Multi-dispositivo:** no se soporta el uso simultáneo del mismo estudiante en varios teléfonos offline; los intentos se ordenan por `fecha_intento` dentro de cada lote de sincronización.
- Si el servidor se reinicia con `--reset`, la app detecta el cambio de `instancia_id`, limpia el caché local y avisa al usuario si había respuestas pendientes descartadas.
- La analítica docente muestra métricas y ranking (con caché de solo lectura offline), pero las gráficas históricas quedan para una siguiente iteración.

## Licencia

Uso académico. Pendiente de definir por los autores.
