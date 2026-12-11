import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_providers.dart';
import '../../../core/network/api_providers.dart';
import '../../../core/network/solzen_api.dart';
import '../domain/sesion.dart';

/// Repositorio de gamificación: lee de Drift en nativo con fallback a la API.
class GamificationRepository {
  GamificationRepository({required SolzenApi api, required AppDatabase? db})
      : _api = api,
        _db = db;

  final SolzenApi _api;
  final AppDatabase? _db;

  Future<GamificacionResumen> getGamification(int estudianteId) async {
    final db = _db;
    if (db == null) {
      return _api.gamificacion(estudianteId);
    }

    final row = await (db.select(db.localGamificacion)
          ..where((t) => t.usuarioId.equals(estudianteId)))
        .getSingleOrNull();
    if (row != null) {
      return GamificacionResumen(
        xpTotal: row.xpTotal,
        nivelActual: row.nivelActual,
        rachaDiasActual: row.rachaDiasActual,
        mejorRachaDias: row.mejorRachaDias,
      );
    }

    return _api.gamificacion(estudianteId);
  }
}

final gamificationRepositoryProvider = Provider<GamificationRepository>((ref) {
  return GamificationRepository(
    api: ref.watch(solzenApiProvider),
    db: ref.watch(localDatabaseProvider),
  );
});
