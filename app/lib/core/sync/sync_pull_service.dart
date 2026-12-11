import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/app_database.dart';
import '../database/database_providers.dart';
import '../network/api_providers.dart';
import '../network/solzen_api.dart';

/// Resultado de una hidratación o sincronización pull.
class PullResult {
  const PullResult({
    required this.synced,
    this.instanceChanged = false,
    this.error,
  });

  final bool synced;
  final bool instanceChanged;
  final String? error;
}

/// Servicio encargado de descargar contenido versionado y estado del usuario
/// desde `POST /api/sync/pull` y persistirlo transaccionalmente en Drift.
class SyncPullService {
  SyncPullService({required SolzenApi api, required AppDatabase? db})
      : _api = api,
        _db = db;

  final SolzenApi _api;
  final AppDatabase? _db;

  Future<PullResult> pull(int usuarioId) async {
    final db = _db;
    if (db == null) {
      return const PullResult(synced: false);
    }

    var instanceChanged = false;
    var versiones = await db.getLocalContentVersions();
    var cursor = await db.getCursorIntentos();
    final savedInstance = await db.getMeta('instancia_id');

    var hasMore = true;
    while (hasMore) {
      final data = await _api.syncPull(
        usuarioId: usuarioId,
        versiones: versiones,
        cursorIntentos: cursor,
      );

      final serverInstance = data['instancia_id'] as String?;
      if (savedInstance != null &&
          serverInstance != null &&
          savedInstance != serverInstance &&
          !instanceChanged) {
        // El servidor fue reiniciado (--reset) o es una instancia distinta:
        // limpiar caché y re-descargar desde cero.
        await db.clearAllData();
        instanceChanged = true;
        versiones = const {};
        cursor = 0;
        continue;
      }

      await db.applyPullResponse(data);
      versiones = await db.getLocalContentVersions();
      cursor = (data['nuevo_cursor'] as num?)?.toInt() ?? cursor;
      hasMore = data['hay_mas_intentos'] as bool? ?? false;
    }

    return PullResult(synced: true, instanceChanged: instanceChanged);
  }
}

final syncPullServiceProvider = Provider<SyncPullService>((ref) {
  return SyncPullService(
    api: ref.watch(solzenApiProvider),
    db: ref.watch(localDatabaseProvider),
  );
});
