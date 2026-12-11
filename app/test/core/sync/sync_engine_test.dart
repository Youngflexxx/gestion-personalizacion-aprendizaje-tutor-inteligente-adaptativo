import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tutor_adaptativo_sabd/core/database/app_database.dart';
import 'package:tutor_adaptativo_sabd/core/network/solzen_api.dart';
import 'package:tutor_adaptativo_sabd/core/sync/sync_engine.dart';
import 'package:tutor_adaptativo_sabd/core/sync/sync_pull_service.dart';
import 'package:tutor_adaptativo_sabd/features/learning/data/learning_repository.dart';

Map<String, dynamic> _basePull({String instanciaId = 'inst-1'}) => {
      'instancia_id': instanciaId,
      'protocolo_sync': 1,
      'hora_servidor': '2026-12-11T18:00:00+00:00',
      'perfil': {
        'id': 10,
        'rol_id': 1,
        'rol': 'ESTUDIANTE',
        'nombre_completo': 'Ana Sync',
        'correo': 'ana@solzen.local',
        'activo': true,
      },
      'materias': [
        {
          'id': 1,
          'docente_id': 2,
          'docente_nombre': 'Prof',
          'nombre': 'SABD',
          'descripcion': '',
          'codigo_acceso': 'SABD-1',
          'periodo_academico': '',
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
              'titulo': 'Mod 1',
              'descripcion': '',
              'orden': 1,
              'icono': 'layers',
              'activo': true,
            },
          ],
          'lecciones': [
            {
              'id': 200,
              'modulo_id': 100,
              'titulo': 'Lec 1',
              'resumen_teorico': null,
              'orden': 1,
              'xp_recompensa': 20,
              'activo': true,
            },
          ],
          'ejercicios': [
            {
              'id': 300,
              'leccion_id': 200,
              'tipo_ejercicio': 'TRUE_FALSE',
              'nivel_dificultad': 1,
              'enunciado': 'SQL es declarativo.',
              'fragmento_codigo': null,
              'tiempo_estimado_seg': 20,
              'explicacion_pedagogica': 'Correcto.',
              'activo': true,
            },
          ],
          'opciones': [
            {
              'id': 400,
              'ejercicio_id': 300,
              'texto_opcion': 'Verdadero',
              'es_correcta': true,
              'orden_correcto': null,
            },
            {
              'id': 401,
              'ejercicio_id': 300,
              'texto_opcion': 'Falso',
              'es_correcta': false,
              'orden_correcto': null,
            },
          ],
        },
      },
      'catalogo_insignias': <dynamic>[],
      'estado': {
        'progreso': <dynamic>[],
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

void main() {
  late AppDatabase db;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    await db.applyPullResponse(_basePull(instanciaId: 'inst-1'));
  });

  tearDown(() async {
    await db.close();
  });

  test('offline -> online vacía outbox y marca intentos SINCRONIZADO', () async {
    var serverOnline = false;
    final pushedOpIds = <String>[];

    final mockClient = MockClient((request) async {
      if (!serverOnline) {
        throw http.ClientException('Sin red');
      }
      if (request.url.path == '/api/health') {
        return http.Response(
          jsonEncode({
            'status': 'ok',
            'db': 'ok',
            'instancia_id': 'inst-1',
            'protocolo_sync': 1,
            'hora_servidor': '2026-12-11T18:05:00+00:00',
          }),
          200,
        );
      }
      if (request.url.path == '/api/sync/push') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final ops = body['ops'] as List<dynamic>;
        final resultados = <Map<String, dynamic>>[];
        for (final raw in ops) {
          final op = raw as Map<String, dynamic>;
          final opId = op['op_id'] as String;
          pushedOpIds.add(opId);
          resultados.add({
            'op_id': opId,
            'estado': 'APLICADA',
            'servidor_id': 900 + pushedOpIds.length,
          });
        }
        return http.Response(
          jsonEncode({'instancia_id': 'inst-1', 'resultados': resultados}),
          200,
        );
      }
      if (request.url.path == '/api/sync/pull') {
        return http.Response(
          jsonEncode(_basePull(instanciaId: 'inst-1')),
          200,
        );
      }
      return http.Response('Not found', 404);
    });

    final api = SolzenApi(baseUrl: 'http://127.0.0.1:8000', client: mockClient);
    final repo = LearningRepository(api: api, db: db);
    final engine = SyncEngine(
      api: api,
      db: db,
      pullService: SyncPullService(api: api, db: db),
      getUserId: () => 10,
      enableTimers: false,
    );

    // Registrar intento sin conexión
    await repo.recordAttempt(
      usuarioId: 10,
      ejercicioId: 300,
      sesionId: 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
      tiempoRespuestaMs: 3000,
      contexto: 'LECCION',
      opcionId: 400,
    );

    expect(await engine.syncNow(), isFalse);
    expect(engine.state.status, SyncStatus.offline);
    expect(engine.state.pendingCount, 1);

    // El servidor vuelve a estar arriba
    serverOnline = true;
    expect(await engine.syncNow(), isTrue);
    expect(engine.state.status, SyncStatus.online);
    expect(engine.state.pendingCount, 0);
    expect(pushedOpIds.length, 1);

    final outbox = await db.select(db.localOutbox).get();
    expect(outbox, isEmpty);
    final intentos = await db.select(db.localIntentos).get();
    expect(intentos.single.syncStatus, 'SINCRONIZADO');
    expect(intentos.single.servidorId, 901);

    engine.dispose();
  });

  test('instancia_id cambiada (--reset) limpia caché y avisa descartados (Q6)', () async {
    final mockClient = MockClient((request) async {
      if (request.url.path == '/api/health') {
        return http.Response(
          jsonEncode({
            'status': 'ok',
            'db': 'ok',
            'instancia_id': 'inst-2-nueva',
            'protocolo_sync': 1,
          }),
          200,
        );
      }
      if (request.url.path == '/api/sync/pull') {
        return http.Response(
          jsonEncode(_basePull(instanciaId: 'inst-2-nueva')),
          200,
        );
      }
      return http.Response('Not found', 404);
    });

    final api = SolzenApi(baseUrl: 'http://127.0.0.1:8000', client: mockClient);
    final repo = LearningRepository(api: api, db: db);
    await repo.recordAttempt(
      usuarioId: 10,
      ejercicioId: 300,
      sesionId: 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
      tiempoRespuestaMs: 3000,
      contexto: 'LECCION',
      opcionId: 400,
    );

    final engine = SyncEngine(
      api: api,
      db: db,
      pullService: SyncPullService(api: api, db: db),
      getUserId: () => 10,
      enableTimers: false,
    );

    expect(await engine.syncNow(), isTrue);
    expect(engine.state.notice, contains('descartaron 1'));
    expect(await db.getMeta('instancia_id'), 'inst-2-nueva');
    expect(await db.select(db.localOutbox).get(), isEmpty);

    engine.dispose();
  });

  test('protocolo_sync incompatible entra en estado incompatible sin borrar datos', () async {
    final mockClient = MockClient((request) async {
      if (request.url.path == '/api/health') {
        return http.Response(
          jsonEncode({
            'status': 'ok',
            'db': 'ok',
            'instancia_id': 'inst-1',
            'protocolo_sync': 99,
          }),
          200,
        );
      }
      return http.Response('Not found', 404);
    });

    final api = SolzenApi(baseUrl: 'http://127.0.0.1:8000', client: mockClient);
    final engine = SyncEngine(
      api: api,
      db: db,
      pullService: SyncPullService(api: api, db: db),
      getUserId: () => 10,
      enableTimers: false,
    );

    expect(await engine.syncNow(), isFalse);
    expect(engine.state.status, SyncStatus.incompatible);
    expect((await db.select(db.localMaterias).get()).length, 1);

    engine.dispose();
  });

  test('single-flight impide ejecuciones simultáneas', () async {
    var healthCalls = 0;
    final completer = Completer<void>();

    final mockClient = MockClient((request) async {
      if (request.url.path == '/api/health') {
        healthCalls++;
        await completer.future;
        return http.Response(
          jsonEncode({
            'status': 'ok',
            'db': 'ok',
            'instancia_id': 'inst-1',
            'protocolo_sync': 1,
          }),
          200,
        );
      }
      return http.Response(jsonEncode(_basePull(instanciaId: 'inst-1')), 200);
    });

    final api = SolzenApi(baseUrl: 'http://127.0.0.1:8000', client: mockClient);
    final engine = SyncEngine(
      api: api,
      db: db,
      pullService: SyncPullService(api: api, db: db),
      getUserId: () => 10,
      enableTimers: false,
    );

    final f1 = engine.syncNow();
    final f2 = engine.syncNow();
    completer.complete();

    expect(await f1, isTrue);
    expect(await f2, isFalse);
    expect(healthCalls, 1);

    engine.dispose();
  });
}
