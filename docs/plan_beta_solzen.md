# Plan de la Beta — Solzen

> **Documento vivo.** Aquí se registran el plan, los hallazgos, las decisiones y el seguimiento de la beta.
> Última actualización: **2026-12-01**.
> Estado general: **Beta funcional con paquete de entrega generado; pendientes de pulido y pruebas automatizadas**.

---

## 1. Resumen ejecutivo

Solzen es un tutor de micro-aprendizaje adaptativo para la materia **Sistemas Administradores de Bases de Datos (SABD)**, con arquitectura modular para que cualquier docente cree materias, módulos, lecciones y ejercicios, y cualquier estudiante se inscriba por código y aprenda a su ritmo.

> **El nombre:** **Solzen** combina *Solarium* y *Zenith*. La idea es que el cielo también se puede alcanzar: cada micro-lección, cada repaso y cada acierto acerca al estudiante a su propio cenit.

La beta debe funcionar **sin internet**, en un entorno aislado, con:

- Un **servidor local portable** en la PC: PostgreSQL 16 + API Python + datos.
- Una **app Android (APK)** que consume la API.
- Perfiles locales de docente/estudiante, sin contraseñas.
- Repaso de fallos, fortalezas/debilidades y lección personalizada.
- Panel docente con editor de contenido y analítica.
- Interfaz moderna, responsive y animada.

---

## 2. Decisiones confirmadas

| # | Tema | Decisión |
| --- | --- | --- |
| 1 | Motor de datos | **PostgreSQL 16 local y portable**. La app no habla directo con la base; usa una API Python local. |
| 2 | Empaquetado | El repo lleva un **placeholder** para los binarios de PostgreSQL. La prueba se hace con un **ZIP de entrega portable** que incluye los binarios. |
| 3 | Repaso | Método elegido: **repaso inmediato guiado + lección personalizada**. Un acierto en repaso cuenta para el dominio y para completar la lección; el bonus se paga una sola vez. El repaso da **50% de XP**. |
| 4 | `FILL_SQL` | Se mantiene con **opciones** (chips) para evitar validación de texto libre. La opción correcta completa el espacio `___`. |
| 5 | Seguridad | Es un **prototipo local**: perfiles sin contraseña, control de rol y de propiedad en el servidor. No es seguridad de producción. |
| 6 | Plataforma | **Android APK**. El servidor corre en la PC y el teléfono se conecta por `adb reverse` o por la IP local. |
| 7 | Esquema | Se añade `materias` y `materia_estudiantes`; `modulos` pasa a pertenecer a una materia. |
| 8 | Contenido semilla | SABD completo (5 módulos) + una materia extra pequeña + 3 estudiantes con historial. |

---

## 3. Hallazgos del prototipo actual

### 3.1 Lo que ya existe

- Flutter 3.41.2 con Riverpod, GoRouter y Material 3.
- Selector de perfiles de prueba, ruta del Módulo 1, ejecución de lecciones y resumen.
- Motor adaptativo en Dart (`AdaptiveCalculator`) con pruebas.
- Gamificación básica (XP, racha, insignias).
- Esquema PostgreSQL de 12 tablas, vistas analíticas y seed de 15 ejercicios.
- Lanzador de escritorio que inicia PostgreSQL y sirve la app web.

### 3.2 Limitaciones detectadas

- **Todo está en memoria:** al cerrar la app se pierde el progreso. El repositorio `InMemoryLearningRepository` no persiste.
- **La app no usa PostgreSQL:** el lanzador arranca el SGBD, pero Flutter nunca lo consulta.
- **No hay rol docente:** el selector solo muestra estudiantes; no existe UI de creación de materias ni de contenido.
- **No hay materias:** los módulos son globales; no se pueden separar por docente o asignatura.
- **Solo está el Módulo 1:** 3 lecciones y 15 ejercicios.
- **No hay repaso:** al perder una lección solo se muestra un resumen; no se revisan los fallos.
- **No hay dashboard de progreso:** no existen fortalezas/debilidades ni lección personalizada.
- **No hay editor de ejercicios:** los 4 tipos están en el modelo, pero `ORDER_QUERY` no tiene interfaz y el contenido es fijo.
- **No hay analítica docente:** las vistas SQL existen, pero no se consumen.
- **PostgreSQL no está instalado en esta PC:** el lanzador actual no podría iniciar la base.
- **La configuración de Android se tuvo que ajustar** a AGP 8.11.1 / Kotlin 2.2.20 para el Flutter local.
- **El renombrado a Solzen ya está aplicado** en Android, iOS, Web y branding, pero está sin commit.

### 3.3 Lo que se conserva

- La identidad visual y el tema Material 3.
- El motor adaptativo y sus pruebas (se mantiene como referencia y se replica en PostgreSQL).
- La estructura feature-first y la separación dominio/datos/presentación.
- La experiencia Duolingo: ruta vertical, vidas, XP, racha, feedback inmediato.
- El lanzador de escritorio como base para el servidor portable.

---

## 4. Arquitectura objetivo

```
┌─────────────────────────────┐
│  Android APK (Flutter)      │
│  Riverpod · GoRouter        │
│  Config de servidor         │
└──────────────┬──────────────┘
               │ HTTP/JSON
               ▼
┌─────────────────────────────┐
│  Servidor Python (FastAPI)  │
│  Validación · Analítica     │
│  Config API/DB              │
└──────────────┬──────────────┘
               │ psycopg (localhost)
               ▼
┌─────────────────────────────┐
│  PostgreSQL 16 portable     │
│  Esquema 3FN · Views        │
│  Triggers · Seed            │
└─────────────────────────────┘
```

### 4.1 Por qué una API y no conexión directa

- El teléfono no debe conectarse directo a PostgreSQL: expondría la base y obligaría a manejar credenciales y SQL en el cliente.
- La API centraliza validaciones, transacciones y permisos.
- Los triggers y vistas de PostgreSQL siguen siendo el núcleo de la materia.
- El servidor puede correr en la misma PC y ser consumido por el teléfono.

### 4.2 Conexión del teléfono

| Modo | Uso | URL en la app |
| --- | --- | --- |
| `adb reverse` | Demo con cable/ADB wireless; no depende de la red Wi-Fi | `http://127.0.0.1:8000` |
| LAN | Teléfono y PC en la misma red | `http://IP_DE_LA_PC:8000` |
| Puerto alterno | Si 8000 está ocupado | Configurable en la app y en el servidor |

La app incluye una pantalla de **Configuración del servidor** con host, puerto, prueba de conexión y guardado en `SharedPreferences`.

---

## 5. Modelo de datos v2

### 5.1 Tablas

1. `roles`
2. `usuarios`
3. `materias`
4. `materia_estudiantes`
5. `modulos`
6. `lecciones`
7. `ejercicios`
8. `opciones_ejercicio`
9. `intentos_ejercicio`
10. `progreso_modulo_usuario`
11. `gamificacion_usuario`
12. `insignias`
13. `usuario_insignias`
14. `recompensas_leccion`

### 5.2 Cambios clave

- **`materias` reemplaza a `aulas`.** Una materia tiene docente dueño, nombre, descripción, código de acceso único, periodo, icono, color y estado.
- **`materia_estudiantes` reemplaza a `aula_estudiantes`.**
- **`modulos.materia_id`**: los módulos pertenecen a una materia; `orden` es único por materia.
- **`intentos_ejercicio`** añade:
  - `sesion_id UUID`: agrupa los intentos de una sesión.
  - `contexto`: `LECCION` o `REPASO`.
  - `dominio_antes`, `dominio_despues`: trazabilidad del motor.
- **`recompensas_leccion`**: garantiza que el bonus de una lección se pague una sola vez.
- **`lecciones.activo`**: borrado lógico.
- **`usuarios.password_hash`** pasa a ser opcional (perfiles locales sin contraseña).
- **`usuarios.correo`** se genera internamente para perfiles locales (ej. `perfil-uuid@solzen.local`).

### 5.3 Vistas

- `vw_kpi_materia`: inscritos, dominio promedio, activos hoy, intentos, acierto.
- `vw_deficiencias_por_materia`: módulos/lecciones con mayor error.
- `vw_semaforo_estudiantes`: rezago / en progreso / avanzado.
- `vw_progreso_leccion_usuario`: aciertos, errores y último intento por lección.

### 5.4 Triggers y funciones

- `trg_usuarios_inicializar`: crea gamificación para estudiantes.
- `trg_materias_validar_docente`: solo docentes/admin pueden ser dueños.
- `trg_materia_estudiantes_inicializar`: crea progreso para todos los módulos al inscribirse.
- `trg_opciones_validar`: una sola correcta en MC/TF/FILL; orden completo y único en ORDER.
- `trg_intentos_adaptativo`: calcula dominio, dificultad, errores, XP, nivel, racha y estado.
- `trg_progreso_actualizado_en`: sello temporal.
- `trg_gamificacion_insignias`: otorga `RACHA_3` al alcanzar 3 días.

### 5.5 Reglas del motor (idénticas en Dart y SQL)

- Acierto rápido (`t <= t_ref`): `ΔM = +(6 + d)`.
- Acierto lento: `ΔM = +(3 + 0.5·d)`.
- Error: `ΔM = -(8 - d)`.
- `M_nuevo = clamp(M + ΔM, 0, 100)`.
- Dificultad: `<25 → 1`, `<45 → 2`, `<65 → 3`, `<85 → 4`, `>=85 → 5`.
- Dos errores consecutivos: bajar dificultad 1 (mínimo 1) y activar refuerzo.
- XP por acierto: `10 + 2·d + (rápido ? 3 : 0)`.
- Nivel: `1 + floor(xp_total / 100)`.
- Racha: mismo día conserva; día siguiente suma 1; si se rompe, vuelve a 1.

---

## 6. Servidor local

### 6.1 Componentes

- `tools/server/run_server.py`: lanzador portable.
- `tools/server/app/`: API FastAPI.
- `tools/server/config.example.json`: puertos y host.
- `tools/server/vendor/`: placeholder para `pgsql16.zip`.
- `tools/server/requirements.txt`.
- `tools/server/build_server.bat`: PyInstaller.
- `tools/server/README.md`.

### 6.2 Arranque

1. Verifica si existe `pgsql/bin`; si no, extrae `vendor/pgsql16.zip`.
2. Si no existe el data dir, ejecuta `initdb`.
3. Inicia PostgreSQL en `127.0.0.1:55432` (configurable).
4. Crea la base `solzen` si no existe.
5. Aplica `01_schema.sql`, `04_triggers.sql`, `03_seed.sql`, `02_views.sql`.
6. Inicia FastAPI en `0.0.0.0:8000` (configurable).
7. Muestra la URL local, la IP LAN y el comando `adb reverse`.
8. Al cerrar, detiene PostgreSQL.

### 6.3 API

- `GET /api/health`
- Perfiles: `GET/POST /api/perfiles`, `GET /api/perfiles/{id}`.
- Materias: `GET/POST /api/materias`, `PUT /api/materias/{id}`, `POST /api/materias/unirse`.
- Contenido: CRUD de módulos, lecciones y ejercicios.
- Aprendizaje: `GET /api/lecciones/{id}/sesion`, `POST /api/intentos`, `POST /api/sesiones/{id}/finalizar`.
- Estudiante: `GET /api/estudiantes/{id}/analisis`, `GET /api/estudiantes/{id}/repaso`.
- Docente: `GET /api/materias/{id}/analitica`.
- Documentación interactiva: `/docs`.

### 6.4 Empaquetado portable

- El repo incluye `tools/server/vendor/README.md` y un `.gitkeep`.
- El ZIP de entrega incluye `pgsql/` completo (Windows x64) y el servidor listo.
- El ZIP no requiere instalar PostgreSQL, Python ni Docker.
- La base y el servidor se detienen al cerrar el lanzador.

---

## 7. App Flutter

### 7.1 Estructura de features

- `auth`: perfiles locales, selección, cambio de perfil.
- `subjects`: materias, inscripción, contenido del docente.
- `learning`: lecciones, intentos, repaso.
- `analytics`: progreso del estudiante y panel docente.
- `settings`: configuración del servidor, tema, acerca de.
- `core`: API client, router, tema, widgets, configuración.

### 7.2 Pantallas del estudiante

- **Bienvenida:** nombre, rol, conexión al servidor.
- **Mis materias:** materias inscritas, unirse por código, estadísticas.
- **Materia:** módulos con progreso y lecciones.
- **Lección:** ejercicio animado, vidas, temporizador, feedback.
- **Resumen:** resultado, estadísticas, preguntas falladas y botón “Repasar fallos”.
- **Progreso:** fortalezas, debilidades, dominio por módulo.
- **Repaso:** preguntas recurrentes y lección personalizada.
- **Perfil:** cambiar de usuario, servidor, tema.

### 7.3 Pantallas del docente

- **Mis materias:** crear y abrir materias.
- **Editor de materia:** módulos, lecciones y ejercicios.
- **Editor de ejercicio:** 4 tipos, dificultad, tiempo, explicación y opciones.
- **Analítica:** KPIs, radar de errores y semáforo.
- **Perfil:** cambio de rol, servidor, tema.

### 7.4 Navegación

- GoRouter con guardas por rol.
- `currentUserProvider` persistido en `SharedPreferences`.
- Redirecciones:
  - Sin perfil → bienvenida/perfiles.
  - Estudiante en ruta de docente → inicio de estudiante.
  - Docente en ruta de estudiante → inicio de docente.

### 7.5 Animaciones y diseño

- `flutter_animate` para entradas y tarjetas.
- `AnimatedSwitcher` para cambios de ejercicio.
- `AnimatedContainer` para selección de opciones.
- `TweenAnimationBuilder` para dominio/progreso.
- `Hero` para materia/lección.
- `confetti` al completar lección.
- `CustomTransitionPage` en GoRouter.
- `NavigationBar` en móvil y `NavigationRail` en pantallas anchas.

---

## 8. Reglas pedagógicas

### 8.1 Al perder una lección

- Se pierde al quedarse sin vidas o al terminar sin completar todos los ejercicios correctamente.
- El resumen muestra las preguntas falladas con:
  - enunciado,
  - tu respuesta,
  - respuesta correcta,
  - explicación pedagógica.
- Botón **“Repasar fallos”** inicia una sesión con esas preguntas.

### 8.2 Lección personalizada

- Hasta 7 ejercicios por sesión.
- Criterios:
  - 2 o más fallos, o
  - menos de 60% de acierto con 2 o más intentos,
  - y el último intento incorrecto.
- Orden: más fallos primero, luego el fallo más reciente.
- Si no hay pendientes, estado vacío con mensaje motivador.

### 8.3 Fortalezas y debilidades

- **Fortaleza:** lección con ≥80% de acierto y ≥3 intentos.
- **Debilidad:** lección con <60% de acierto o ≥2 fallos.
- Se muestran por materia, módulo y lección.

### 8.4 XP y finalización

- Los intentos de repaso dan **50% del XP**.
- Un acierto de repaso cuenta para el dominio y para completar la lección.
- El bonus de lección se paga una sola vez.
- La ruta indica “Completada” o “Completada con repaso”.

### 8.5 FILL_SQL y ORDER_QUERY

- `FILL_SQL`: se elige la opción que completa el `___`; la UI muestra el fragmento con la opción elegida.
- `ORDER_QUERY`: se ordenan bloques; la validación compara `orden_correcto`.
- `TRUE_FALSE`: dos opciones, una correcta.
- `MULTIPLE_CHOICE`: 2–5 opciones, una correcta.

---

## 9. Datos semilla

### 9.1 Materias

- **SABD — Sistemas Administradores de Bases de Datos** (`SABD-2026-D2`), 5 módulos:
  1. Fundamentos de BD y SGBD.
  2. Modelo Entidad-Relación.
  3. Normalización Relacional.
  4. SQL Esencial.
  5. Consultas Avanzadas e Integridad.
- **Fundamentos de Programación** (`PROG-2026-I`), 1 módulo, para demostrar multi-materia.

### 9.2 Usuarios

- Docente demo: `Prof. Edwin Flores`.
- Docente 2: `Prof. Ana Torres` (materia extra).
- Estudiantes:
  - `María González`: desde cero.
  - `Carlos Pérez`: avanzado, con fallos en normalización.
  - `Ana Rodríguez`: necesita repaso en SQL/JOIN.
- Inscripciones a SABD; un estudiante en Programación.

### 9.3 Intentos

- Historial de 2 semanas.
- Respuestas rápidas y lentas.
- Errores recurrentes deliberados en:
  - 3FN,
  - JOIN,
  - GROUP BY/HAVING.
- Esto alimenta el dashboard y la analítica desde el primer arranque.

---

## 10. Fases y seguimiento

### Fase 0 — Infraestructura portable

- [x] Documento de plan creado.
- [x] Esquema v2 (`01_schema.sql`).
- [x] Triggers (`04_triggers.sql`).
- [x] Vistas (`02_views.sql`).
- [x] Seed SABD + extra (`03_seed.sql`).
- [x] Servidor Python FastAPI.
- [x] Lanzador portable PostgreSQL.
- [x] Config API/DB y healthcheck.
- [x] Placeholder de binarios en el repo.
- [x] ZIP de entrega portable.
- [x] App: configuración de servidor + prueba de conexión.

### Fase 1 — Identidad y materias

- [x] Perfiles locales (crear, listar, cambiar).
- [x] Onboarding con nombre y rol.
- [x] Crear materia con código único.
- [x] Unirse por código.
- [x] Mis materias (estudiante).
- [x] Mis materias (docente).
- [x] Guardia de rutas por rol.

### Fase 2 — Editor docente

- [x] CRUD de módulos.
- [x] CRUD de lecciones.
- [x] CRUD de ejercicios.
- [x] Editor de opciones.
- [x] Editor `ORDER_QUERY`.
- [ ] Vista previa.
- [x] Validaciones.

### Fase 3 — Aprendizaje y repaso

- [x] Sesión de lección contra API.
- [x] Registro de intentos y trigger adaptativo.
- [x] Resumen con fallos.
- [x] Repaso inmediato.
- [x] Dashboard de fortalezas/debilidades.
- [x] Lección personalizada.
- [x] Persistencia de progreso/XP/rachas.
- [x] Reordenamiento adaptativo de la cola de ejercicios.

### Fase 4 — Analítica y pulido

- [x] Panel docente con KPIs.
- [x] Radar de errores.
- [x] Semáforo de estudiantes.
- [x] Animaciones básicas (transiciones, feedback, confeti).
- [x] Icono (estrella emergiendo del horizonte); wordmark pendiente.
- [x] APK release.
- [x] Script de demo.
- [ ] Pruebas Flutter y Python (Flutter OK; falta pytest del servidor).
- [ ] Documentación final.

---

## 11. Pruebas y criterios de aceptación

### 11.1 Pruebas

- Flutter:
  - unitarias de modelos, API client, repaso y analítica;
  - widget tests de onboarding, materias, lección fallida, repaso y editor;
  - `flutter analyze` sin errores.
- Python:
  - healthcheck, perfiles, materias, inscripción, CRUD, intentos, finalización, repaso y analítica;
  - pruebas de triggers: clamp, dos errores, XP, racha y completitud.
- SQL:
  - seed sin errores;
  - vistas devuelven datos coherentes;
  - triggers actualizan intentos y progreso.

### 11.2 Criterios de aceptación

- [x] El servidor arranca en una PC sin PostgreSQL instalado.
- [x] La app conecta por `127.0.0.1:8000` con `adb reverse` o por IP LAN.
- [x] Se puede crear un perfil con el nombre del usuario.
- [x] El docente crea materia/módulo/lección/ejercicio (API validada).
- [x] El estudiante se inscribe por código.
- [x] Se pierde una lección y aparece el repaso de fallos.
- [x] El progreso muestra fortalezas/debilidades (API validada).
- [x] La lección personalizada usa preguntas falladas recurrentemente.
- [x] El panel docente muestra KPIs, errores y semáforo (API validada).
- [x] Los datos persisten al reiniciar servidor y app.
- [x] El APK instala y corre en el S22.

---

## 12. Demo

### 12.1 Paquete de entrega

- **Paquete único:** `dist/SolzenDelta.zip` (≈335 MB, 350.958.236 bytes) con **PC web + Android**. Incluye `servidor/` (Python 3.13 embebido, API, PostgreSQL portable y web), `Solzen-0.3.0.apk`, `run_solzen.bat`, `run_pc.bat`, `run_android.bat` y `LEEME.txt`.
- **PC:** `run_solzen.bat` → opción 1 → `http://127.0.0.1:8000/`.
- **Android:** `run_solzen.bat` → opción 2 → `adb reverse` + instalación del APK.
- **Validación:** el paquete arrancó con `/api/health` OK (14 tablas); la app web se verificó en Edge a 1440 px y el APK 0.3.0 se instaló en el S22.
- **Icono:** estrella dorada de cuatro puntas emergiendo sobre el horizonte curvo, con atmósfera turquesa y haz hacia el cenit.

### 12.2 Demo manual

1. En la PC:
   ```powershell
   python tools\server\run_server.py
   ```
   o ejecutar `SolzenServer.exe`.
2. Conectar el teléfono:
   ```powershell
   adb reverse tcp:8000 tcp:8000
   ```
3. Instalar el APK:
   ```powershell
   adb install -r app\build\app\outputs\flutter-apk\app-release.apk
   ```
4. Abrir Solzen; si el servidor no responde, ir a **Configuración del servidor**.
5. Crear perfil con tu nombre, elegir **Estudiante**, unirse con `SABD-2026-D2`.
6. Perder una lección, revisar fallos, ir a **Progreso** y abrir la lección personalizada.
7. Cambiar a **Docente**, abrir **Analítica** y revisar KPIs/errores/semáforo.

---

## 13. Riesgos y pendientes

| Riesgo | Mitigación |
| --- | --- |
| PostgreSQL portable pesa ~100–300 MB | ZIP de entrega separado; placeholder en el repo. |
| Firewall de Windows bloquea el puerto | `adb reverse` como opción principal; documentar regla de firewall. |
| Teléfono y PC sin red común | `adb reverse` por ADB wireless. |
| Scope grande | Fases con entregables probables; priorizar flujo alumno. |
| Diferencias entre Dart y SQL | Pruebas de triggers y comparación de fórmulas. |
| Pérdida de datos | Data dir persistente + opción de backup/export. |
| Seguridad local | Prototipo; documentar que no es producción. |

---

## 14. Hallazgos de implementación

### 15.1 Incidencias resueltas

- **`pg_ctl start` se quedaba colgado** al capturar stdout/stderr: el proceso hijo heredaba los pipes. Se redirigió a `DEVNULL`.
- **Vista `vw_progreso_leccion_usuario`** usaba `m.materia_id` sobre el alias de `materias`; se corrigió a `m.id AS materia_id`.
- **Finalizar sesión** consultaba `ma.titulo`; la tabla `materias` usa `nombre`.
- **Filtro de perfiles** `(%s IS NULL OR ...)` fallaba por tipo indeterminado; se agregó `::text`.
- **Validación de opciones** era diferida al commit y el cliente recibía 200 antes del error; ahora se ejecuta `fn_validar_opciones_de_ejercicio` dentro del endpoint.
- **Dominio mostrado al estudiante** era el promedio del aula; ahora la API devuelve el dominio personal para consultas con `estudiante_id`.
- **Orden de ejercicios** solo era ascendente; ahora se ordena por cercanía a la dificultad objetivo y la cola se reordena tras cada intento.

### 15.2 Pendientes detectados

- Validar el ejecutable `SolzenServer.exe` del ZIP de entrega en un puerto alterno y con un data dir limpio.
- Probar el ZIP completo con `run_demo.ps1` en un entorno limpio.
- Probar visualmente en el teléfono la pestaña **Progreso** y el panel docente completo.
- Generar icono/wordmark de Solzen.
- Agregar pruebas automatizadas del `SessionController`, API client y endpoints Python.
- Limpiar el código legacy en memoria que ya no usa el router.
- Documentar el checksum del ZIP de entrega.

---

## 15. Bitácora

### 2026-12-01

- Se leyeron los PDFs del proyecto y de la base de datos.
- Se auditó el prototipo actual; se detectó que es 100% en memoria y sin rol docente.
- Se definió la arquitectura: Android + FastAPI + PostgreSQL portable.
- Se confirmaron las decisiones de repaso, empaquetado y seguridad.
- Se creó este documento vivo.
- Se implementó el esquema v2, triggers, vistas y seed generado por `tools/content/generate_seed.py`.
- Se implementó el servidor portable (`run_server.py`) con PostgreSQL 16.9 y FastAPI.
- Se probó el flujo completo en el S22: crear perfil, unirse a SABD, responder lección, resumen con fallos y repaso.
- Se validaron por API: perfiles, materias, contenido docente, intentos, triggers, finalización, repaso y analítica.
- Pendiente inmediato: ZIP portable + APK final tras el reset de datos.
- **Nombre:** Solzen = *Solarium* + *Zenith*; se documenta la metáfora “el cielo también se puede alcanzar”.
- **Tagline:** “Aprende, refuerza y avanza” reemplaza a “Aprende SQL jugando” en la bienvenida.
- **Entrega:** `dist/SolzenDelta-PC.zip` (PC web + servidor Python + PostgreSQL) y `dist/SolzenDelta-Android.zip` (APK 0.3.0 + servidor portable).
- **Tagline:** “Aprende, refuerza y avanza” en la bienvenida; badge DELTA y APK 0.3.0 instalado en el S22.
- **Guardado:** se corrigió una carrera de commit en intentos/finalización. El último intento ya no se pierde y el resumen muestra todas las respuestas.
- **Repaso:** una sola pregunta fallada ya entra al repaso y al análisis del estudiante; no hay que esperar a terminarla.
- **Interfaz:** formularios docentes en bottom sheets amplios, selector de materia sin desbordes y tips del tutor en inicio, lección, progreso y resumen.
- **PC:** layout ancho con `NavigationRail`, app web servida por FastAPI y lanzador `run_pc.bat`.
- **Tagline final:** “Aprende, refuerza y avanza”.
- **Nombre:** Solzen = *Solarium* + *Zenith*; se documenta la metáfora “el cielo también se puede alcanzar”.

### 2026-12-02 — Versión 0.4.0

- **Rediseño de interfaz:** se abandonó el estilo de gradientes y sombras fuertes por Material 3 sobrio, superficies tonales, bordes finos y jerarquía tipográfica.
- **Tipografía:** Fraunces para títulos y DM Sans para interfaz, empaquetadas en `app/assets/fonts` (funciona sin internet).
- **Wordmark:** nuevo `SolzenWordmark` tipográfico en splash, bienvenida, inicio y barra lateral.
- **Delta:** se retiró el badge de la bienvenida. La etapa solo aparece en «Acerca de Solzen» con la versión actual.
- **Iconografía:** se redujeron iconos decorativos; se conservan los funcionales y la estrella del tutor.
- **Textos:** se acortaron instrucciones redundantes y se reescribieron en tono más natural.
- **Vista previa docente:** el editor de ejercicios muestra en vivo el enunciado, SQL, opciones y explicación tal como los verá el estudiante.
- **Animaciones:** transiciones de página suaves, progreso animado, feedback con tamaño animado, XP del resumen con conteo y entrada del splash.
- **Analítica:** KPIs tipográficos, ranking de fallos y semáforo filtrable por categoría.
- **Limpieza legacy:** se eliminaron repositorio en memoria, controladores, entidades y pantallas que el router ya no usaba. Quedan 9 pruebas Flutter del cálculo adaptativo.
- **Pruebas del servidor:** 13 pruebas de integración con PostgreSQL temporal, API, triggers, dominio, XP, repaso, insignias y analítica (`tools/server/tests`).
- **Versión:** app `0.4.0+4`, servidor `0.4.0-delta`.
- **Entrega:** `dist/SolzenDelta-v0.4.0.zip` con `Solzen-0.4.0.apk`.

- **Validación del paquete:** `SolzenDelta-v0.4.0.zip` (351.973.741 bytes, 1.684 entradas). SHA-256: `D0A6C8A418AC6B879B41E74FC2315F5ED596459D6188BBC5A745EFFB2E83BF30`.
- **Runtime embebido:** FastAPI 0.165, psycopg 3.3, PostgreSQL 16.9; sin `data/` ni `pgsql/` extraídos en el ZIP (se crean en el primer arranque).
