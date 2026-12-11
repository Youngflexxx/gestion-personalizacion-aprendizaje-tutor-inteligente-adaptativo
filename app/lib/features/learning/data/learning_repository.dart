import 'dart:convert';
import 'dart:math' as math;

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_providers.dart';
import '../../../core/network/api_providers.dart';
import '../../../core/network/solzen_api.dart';
import '../../../core/sync/sync_engine.dart';
import '../../adaptive_engine/domain/adaptive_calculator.dart';
import '../../analytics/domain/analisis.dart';
import '../domain/gamification_calculator.dart';
import '../domain/sesion.dart';

/// Repositorio Offline-First de aprendizaje:
/// - En Android/Desktop (`db != null`): lee y escribe primero en Drift y encola
///   en `local_outbox` para sincronización posterior.
/// - En Web (`db == null`): delega directamente a `SolzenApi`.
class LearningRepository {
  LearningRepository({
    required SolzenApi api,
    required AppDatabase? db,
    this.onLocalWrite,
    math.Random? random,
  })  : _api = api,
        _db = db,
        _rng = random ?? math.Random();

  final SolzenApi _api;
  final AppDatabase? _db;
  final VoidCallback? onLocalWrite;
  final math.Random _rng;
  static const _uuid = Uuid();

  // -------------------------------------------------------------------------
  // Sesión de lección
  // -------------------------------------------------------------------------
  Future<SesionLeccion> getLessonSession(int leccionId, int usuarioId) async {
    final db = _db;
    if (db == null) {
      return _api.sesion(leccionId, usuarioId);
    }

    final lec = await (db.select(db.localLecciones)
          ..where((t) => t.id.equals(leccionId) & t.activo.equals(true)))
        .getSingleOrNull();
    if (lec == null) {
      return _api.sesion(leccionId, usuarioId);
    }

    final mod = await (db.select(db.localModulos)
          ..where((t) => t.id.equals(lec.moduloId)))
        .getSingleOrNull();
    final mat = mod == null
        ? null
        : await (db.select(db.localMaterias)
              ..where((t) => t.id.equals(mod.materiaId)))
            .getSingleOrNull();

    final prog = await (db.select(db.localProgresoModulo)
          ..where(
            (t) =>
                t.usuarioId.equals(usuarioId) &
                t.moduloId.equals(lec.moduloId),
          ))
        .getSingleOrNull();

    final targetDiff = prog?.dificultadActual ?? 1;
    final mastery = prog?.nivelDominio ?? AdaptiveCalculator.initialMastery;
    final refuerzo = (prog?.rachaErrores ?? 0) >=
        AdaptiveCalculator.reinforcementThreshold;

    final ejRows = await (db.select(db.localEjercicios)
          ..where((t) => t.leccionId.equals(leccionId) & t.activo.equals(true)))
        .get();
    ejRows.sort((a, b) {
      final da = (a.nivelDificultad - targetDiff).abs();
      final dbDist = (b.nivelDificultad - targetDiff).abs();
      if (da != dbDist) return da.compareTo(dbDist);
      if (a.nivelDificultad != b.nivelDificultad) {
        return a.nivelDificultad.compareTo(b.nivelDificultad);
      }
      return a.id.compareTo(b.id);
    });

    final ejercicios = <EjercicioSesion>[];
    for (final ej in ejRows) {
      ejercicios.add(await _buildEjercicioSesion(db, ej));
    }

    return SesionLeccion(
      leccion: LeccionSesion(
        id: lec.id,
        moduloId: lec.moduloId,
        titulo: lec.titulo,
        resumenTeorico: lec.resumenTeorico,
        orden: lec.orden,
        xpRecompensa: lec.xpRecompensa,
      ),
      materiaId: mat?.id ?? mod?.materiaId ?? 0,
      materiaNombre: mat?.nombre ?? '',
      moduloId: lec.moduloId,
      dominioActual: mastery,
      dificultadObjetivo: targetDiff,
      refuerzo: refuerzo,
      ejercicios: ejercicios,
    );
  }

  // -------------------------------------------------------------------------
  // Registrar intento (transacción atómica local + outbox)
  // -------------------------------------------------------------------------
  Future<ResultadoIntento> recordAttempt({
    required int usuarioId,
    required int ejercicioId,
    required String sesionId,
    required int tiempoRespuestaMs,
    required String contexto,
    int? opcionId,
    List<int>? ordenOpciones,
    DateTime? nowUtc,
  }) async {
    final db = _db;
    if (db == null) {
      return _api.registrarIntento(
        usuarioId: usuarioId,
        ejercicioId: ejercicioId,
        sesionId: sesionId,
        tiempoRespuestaMs: tiempoRespuestaMs,
        contexto: contexto,
        opcionId: opcionId,
        ordenOpciones: ordenOpciones,
      );
    }

    final ej = await (db.select(db.localEjercicios)
          ..where((t) => t.id.equals(ejercicioId)))
        .getSingleOrNull();
    if (ej == null) {
      // Fallback a red si el ejercicio no está en caché local.
      return _api.registrarIntento(
        usuarioId: usuarioId,
        ejercicioId: ejercicioId,
        sesionId: sesionId,
        tiempoRespuestaMs: tiempoRespuestaMs,
        contexto: contexto,
        opcionId: opcionId,
        ordenOpciones: ordenOpciones,
      );
    }

    final lec = await (db.select(db.localLecciones)
          ..where((t) => t.id.equals(ej.leccionId)))
        .getSingle();
    final optRows = await (db.select(db.localOpciones)
          ..where((t) => t.ejercicioId.equals(ejercicioId))
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();

    final bool isCorrect;
    final String correctAnswerText;
    if (ej.tipoEjercicio == 'ORDER_QUERY') {
      final ordered = List<LocalOpcione>.of(optRows)
        ..sort((a, b) => (a.ordenCorrecto ?? 0).compareTo(b.ordenCorrecto ?? 0));
      final correctIds = ordered.map((o) => o.id).toList(growable: false);
      isCorrect = ordenOpciones != null &&
          ordenOpciones.length == correctIds.length &&
          List<int>.generate(correctIds.length, (i) => i)
              .every((i) => ordenOpciones[i] == correctIds[i]);
      correctAnswerText = ordered.map((o) => o.textoOpcion).join(' → ');
    } else {
      final selected = optRows.where((o) => o.id == opcionId).firstOrNull;
      isCorrect = selected?.esCorrecta ?? false;
      final correctOpt = optRows.where((o) => o.esCorrecta).firstOrNull;
      correctAnswerText = correctOpt?.textoOpcion ?? '';
    }

    final attemptTime = (nowUtc ?? DateTime.now()).toUtc();
    final attemptUuid = _uuid.v4();
    final expectedMs = ej.tiempoEstimadoSeg * 1000;

    late AdaptiveDecision adaptive;
    late GamificationUpdate gamUpdate;
    late String estadoModulo;

    await db.transaction(() async {
      final prog = await (db.select(db.localProgresoModulo)
            ..where(
              (t) =>
                  t.usuarioId.equals(usuarioId) &
                  t.moduloId.equals(lec.moduloId),
            ))
          .getSingleOrNull();

      adaptive = AdaptiveCalculator.evaluateAnswer(
        currentMastery: prog?.nivelDominio ?? AdaptiveCalculator.initialMastery,
        isCorrect: isCorrect,
        difficulty: ej.nivelDificultad,
        responseTimeMs: tiempoRespuestaMs,
        expectedTimeMs: expectedMs,
        previousConsecutiveErrors: prog?.rachaErrores ?? 0,
      );
      estadoModulo =
          adaptive.newMastery >= 85 ? 'DOMINADO' : 'EN_PROGRESO';

      final gam = await (db.select(db.localGamificacion)
            ..where((t) => t.usuarioId.equals(usuarioId)))
          .getSingleOrNull();

      gamUpdate = GamificationCalculator.evaluateAttempt(
        currentXpTotal: gam?.xpTotal ?? 0,
        currentStreak: gam?.rachaDiasActual ?? 0,
        bestStreak: gam?.mejorRachaDias ?? 0,
        lastPracticeDate: gam?.ultimaFechaPractica,
        isCorrect: isCorrect,
        difficulty: ej.nivelDificultad,
        responseTimeMs: tiempoRespuestaMs,
        expectedTimeMs: expectedMs,
        contexto: contexto,
        attemptUtc: attemptTime,
      );

      // 1. Insertar intento pendiente
      await db.into(db.localIntentos).insert(
            LocalIntentosCompanion.insert(
              uuid: attemptUuid,
              usuarioId: usuarioId,
              ejercicioId: ejercicioId,
              sesionId: sesionId,
              contexto: Value(contexto),
              opcionId: Value(opcionId),
              ordenOpcionesJson: Value(
                ordenOpciones == null ? null : jsonEncode(ordenOpciones),
              ),
              esCorrecto: isCorrect,
              tiempoRespuestaMs: tiempoRespuestaMs,
              dificultadAlMomento: ej.nivelDificultad,
              dominioAntes: Value(adaptive.previousMastery),
              dominioDespues: Value(adaptive.newMastery),
              xpGanado: Value(gamUpdate.xpGanado),
              fechaIntentoUtc: attemptTime.toIso8601String(),
              syncStatus: const Value('PENDIENTE'),
            ),
          );

      // 2. Actualizar progreso del módulo (proyección local)
      await db.into(db.localProgresoModulo).insertOnConflictUpdate(
            LocalProgresoModuloCompanion.insert(
              usuarioId: usuarioId,
              moduloId: lec.moduloId,
              nivelDominio: Value(adaptive.newMastery),
              dificultadActual: Value(adaptive.targetDifficulty),
              rachaErrores: Value(adaptive.newConsecutiveErrors),
              estado: Value(estadoModulo),
              origen: const Value('LOCAL'),
            ),
          );

      // 3. Actualizar gamificación (proyección local)
      await db.into(db.localGamificacion).insertOnConflictUpdate(
            LocalGamificacionCompanion.insert(
              usuarioId: Value(usuarioId),
              xpTotal: Value(gamUpdate.xpTotal),
              nivelActual: Value(gamUpdate.nivelActual),
              rachaDiasActual: Value(gamUpdate.rachaDiasActual),
              mejorRachaDias: Value(gamUpdate.mejorRachaDias),
              ultimaFechaPractica: Value(gamUpdate.ultimaFechaPractica),
              origen: const Value('LOCAL'),
            ),
          );

      // 4. Insignia automática RACHA_3
      if (gamUpdate.rachaDiasActual >= 3) {
        await _grantLocalBadge(db, usuarioId, 'RACHA_3', attemptTime);
      }

      // 5. Encolar en outbox
      await db.into(db.localOutbox).insert(
            LocalOutboxCompanion.insert(
              opId: attemptUuid,
              usuarioId: usuarioId,
              tipo: 'INTENTO',
              payloadJson: jsonEncode({
                'uuid': attemptUuid,
                'ejercicio_id': ejercicioId,
                'sesion_id': sesionId,
                'contexto': contexto,
                'tiempo_respuesta_ms': tiempoRespuestaMs,
                'opcion_id': opcionId,
                'orden_opciones': ordenOpciones,
                'fecha_intento_utc': attemptTime.toIso8601String(),
              }),
              creadoEnUtc: attemptTime.toIso8601String(),
            ),
          );
    });

    onLocalWrite?.call();

    return ResultadoIntento(
      esCorrecto: isCorrect,
      explicacion: ej.explicacionPedagogica,
      respuestaCorrecta: correctAnswerText,
      decision: DecisionAdaptativa(
        deltaDominio: adaptive.masteryDelta,
        dominioActual: adaptive.newMastery,
        dificultadObjetivo: adaptive.targetDifficulty,
        erroresConsecutivos: adaptive.newConsecutiveErrors,
        refuerzo: adaptive.needsReinforcement,
        xpGanado: gamUpdate.xpGanado,
      ),
      progreso: ProgresoResumen(
        nivelDominio: adaptive.newMastery,
        dificultadActual: adaptive.targetDifficulty,
        rachaErroresConsecutivos: adaptive.newConsecutiveErrors,
        estado: estadoModulo,
      ),
      gamificacion: GamificacionResumen(
        xpTotal: gamUpdate.xpTotal,
        nivelActual: gamUpdate.nivelActual,
        rachaDiasActual: gamUpdate.rachaDiasActual,
        mejorRachaDias: gamUpdate.mejorRachaDias,
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Finalizar sesión de lección (local + outbox)
  // -------------------------------------------------------------------------
  Future<ResumenSesion> finalizeLessonSession({
    required String sesionId,
    required int usuarioId,
    required int leccionId,
    required int vidasRestantes,
  }) async {
    final db = _db;
    if (db == null) {
      return _api.finalizarSesion(
        sesionId: sesionId,
        usuarioId: usuarioId,
        leccionId: leccionId,
        contexto: 'LECCION',
        vidasRestantes: vidasRestantes,
      );
    }

    final lec = await (db.select(db.localLecciones)
          ..where((t) => t.id.equals(leccionId)))
        .getSingleOrNull();
    if (lec == null) {
      return _api.finalizarSesion(
        sesionId: sesionId,
        usuarioId: usuarioId,
        leccionId: leccionId,
        contexto: 'LECCION',
        vidasRestantes: vidasRestantes,
      );
    }

    final mod = await (db.select(db.localModulos)
          ..where((t) => t.id.equals(lec.moduloId)))
        .getSingle();
    final mat = await (db.select(db.localMaterias)
          ..where((t) => t.id.equals(mod.materiaId)))
        .getSingle();

    final sessionAttempts = await (db.select(db.localIntentos)
          ..where(
            (t) =>
                t.sesionId.equals(sesionId) & t.usuarioId.equals(usuarioId),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.fechaIntentoUtc)]))
        .get();

    final activeExercises = await (db.select(db.localEjercicios)
          ..where((t) => t.leccionId.equals(leccionId) & t.activo.equals(true)))
        .get();
    final allCorrectUserAttempts = await (db.select(db.localIntentos)
          ..where(
            (t) => t.usuarioId.equals(usuarioId) & t.esCorrecto.equals(true),
          ))
        .get();
    final correctIds = allCorrectUserAttempts.map((a) => a.ejercicioId).toSet();
    final completed = activeExercises.isNotEmpty &&
        activeExercises.every((e) => correctIds.contains(e.id));

    final xpSession =
        sessionAttempts.fold<int>(0, (sum, a) => sum + a.xpGanado);
    var xpBonus = 0;
    final newBadges = <InsigniaResumen>[];
    final nowUtc = DateTime.now().toUtc();

    await db.transaction(() async {
      if (completed) {
        final existingReward = await (db.select(db.localRecompensasLeccion)
              ..where(
                (t) =>
                    t.usuarioId.equals(usuarioId) &
                    t.leccionId.equals(leccionId),
              ))
            .getSingleOrNull();
        if (existingReward == null) {
          xpBonus = lec.xpRecompensa;
          await db.into(db.localRecompensasLeccion).insert(
                LocalRecompensasLeccionCompanion.insert(
                  usuarioId: usuarioId,
                  leccionId: leccionId,
                  xpBonus: xpBonus,
                  otorgadoEn: nowUtc.toIso8601String(),
                  origen: const Value('LOCAL'),
                ),
              );
          final gam = await (db.select(db.localGamificacion)
                ..where((t) => t.usuarioId.equals(usuarioId)))
              .getSingleOrNull();
          final nextXp = (gam?.xpTotal ?? 0) + xpBonus;
          await db.into(db.localGamificacion).insertOnConflictUpdate(
                LocalGamificacionCompanion.insert(
                  usuarioId: Value(usuarioId),
                  xpTotal: Value(nextXp),
                  nivelActual: Value(GamificationCalculator.levelForXp(nextXp)),
                  rachaDiasActual: Value(gam?.rachaDiasActual ?? 0),
                  mejorRachaDias: Value(gam?.mejorRachaDias ?? 0),
                  ultimaFechaPractica: Value(gam?.ultimaFechaPractica),
                  origen: const Value('LOCAL'),
                ),
              );
        }

        final rewards = await (db.select(db.localRecompensasLeccion)
              ..where((t) => t.usuarioId.equals(usuarioId)))
            .get();
        if (rewards.length == 1) {
          final b = await _grantLocalBadge(db, usuarioId, 'PRIMER_PASO', nowUtc);
          if (b != null) newBadges.add(b);
        }

        final moduleLessons = await (db.select(db.localLecciones)
              ..where((t) => t.moduloId.equals(mod.id) & t.activo.equals(true)))
            .get();
        final rewardedLessonIds = rewards.map((r) => r.leccionId).toSet();
        if (moduleLessons.isNotEmpty &&
            moduleLessons.every((l) => rewardedLessonIds.contains(l.id))) {
          final b1 =
              await _grantLocalBadge(db, usuarioId, 'EXPLORADOR_BD', nowUtc);
          if (b1 != null) newBadges.add(b1);
          if (mod.titulo.startsWith('SQL')) {
            final b2 =
                await _grantLocalBadge(db, usuarioId, 'MAESTRO_SQL', nowUtc);
            if (b2 != null) newBadges.add(b2);
          }
        }
      }

      // Encolar FINALIZAR_SESION en outbox
      await db.into(db.localOutbox).insert(
            LocalOutboxCompanion.insert(
              opId: _uuid.v4(),
              usuarioId: usuarioId,
              tipo: 'FINALIZAR_SESION',
              payloadJson: jsonEncode({
                'sesion_id': sesionId,
                'leccion_id': leccionId,
                'vidas_restantes': vidasRestantes,
              }),
              creadoEnUtc: nowUtc.toIso8601String(),
            ),
          );
    });

    onLocalWrite?.call();

    final prog = await (db.select(db.localProgresoModulo)
          ..where(
            (t) => t.usuarioId.equals(usuarioId) & t.moduloId.equals(mod.id),
          ))
        .getSingleOrNull();
    final gam = await (db.select(db.localGamificacion)
          ..where((t) => t.usuarioId.equals(usuarioId)))
        .getSingleOrNull();

    final intentosResumen = await _buildIntentoResumenList(db, sessionAttempts);

    return ResumenSesion(
      sesionId: sesionId,
      usuarioId: usuarioId,
      leccion: LeccionSesion(
        id: lec.id,
        moduloId: lec.moduloId,
        titulo: lec.titulo,
        resumenTeorico: lec.resumenTeorico,
        orden: lec.orden,
        xpRecompensa: lec.xpRecompensa,
      ),
      materiaId: mat.id,
      materiaNombre: mat.nombre,
      leccionCompletada: completed,
      xpSesion: xpSession,
      xpBonus: xpBonus,
      xpTotal: xpSession + xpBonus,
      respuestasTotales: sessionAttempts.length,
      respuestasCorrectas:
          sessionAttempts.where((a) => a.esCorrecto).length,
      dominioAntes: sessionAttempts.isEmpty
          ? (prog?.nivelDominio ?? 20)
          : sessionAttempts.first.dominioAntes,
      dominioDespues: sessionAttempts.isEmpty
          ? (prog?.nivelDominio ?? 20)
          : sessionAttempts.last.dominioDespues,
      dificultadAntes: sessionAttempts.isEmpty
          ? (prog?.dificultadActual ?? 1)
          : sessionAttempts.first.dificultadAlMomento,
      dificultadDespues: prog?.dificultadActual ?? 1,
      vidasRestantes: vidasRestantes,
      intentos: intentosResumen,
      nuevasInsignias: newBadges,
      gamificacion: GamificacionResumen(
        xpTotal: gam?.xpTotal ?? 0,
        nivelActual: gam?.nivelActual ?? 1,
        rachaDiasActual: gam?.rachaDiasActual ?? 0,
        mejorRachaDias: gam?.mejorRachaDias ?? 0,
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Finalizar repaso (local + outbox)
  // -------------------------------------------------------------------------
  Future<ResumenSesion> finalizeReviewSession({
    required String sesionId,
    required int usuarioId,
    required int materiaId,
    required String materiaNombre,
    required int vidasRestantes,
  }) async {
    final db = _db;
    if (db == null) {
      return _api.finalizarRepaso(
        sesionId: sesionId,
        usuarioId: usuarioId,
        vidasRestantes: vidasRestantes,
      );
    }

    final sessionAttempts = await (db.select(db.localIntentos)
          ..where(
            (t) =>
                t.sesionId.equals(sesionId) & t.usuarioId.equals(usuarioId),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.fechaIntentoUtc)]))
        .get();

    final nowUtc = DateTime.now().toUtc();
    await db.into(db.localOutbox).insert(
          LocalOutboxCompanion.insert(
            opId: _uuid.v4(),
            usuarioId: usuarioId,
            tipo: 'FINALIZAR_REPASO',
            payloadJson: jsonEncode({
              'sesion_id': sesionId,
              'vidas_restantes': vidasRestantes,
            }),
            creadoEnUtc: nowUtc.toIso8601String(),
          ),
        );

    onLocalWrite?.call();

    final gam = await (db.select(db.localGamificacion)
          ..where((t) => t.usuarioId.equals(usuarioId)))
        .getSingleOrNull();
    final xpSession =
        sessionAttempts.fold<int>(0, (sum, a) => sum + a.xpGanado);
    final intentosResumen = await _buildIntentoResumenList(db, sessionAttempts);

    return ResumenSesion(
      sesionId: sesionId,
      usuarioId: usuarioId,
      leccion: null,
      materiaId: materiaId,
      materiaNombre: materiaNombre,
      leccionCompletada: false,
      xpSesion: xpSession,
      xpBonus: 0,
      xpTotal: xpSession,
      respuestasTotales: sessionAttempts.length,
      respuestasCorrectas:
          sessionAttempts.where((a) => a.esCorrecto).length,
      dominioAntes:
          sessionAttempts.isEmpty ? 20 : sessionAttempts.first.dominioAntes,
      dominioDespues:
          sessionAttempts.isEmpty ? 20 : sessionAttempts.last.dominioDespues,
      dificultadAntes: sessionAttempts.isEmpty
          ? 1
          : sessionAttempts.first.dificultadAlMomento,
      dificultadDespues: sessionAttempts.isEmpty
          ? 1
          : sessionAttempts.last.dificultadAlMomento,
      vidasRestantes: vidasRestantes,
      intentos: intentosResumen,
      nuevasInsignias: const [],
      gamificacion: GamificacionResumen(
        xpTotal: gam?.xpTotal ?? 0,
        nivelActual: gam?.nivelActual ?? 1,
        rachaDiasActual: gam?.rachaDiasActual ?? 0,
        mejorRachaDias: gam?.mejorRachaDias ?? 0,
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Repaso personalizado local (espejo de GET /estudiantes/{id}/repaso)
  // -------------------------------------------------------------------------
  Future<RepasoEstudiante> getStudentReview({
    required int estudianteId,
    required int materiaId,
    int limit = 7,
  }) async {
    final db = _db;
    if (db == null) {
      return _api.repaso(
        estudianteId: estudianteId,
        materiaId: materiaId,
        limit: limit,
      );
    }

    final mat = await (db.select(db.localMaterias)
          ..where((t) => t.id.equals(materiaId)))
        .getSingleOrNull();
    if (mat == null) {
      return _api.repaso(
        estudianteId: estudianteId,
        materiaId: materiaId,
        limit: limit,
      );
    }

    final stats = await _computeExerciseStatsForSubject(
      db,
      estudianteId,
      materiaId,
    );
    final candidates = stats.values
        .where(
          (s) => s.exercise.activo && !s.ultimoCorrecto && s.errores >= 1,
        )
        .toList()
      ..sort((a, b) {
        if (b.errores != a.errores) return b.errores.compareTo(a.errores);
        if (b.totalIntentos != a.totalIntentos) {
          return b.totalIntentos.compareTo(a.totalIntentos);
        }
        return a.exercise.id.compareTo(b.exercise.id);
      });

    final ejercicios = <EjercicioSesion>[];
    for (final item in candidates.take(limit)) {
      ejercicios.add(
        await _buildEjercicioSesion(
          db,
          item.exercise,
          errores: item.errores,
          totalIntentos: item.totalIntentos,
        ),
      );
    }

    return RepasoEstudiante(
      materiaId: materiaId,
      materiaNombre: mat.nombre,
      titulo: 'Repaso personalizado',
      ejercicios: ejercicios,
    );
  }

  // -------------------------------------------------------------------------
  // Análisis local del estudiante (espejo de GET /estudiantes/{id}/analisis)
  // -------------------------------------------------------------------------
  Future<AnalisisEstudiante> getStudentAnalysis({
    required int estudianteId,
    required int materiaId,
  }) async {
    final db = _db;
    if (db == null) {
      return _api.analisis(estudianteId: estudianteId, materiaId: materiaId);
    }

    final mat = await (db.select(db.localMaterias)
          ..where((t) => t.id.equals(materiaId)))
        .getSingleOrNull();
    if (mat == null) {
      return _api.analisis(estudianteId: estudianteId, materiaId: materiaId);
    }

    final modRows = await (db.select(db.localModulos)
          ..where((t) => t.materiaId.equals(materiaId)))
        .get();
    final modById = {for (final m in modRows) m.id: m};
    final modIds = modById.keys.toList(growable: false);

    final lecRows = modIds.isEmpty
        ? const <LocalLeccione>[]
        : await (db.select(db.localLecciones)
              ..where((t) => t.moduloId.isIn(modIds)))
            .get();
    final lecById = {for (final l in lecRows) l.id: l};
    final lecIds = lecById.keys.toList(growable: false);

    final ejRows = lecIds.isEmpty
        ? const <LocalEjercicio>[]
        : await (db.select(db.localEjercicios)
              ..where((t) => t.leccionId.isIn(lecIds)))
            .get();
    final ejById = {for (final e in ejRows) e.id: e};
    final ejIds = ejById.keys.toList(growable: false);

    final attempts = ejIds.isEmpty
        ? const <LocalIntento>[]
        : await (db.select(db.localIntentos)
              ..where(
                (t) =>
                    t.usuarioId.equals(estudianteId) &
                    t.ejercicioId.isIn(ejIds),
              )
              ..orderBy([(t) => OrderingTerm.asc(t.fechaIntentoUtc)]))
            .get();

    // Agrupar intentos por lección (espejo de vw_progreso_leccion_usuario)
    final byLesson = <int, List<LocalIntento>>{};
    for (final a in attempts) {
      final ej = ejById[a.ejercicioId];
      if (ej == null) continue;
      byLesson.putIfAbsent(ej.leccionId, () => []).add(a);
    }

    final lessonStats = <LeccionAnalisis>[];
    for (final entry in byLesson.entries) {
      final lec = lecById[entry.key];
      if (lec == null) continue;
      final mod = modById[lec.moduloId];
      if (mod == null) continue;
      final list = entry.value;
      final total = list.length;
      final correctos = list.where((a) => a.esCorrecto).length;
      final errores = total - correctos;
      final pct = total == 0 ? 0.0 : (correctos / total) * 100.0;
      final ultimo = list.last;
      lessonStats.add(
        LeccionAnalisis(
          leccionId: lec.id,
          leccionTitulo: lec.titulo,
          moduloId: mod.id,
          moduloTitulo: mod.titulo,
          totalIntentos: total,
          correctos: correctos,
          errores: errores,
          porcentajeAcierto: double.parse(pct.toStringAsFixed(2)),
          ultimoIntento: ultimo.fechaIntentoUtc,
          ultimoEsCorrecto: ultimo.esCorrecto,
        ),
      );
    }
    lessonStats
        .sort((a, b) => b.porcentajeAcierto.compareTo(a.porcentajeAcierto));

    final fortalezas = lessonStats
        .where((r) => r.totalIntentos >= 3 && r.porcentajeAcierto >= 80)
        .take(5)
        .toList(growable: false);
    final debilidades = lessonStats
        .where(
          (r) =>
              r.totalIntentos >= 1 &&
              (r.porcentajeAcierto < 60 ||
                  r.errores >= 1 ||
                  !r.ultimoEsCorrecto),
        )
        .take(5)
        .toList(growable: false);

    final exerciseStats = await _computeExerciseStatsForSubject(
      db,
      estudianteId,
      materiaId,
    );
    final repasoPendiente = exerciseStats.values
        .where((s) => !s.ultimoCorrecto && s.errores >= 1)
        .length;

    final progRows = modIds.isEmpty
        ? const <LocalProgresoModuloData>[]
        : await (db.select(db.localProgresoModulo)
              ..where(
                (t) =>
                    t.usuarioId.equals(estudianteId) &
                    t.moduloId.isIn(modIds),
              ))
            .get();
    final dominioPromedio = progRows.isEmpty
        ? 0.0
        : progRows.map((p) => p.nivelDominio).reduce((a, b) => a + b) /
            progRows.length;

    return AnalisisEstudiante(
      estudianteId: estudianteId,
      materiaId: materiaId,
      dominioPromedio: dominioPromedio,
      fortalezas: fortalezas,
      debilidades: debilidades,
      repasoPendiente: repasoPendiente,
    );
  }

  // -------------------------------------------------------------------------
  // Helpers privados
  // -------------------------------------------------------------------------
  Future<EjercicioSesion> _buildEjercicioSesion(
    AppDatabase db,
    LocalEjercicio ej, {
    int? errores,
    int? totalIntentos,
  }) async {
    final optRows = await (db.select(db.localOpciones)
          ..where((t) => t.ejercicioId.equals(ej.id))
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
    final list = List<LocalOpcione>.of(optRows);
    if (ej.tipoEjercicio == 'TRUE_FALSE') {
      list.sort(
        (a, b) => (a.textoOpcion.toLowerCase().contains('verdader') ? 0 : 1)
            .compareTo(
          b.textoOpcion.toLowerCase().contains('verdader') ? 0 : 1,
        ),
      );
    } else {
      list.shuffle(_rng);
    }

    return EjercicioSesion(
      id: ej.id,
      leccionId: ej.leccionId,
      tipo: ej.tipoEjercicio,
      dificultad: ej.nivelDificultad,
      enunciado: ej.enunciado,
      fragmento: ej.fragmentoCodigo,
      tiempoEstimadoSeg: ej.tiempoEstimadoSeg,
      opciones: list
          .map((o) => OpcionSesion(id: o.id, texto: o.textoOpcion))
          .toList(growable: false),
      errores: errores,
      totalIntentos: totalIntentos,
    );
  }

  Future<InsigniaResumen?> _grantLocalBadge(
    AppDatabase db,
    int usuarioId,
    String codigo,
    DateTime nowUtc,
  ) async {
    final badge = await (db.select(db.localInsignias)
          ..where((t) => t.codigo.equals(codigo)))
        .getSingleOrNull();
    if (badge == null) return null;

    final existing = await (db.select(db.localUsuarioInsignias)
          ..where(
            (t) =>
                t.usuarioId.equals(usuarioId) &
                t.insigniaId.equals(badge.id),
          ))
        .getSingleOrNull();
    if (existing != null) return null;

    await db.into(db.localUsuarioInsignias).insert(
          LocalUsuarioInsigniasCompanion.insert(
            usuarioId: usuarioId,
            insigniaId: badge.id,
            fechaObtencion: nowUtc.toIso8601String(),
            origen: const Value('LOCAL'),
          ),
        );
    return InsigniaResumen(
      id: badge.id,
      codigo: badge.codigo,
      nombre: badge.nombre,
      descripcion: badge.descripcion,
      icono: badge.icono,
    );
  }

  Future<List<IntentoResumen>> _buildIntentoResumenList(
    AppDatabase db,
    List<LocalIntento> attempts,
  ) async {
    final result = <IntentoResumen>[];
    for (final a in attempts) {
      final ej = await (db.select(db.localEjercicios)
            ..where((t) => t.id.equals(a.ejercicioId)))
          .getSingleOrNull();
      final optRows = ej == null
          ? const <LocalOpcione>[]
          : await (db.select(db.localOpciones)
                ..where((t) => t.ejercicioId.equals(ej.id))
                ..orderBy([(t) => OrderingTerm.asc(t.id)]))
              .get();
      String correctAnswer = '';
      if (ej != null) {
        if (ej.tipoEjercicio == 'ORDER_QUERY') {
          final ordered = List<LocalOpcione>.of(optRows)
            ..sort(
              (x, y) =>
                  (x.ordenCorrecto ?? 0).compareTo(y.ordenCorrecto ?? 0),
            );
          correctAnswer = ordered.map((o) => o.textoOpcion).join(' → ');
        } else {
          correctAnswer =
              optRows.where((o) => o.esCorrecta).firstOrNull?.textoOpcion ?? '';
        }
      }
      result.add(
        IntentoResumen(
          ejercicioId: a.ejercicioId,
          enunciado: ej?.enunciado ?? '',
          esCorrecto: a.esCorrecto,
          tiempoRespuestaMs: a.tiempoRespuestaMs,
          dificultad: a.dificultadAlMomento,
          explicacion: ej?.explicacionPedagogica ?? '',
          respuestaCorrecta: correctAnswer,
        ),
      );
    }
    return result;
  }

  Future<Map<int, _ExerciseStat>> _computeExerciseStatsForSubject(
    AppDatabase db,
    int estudianteId,
    int materiaId,
  ) async {
    final modRows = await (db.select(db.localModulos)
          ..where((t) => t.materiaId.equals(materiaId)))
        .get();
    final modIds = modRows.map((m) => m.id).toList(growable: false);
    if (modIds.isEmpty) return const {};

    final lecRows = await (db.select(db.localLecciones)
          ..where((t) => t.moduloId.isIn(modIds)))
        .get();
    final lecIds = lecRows.map((l) => l.id).toList(growable: false);
    if (lecIds.isEmpty) return const {};

    final ejRows = await (db.select(db.localEjercicios)
          ..where((t) => t.leccionId.isIn(lecIds)))
        .get();
    final ejById = {for (final e in ejRows) e.id: e};
    if (ejById.isEmpty) return const {};

    final attempts = await (db.select(db.localIntentos)
          ..where(
            (t) =>
                t.usuarioId.equals(estudianteId) &
                t.ejercicioId.isIn(ejById.keys),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.fechaIntentoUtc)]))
        .get();

    final map = <int, _ExerciseStat>{};
    for (final a in attempts) {
      final ej = ejById[a.ejercicioId];
      if (ej == null) continue;
      final prev = map[a.ejercicioId];
      if (prev == null) {
        map[a.ejercicioId] = _ExerciseStat(
          exercise: ej,
          totalIntentos: 1,
          errores: a.esCorrecto ? 0 : 1,
          ultimoCorrecto: a.esCorrecto,
        );
      } else {
        map[a.ejercicioId] = _ExerciseStat(
          exercise: ej,
          totalIntentos: prev.totalIntentos + 1,
          errores: prev.errores + (a.esCorrecto ? 0 : 1),
          ultimoCorrecto: a.esCorrecto,
        );
      }
    }
    return map;
  }
}

typedef VoidCallback = void Function();

class _ExerciseStat {
  const _ExerciseStat({
    required this.exercise,
    required this.totalIntentos,
    required this.errores,
    required this.ultimoCorrecto,
  });

  final LocalEjercicio exercise;
  final int totalIntentos;
  final int errores;
  final bool ultimoCorrecto;
}

final learningRepositoryProvider = Provider<LearningRepository>((ref) {
  return LearningRepository(
    api: ref.watch(solzenApiProvider),
    db: ref.watch(localDatabaseProvider),
    onLocalWrite: () => ref.read(syncEngineProvider.notifier).requestSyncSoon(),
  );
});
