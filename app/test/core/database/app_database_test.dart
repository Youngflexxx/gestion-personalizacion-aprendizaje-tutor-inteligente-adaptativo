import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tutor_adaptativo_sabd/core/database/app_database.dart';
import 'package:tutor_adaptativo_sabd/core/network/solzen_api.dart';
import 'package:tutor_adaptativo_sabd/core/sync/sync_pull_service.dart';
import 'package:tutor_adaptativo_sabd/features/subjects/data/subject_repository.dart';

Map<String, dynamic> _samplePullPayload({
  String instanciaId = '11111111-1111-1111-1111-111111111111',
  int version = 2,
  bool includeAttemptForLesson1 = false,
  List<int> materiasRemovidas = const [],
}) {
  return {
    'instancia_id': instanciaId,
    'protocolo_sync': 1,
    'hora_servidor': '2026-12-11T18:00:00+00:00',
    'perfil': {
      'id': 10,
      'rol_id': 1,
      'rol': 'ESTUDIANTE',
      'nombre_completo': 'Ana Prueba',
      'correo': 'ana@solzen.local',
      'activo': true,
    },
    'materias': materiasRemovidas.contains(1)
        ? <dynamic>[]
        : [
            {
              'id': 1,
              'docente_id': 2,
              'docente_nombre': 'Prof. Edwin',
              'nombre': 'SABD',
              'descripcion': 'Sistemas Administradores de BD',
              'codigo_acceso': 'SABD-2026-D2',
              'periodo_academico': '2026-1',
              'icono': 'storage',
              'color': '#5A5BD6',
              'activa': true,
              'version_contenido': version,
              'estudiantes_inscritos': 12,
              'dominio_promedio': 35.0,
              'estudiantes_activos_hoy': 3,
              'total_intentos': 50,
              'porcentaje_acierto': 80.0,
            },
          ],
    'materias_removidas': materiasRemovidas,
    'contenido': materiasRemovidas.contains(1)
        ? <String, dynamic>{}
        : {
            '1': {
              'version_contenido': version,
              'modulos': [
                {
                  'id': 100,
                  'materia_id': 1,
                  'titulo': 'Fundamentos de BD',
                  'descripcion': 'Conceptos base',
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
                  'resumen_teorico': 'Resumen 1',
                  'orden': 1,
                  'xp_recompensa': 20,
                  'activo': true,
                },
                {
                  'id': 201,
                  'modulo_id': 100,
                  'titulo': 'Lección 2',
                  'resumen_teorico': 'Resumen 2',
                  'orden': 2,
                  'xp_recompensa': 25,
                  'activo': true,
                },
              ],
              'ejercicios': [
                {
                  'id': 300,
                  'leccion_id': 200,
                  'tipo_ejercicio': 'MULTIPLE_CHOICE',
                  'nivel_dificultad': 1,
                  'enunciado': '¿Qué es un SGBD?',
                  'fragmento_codigo': null,
                  'tiempo_estimado_seg': 30,
                  'explicacion_pedagogica': 'Gestiona bases de datos.',
                  'activo': true,
                },
                {
                  'id': 301,
                  'leccion_id': 201,
                  'tipo_ejercicio': 'TRUE_FALSE',
                  'nivel_dificultad': 1,
                  'enunciado': 'PostgreSQL es relacional.',
                  'fragmento_codigo': null,
                  'tiempo_estimado_seg': 20,
                  'explicacion_pedagogica': 'Es un SGBD relacional.',
                  'activo': true,
                },
              ],
              'opciones': [
                {
                  'id': 400,
                  'ejercicio_id': 300,
                  'texto_opcion': 'Sistema gestor',
                  'es_correcta': true,
                  'orden_correcto': null,
                },
                {
                  'id': 401,
                  'ejercicio_id': 300,
                  'texto_opcion': 'Editor de texto',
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
    ],
    'estado': {
      'progreso': [
        {
          'usuario_id': 10,
          'modulo_id': 100,
          'nivel_dominio': 35.0,
          'dificultad_actual': 2,
          'racha_errores_consecutivos': 0,
          'estado': 'EN_PROGRESO',
        },
      ],
      'gamificacion': {
        'usuario_id': 10,
        'xp_total': 120,
        'nivel_actual': 2,
        'racha_dias_actual': 3,
        'mejor_racha_dias': 5,
        'ultima_fecha_practica': '2026-12-11',
      },
      'insignias': [
        {
          'insignia_id': 1,
          'fecha_obtencion': '2026-12-11T10:00:00+00:00',
        },
      ],
      'recompensas': <dynamic>[],
    },
    'intentos': includeAttemptForLesson1
        ? [
            {
              'id': 500,
              'uuid': 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
              'usuario_id': 10,
              'ejercicio_id': 300,
              'sesion_id': 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
              'contexto': 'LECCION',
              'es_correcto': true,
              'tiempo_respuesta_ms': 4500,
              'dificultad_al_momento': 1,
              'dominio_antes': 20.0,
              'dominio_despues': 27.0,
              'xp_ganado': 15,
              'origen': 'ONLINE',
              'fecha_intento': '2026-12-11T17:00:00+00:00',
            },
          ]
        : <dynamic>[],
    'nuevo_cursor': includeAttemptForLesson1 ? 500 : 0,
    'hay_mas_intentos': false,
  };
}

void main() {
  late AppDatabase db;
  late SubjectRepository subjectRepo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    final api = SolzenApi(baseUrl: 'http://127.0.0.1:9');
    subjectRepo = SubjectRepository(
      api: api,
      db: db,
      pullService: SyncPullService(api: api, db: db),
    );
  });

  tearDown(() async {
    await db.close();
  });

  test('applyPullResponse hidrata tablas, versiones y metadatos', () async {
    await db.applyPullResponse(_samplePullPayload());

    expect(
      await db.getMeta('instancia_id'),
      '11111111-1111-1111-1111-111111111111',
    );
    expect(await db.getLocalContentVersions(), {1: 2});
    expect(await db.getCursorIntentos(), 0);

    final options = await db.select(db.localOpciones).get();
    expect(options.length, 2);
    expect(options.where((o) => o.esCorrecta).length, 1);
  });

  test('readLocalSubjectContent calcula progreso y bloqueo secuencial', () async {
    // Sin intentos: lección 1 desbloqueada, lección 2 bloqueada
    await db.applyPullResponse(_samplePullPayload(includeAttemptForLesson1: false));
    final before = await subjectRepo.readLocalSubjectContent(
      db,
      1,
      usuarioId: 10,
    );
    expect(before, isNotNull);
    expect(before!.modulos.length, 1);
    expect(before.modulos.first.nivelDominio, 35.0);
    expect(before.modulos.first.lecciones[0].bloqueada, isFalse);
    expect(before.modulos.first.lecciones[0].completada, isFalse);
    expect(before.modulos.first.lecciones[1].bloqueada, isTrue);

    // Con intento correcto en ejercicio 300 -> lección 1 completada y lección 2 desbloqueada
    await db.applyPullResponse(_samplePullPayload(includeAttemptForLesson1: true));
    final after = await subjectRepo.readLocalSubjectContent(
      db,
      1,
      usuarioId: 10,
    );
    expect(after!.modulos.first.lecciones[0].completada, isTrue);
    expect(after.modulos.first.lecciones[1].bloqueada, isFalse);
    expect(await db.getCursorIntentos(), 500);
  });

  test('applyPullResponse purga materias_removidas en cascada', () async {
    await db.applyPullResponse(_samplePullPayload());
    expect((await db.select(db.localMaterias).get()).length, 1);
    expect((await db.select(db.localEjercicios).get()).length, 2);

    await db.applyPullResponse(_samplePullPayload(materiasRemovidas: [1]));
    expect(await db.select(db.localMaterias).get(), isEmpty);
    expect(await db.select(db.localModulos).get(), isEmpty);
    expect(await db.select(db.localLecciones).get(), isEmpty);
    expect(await db.select(db.localEjercicios).get(), isEmpty);
    expect(await db.select(db.localOpciones).get(), isEmpty);
  });

  test('clearAllData vacía toda la base local', () async {
    await db.applyPullResponse(_samplePullPayload(includeAttemptForLesson1: true));
    await db.clearAllData();

    expect(await db.select(db.localPerfiles).get(), isEmpty);
    expect(await db.select(db.localMaterias).get(), isEmpty);
    expect(await db.select(db.localIntentos).get(), isEmpty);
    expect(await db.getMeta('instancia_id'), isNull);
  });
}
