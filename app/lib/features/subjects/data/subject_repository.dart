import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_providers.dart';
import '../../../core/network/api_providers.dart';
import '../../../core/network/solzen_api.dart';
import '../../../core/sync/sync_pull_service.dart';
import '../domain/materia.dart';

/// Repositorio de materias y contenido curricular (Offline-First en nativo,
/// solo-online en Web).
class SubjectRepository {
  SubjectRepository({
    required SolzenApi api,
    required AppDatabase? db,
    required SyncPullService pullService,
  })  : _api = api,
        _db = db,
        _pullService = pullService;

  final SolzenApi _api;
  final AppDatabase? _db;
  final SyncPullService _pullService;

  Future<List<Materia>> getStudentSubjects(int estudianteId) async {
    final db = _db;
    if (db == null) {
      return _api.materias(estudianteId: estudianteId);
    }

    // Intentar refrescar desde servidor; si falla, servir lo que ya está en Drift.
    try {
      await _pullService.pull(estudianteId);
    } catch (_) {
      // Sin conexión: continuamos con el caché local.
    }

    final local = await _readLocalMaterias(db);
    if (local.isNotEmpty) return local;

    // Si el caché está vacío (ej. primera vez sin pull previo), intentar API.
    final lastPull = await db.getMeta('ultimo_pull_ok');
    if (lastPull != null) return const [];
    return _api.materias(estudianteId: estudianteId);
  }

  Future<List<Materia>> getTeacherSubjects(int docenteId) async {
    final db = _db;
    if (db == null) {
      return _api.materias(docenteId: docenteId);
    }

    try {
      await _pullService.pull(docenteId);
    } catch (_) {
      // Sin conexión: continuamos con el caché local.
    }

    final local = await _readLocalMaterias(db, docenteId: docenteId);
    if (local.isNotEmpty) return local;

    final lastPull = await db.getMeta('ultimo_pull_ok');
    if (lastPull != null) return const [];
    return _api.materias(docenteId: docenteId);
  }

  Future<ContenidoMateria> getSubjectContent(
    int materiaId, {
    int? usuarioId,
  }) async {
    final db = _db;
    if (db == null) {
      return _api.contenido(materiaId, usuarioId: usuarioId);
    }

    if (usuarioId != null) {
      try {
        await _pullService.pull(usuarioId);
      } catch (_) {
        // Sin conexión: leer del caché local.
      }
    }

    final cached = await readLocalSubjectContent(
      db,
      materiaId,
      usuarioId: usuarioId,
    );
    if (cached != null) return cached;

    return _api.contenido(materiaId, usuarioId: usuarioId);
  }

  Future<List<Materia>> _readLocalMaterias(
    AppDatabase db, {
    int? docenteId,
  }) async {
    final query = db.select(db.localMaterias)
      ..where((t) => t.activa.equals(true))
      ..orderBy([(t) => OrderingTerm.asc(t.id)]);
    if (docenteId != null) {
      query.where((t) => t.docenteId.equals(docenteId));
    }
    final rows = await query.get();
    return rows.map(_mapMateria).toList(growable: false);
  }

  /// Construye `ContenidoMateria` localmente con el mismo algoritmo de progreso
  /// y desbloqueo secuencial que usa el servidor.
  Future<ContenidoMateria?> readLocalSubjectContent(
    AppDatabase db,
    int materiaId, {
    int? usuarioId,
  }) async {
    final matRow = await (db.select(db.localMaterias)
          ..where((t) => t.id.equals(materiaId)))
        .getSingleOrNull();
    if (matRow == null) return null;

    final modRows = await (db.select(db.localModulos)
          ..where((t) => t.materiaId.equals(materiaId) & t.activo.equals(true))
          ..orderBy([
            (t) => OrderingTerm.asc(t.orden),
            (t) => OrderingTerm.asc(t.id),
          ]))
        .get();

    final progressByModule = <int, LocalProgresoModuloData>{};
    final correctExerciseIds = <int>{};

    if (usuarioId != null) {
      final progRows = await (db.select(db.localProgresoModulo)
            ..where((t) => t.usuarioId.equals(usuarioId)))
          .get();
      for (final p in progRows) {
        progressByModule[p.moduloId] = p;
      }

      final correctAttempts = await (db.select(db.localIntentos)
            ..where(
              (t) =>
                  t.usuarioId.equals(usuarioId) & t.esCorrecto.equals(true),
            ))
          .get();
      for (final a in correctAttempts) {
        correctExerciseIds.add(a.ejercicioId);
      }
    }

    final modulos = <ModuloContenido>[];
    for (final mod in modRows) {
      final lecRows = await (db.select(db.localLecciones)
            ..where((t) => t.moduloId.equals(mod.id) & t.activo.equals(true))
            ..orderBy([
              (t) => OrderingTerm.asc(t.orden),
              (t) => OrderingTerm.asc(t.id),
            ]))
          .get();

      final lecciones = <LeccionResumen>[];
      var previousCompleted = true;

      for (final lec in lecRows) {
        final ejRows = await (db.select(db.localEjercicios)
              ..where(
                (t) => t.leccionId.equals(lec.id) & t.activo.equals(true),
              ))
            .get();
        final total = ejRows.length;
        final correctos =
            ejRows.where((e) => correctExerciseIds.contains(e.id)).length;
        final completada = total > 0 && correctos >= total;

        lecciones.add(
          LeccionResumen(
            id: lec.id,
            moduloId: lec.moduloId,
            titulo: lec.titulo,
            resumenTeorico: lec.resumenTeorico,
            orden: lec.orden,
            xpRecompensa: lec.xpRecompensa,
            totalEjercicios: total,
            correctos: correctos,
            completada: completada,
            bloqueada: !previousCompleted,
          ),
        );
        previousCompleted = completada;
      }

      final prog = progressByModule[mod.id];
      modulos.add(
        ModuloContenido(
          id: mod.id,
          materiaId: mod.materiaId,
          titulo: mod.titulo,
          descripcion: mod.descripcion,
          orden: mod.orden,
          icono: mod.icono,
          nivelDominio: prog?.nivelDominio ?? 20,
          dificultadActual: prog?.dificultadActual ?? 1,
          estado: prog?.estado ?? 'EN_PROGRESO',
          lecciones: lecciones,
        ),
      );
    }

    var materia = _mapMateria(matRow);
    if (usuarioId != null && modulos.isNotEmpty) {
      final avg = modulos
              .map((m) => m.nivelDominio)
              .reduce((a, b) => a + b) /
          modulos.length;
      materia = Materia(
        id: materia.id,
        docenteId: materia.docenteId,
        docenteNombre: materia.docenteNombre,
        nombre: materia.nombre,
        descripcion: materia.descripcion,
        codigoAcceso: materia.codigoAcceso,
        periodoAcademico: materia.periodoAcademico,
        icono: materia.icono,
        color: materia.color,
        activa: materia.activa,
        estudiantesInscritos: materia.estudiantesInscritos,
        dominioPromedio: avg,
        estudiantesActivosHoy: materia.estudiantesActivosHoy,
        totalIntentos: materia.totalIntentos,
        porcentajeAcierto: materia.porcentajeAcierto,
      );
    }

    return ContenidoMateria(materia: materia, modulos: modulos);
  }

  Materia _mapMateria(LocalMateria row) {
    return Materia(
      id: row.id,
      docenteId: row.docenteId,
      docenteNombre: row.docenteNombre,
      nombre: row.nombre,
      descripcion: row.descripcion,
      codigoAcceso: row.codigoAcceso,
      periodoAcademico: row.periodoAcademico,
      icono: row.icono,
      color: row.color,
      activa: row.activa,
      estudiantesInscritos: row.estudiantesInscritos,
      dominioPromedio: row.dominioPromedio,
      estudiantesActivosHoy: row.estudiantesActivosHoy,
      totalIntentos: row.totalIntentos,
      porcentajeAcierto: row.porcentajeAcierto,
    );
  }
}

final subjectRepositoryProvider = Provider<SubjectRepository>((ref) {
  return SubjectRepository(
    api: ref.watch(solzenApiProvider),
    db: ref.watch(localDatabaseProvider),
    pullService: ref.watch(syncPullServiceProvider),
  );
});
