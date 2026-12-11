import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_providers.dart';
import '../../../core/network/api_providers.dart';
import '../../../core/network/solzen_api.dart';
import '../domain/analisis.dart';

/// Caché de solo lectura para la analítica docente (Q2).
class TeacherAnalyticsRepository {
  TeacherAnalyticsRepository({
    required SolzenApi api,
    required AppDatabase? db,
  })  : _api = api,
        _db = db;

  final SolzenApi _api;
  final AppDatabase? _db;

  Future<AnaliticaDocente> getAnalytics({
    required int materiaId,
    required int docenteId,
  }) async {
    final db = _db;
    try {
      final raw = await _api.analiticaRaw(
        materiaId: materiaId,
        docenteId: docenteId,
      );
      final nowIso = DateTime.now().toUtc().toIso8601String();
      if (db != null) {
        await db.into(db.cacheAnalitica).insertOnConflictUpdate(
              CacheAnaliticaCompanion.insert(
                materiaId: Value(materiaId),
                payloadJson: jsonEncode(raw),
                obtenidoEn: nowIso,
              ),
            );
      }
      return AnaliticaDocente.fromJson(raw, obtenidoEn: nowIso);
    } catch (_) {
      if (db != null) {
        final cached = await (db.select(db.cacheAnalitica)
              ..where((t) => t.materiaId.equals(materiaId)))
            .getSingleOrNull();
        if (cached != null) {
          final decoded =
              jsonDecode(cached.payloadJson) as Map<String, dynamic>;
          return AnaliticaDocente.fromJson(
            decoded,
            desdeCache: true,
            obtenidoEn: cached.obtenidoEn,
          );
        }
      }
      rethrow;
    }
  }
}

final teacherAnalyticsRepositoryProvider =
    Provider<TeacherAnalyticsRepository>((ref) {
  return TeacherAnalyticsRepository(
    api: ref.watch(solzenApiProvider),
    db: ref.watch(localDatabaseProvider),
  );
});
