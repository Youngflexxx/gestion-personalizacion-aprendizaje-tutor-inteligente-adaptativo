import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tutor_adaptativo_sabd/core/database/app_database.dart';
import 'package:tutor_adaptativo_sabd/core/network/solzen_api.dart';
import 'package:tutor_adaptativo_sabd/features/learning/data/learning_repository.dart';

Map<String, dynamic> _seedPull() {
  return {
    'instancia_id': '11111111-1111-1111-1111-111111111111',
    'protocolo_sync': 1,
    'hora_servidor': '2026-12-11T18:00:00+00:00',
    'perfil': {
      'id': 10,
      'rol_id': 1,
      'rol': 'ESTUDIANTE',
      'nombre_completo': 'Carlos Offline',
      'correo': 'carlos@solzen.local',
      'activo': true,
    },
    'materias': [
      {
        'id': 1,
        'docente_id': 2,
        'docente_nombre': 'Prof. Edwin',
        'nombre': 'SABD',
        'descripcion': 'BD',
        'codigo_acceso': 'SABD-2026-D2',
        'periodo_academico': '2026-1',
        'icono': 'storage',
        'color': '#5A5BD6',
        'activa': true,
        'version_contenido': 1,
      },
    ],
    'materias_removidas': <int>[],
    'contenido': {
      '1': {
        'version_contenido': 1,
        'modulos': [
          {
            'id': 100,
            'materia_id': 1,
            'titulo': 'Fundamentos',
            'descripcion': 'Base',
            'orden': 1,
            'icono': 'layers',
            'activo': true,
          },
        ],
        'lecciones': [
          {
            'id': 200,
            'modulo_id': 100,
            'titulo': 'Lección 1',
            'resumen_teorico': 'Teoría',
            'orden': 1,
            'xp_recompensa': 20,
            'activo': true,
          },
        ],
        'ejercicios': [
          {
            'id': 300,
            'leccion_id': 200,
            'tipo_ejercicio': 'MULTIPLE_CHOICE',
            'nivel_dificultad': 1,
            'enunciado': '¿Qué es PK?',
            'fragmento_codigo': null,
            'tiempo_estimado_seg': 30,
            'explicacion_pedagogica': 'Clave primaria.',
            'activo': true,
          },
        ],
        'opciones': [
          {
            'id': 400,
            'ejercicio_id': 300,
            'texto_opcion': 'Clave primaria',
            'es_correcta': true,
            'orden_correcto': null,
          },
          {
            'id': 401,
            'ejercicio_id': 300,
            'texto_opcion': 'Clave foránea',
            'es_correcta': false,
            'orden_correcto': null,
          },
        ],
      },
    },
    'catalogo_insignias': [
      {
        'id': 1,
        'codigo': 'PRIMER_PASO',
        'nombre': 'Primer paso',
        'descripcion': 'Primera lección completada',
        'icono': 'military_tech',
      },
      {
        'id': 2,
        'codigo': 'EXPLORADOR_BD',
        'nombre': 'Explorador BD',
        'descripcion': 'Módulo completado',
        'icono': 'explore',
      },
    ],
    'estado': {
      'progreso': [
        {
          'usuario_id': 10,
          'modulo_id': 100,
          'nivel_dominio': 20.0,
          'dificultad_actual': 1,
          'racha_errores_consecutivos': 0,
          'estado': 'EN_PROGRESO',
        },
      ],
      'gamificacion': {
        'usuario_id': 10,
        'xp_total': 0,
        'nivel_actual': 1,
        'racha_dias_actual': 0,
        'mejor_racha_dias': 0,
        'ultima_fecha_practica': null,
      },
      'insignias': <dynamic>[],
      'recompensas': <dynamic>[],
    },
    'intentos': <dynamic>[],
    'nuevo_cursor': 0,
    'hay_mas_intentos': false,
  };
}

void main() {
  late AppDatabase db;
  late LearningRepository repo;
  var writeCallbacks = 0;

  setUp(() async {
    writeCallbacks = 0;
    db = AppDatabase(NativeDatabase.memory());
    await db.applyPullResponse(_seedPull());
    repo = LearningRepository(
      api: SolzenApi(baseUrl: 'http://127.0.0.1:9'), // sin servidor
      db: db,
      onLocalWrite: () => writeCallbacks++,
    );
  });

  tearDown(() async {
    await db.close();
  });

  test('flujo offline completo: fallo -> entra a repaso -> acierto -> completa y encola outbox', () async {
    final sesion = await repo.getLessonSession(200, 10);
    expect(sesion.ejercicios.length, 1);

    // 1. Fallar el ejercicio -> entra a repaso y baja dominio (20 - (8-1) = 13)
    final rFail = await repo.recordAttempt(
      usuarioId: 10,
      ejercicioId: 300,
      sesionId: 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
      tiempoRespuestaMs: 4000,
      contexto: 'LECCION',
      opcionId: 401,
      nowUtc: DateTime.utc(2026, 12, 11, 15, 0),
    );
    expect(rFail.esCorrecto, isFalse);
    expect(rFail.decision.dominioActual, 13.0);

    final reviewBefore = await repo.getStudentReview(
      estudianteId: 10,
      materiaId: 1,
    );
    expect(reviewBefore.ejercicios.length, 1);

    // 2. Acertar rápido -> sube dominio (13 + (6+1) = 20), gana 15 XP (10 + 2 + 3)
    final rOk = await repo.recordAttempt(
      usuarioId: 10,
      ejercicioId: 300,
      sesionId: 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
      tiempoRespuestaMs: 4000,
      contexto: 'LECCION',
      opcionId: 400,
      nowUtc: DateTime.utc(2026, 12, 11, 15, 1),
    );
    expect(rOk.esCorrecto, isTrue);
    expect(rOk.decision.dominioActual, 20.0);
    expect(rOk.decision.xpGanado, 15);

    // 3. Finalizar sesión -> otorga bonus de 20 XP + insignias PRIMER_PASO y EXPLORADOR_BD
    final resumen = await repo.finalizeLessonSession(
      sesionId: 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
      usuarioId: 10,
      leccionId: 200,
      vidasRestantes: 2,
    );
    expect(resumen.leccionCompletada, isTrue);
    expect(resumen.xpBonus, 20);
    expect(resumen.xpTotal, 35);
    expect(resumen.gamificacion.xpTotal, 35);
    expect(
      resumen.nuevasInsignias.map((b) => b.codigo).toSet(),
      containsAll(['PRIMER_PASO', 'EXPLORADOR_BD']),
    );

    // 4. Outbox contiene 2 INTENTO + 1 FINALIZAR_SESION en orden FIFO
    final outbox = await db.select(db.localOutbox).get();
    expect(outbox.length, 3);
    expect(outbox.map((o) => o.tipo).toList(), [
      'INTENTO',
      'INTENTO',
      'FINALIZAR_SESION',
    ]);
    expect(writeCallbacks, 3);

    // 5. Al acertar el último intento, sale de repaso
    final reviewAfter = await repo.getStudentReview(
      estudianteId: 10,
      materiaId: 1,
    );
    expect(reviewAfter.ejercicios, isEmpty);

    // 6. Análisis local refleja los 2 intentos
    final analysis = await repo.getStudentAnalysis(
      estudianteId: 10,
      materiaId: 1,
    );
    expect(analysis.repasoPendiente, 0);
    expect(analysis.debilidades.length, 1);
  });
}
