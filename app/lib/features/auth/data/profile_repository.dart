import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_providers.dart';
import '../../../core/network/api_providers.dart';
import '../../../core/network/solzen_api.dart';
import '../domain/perfil.dart';

/// Repositorio de perfiles: lee de Drift en nativo y de la API en Web.
class ProfileRepository {
  ProfileRepository({required SolzenApi api, required AppDatabase? db})
      : _api = api,
        _db = db;

  final SolzenApi _api;
  final AppDatabase? _db;

  Future<Perfil?> getCachedProfile(int id) async {
    final db = _db;
    if (db == null) return null;
    final row = await (db.select(db.localPerfiles)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    if (row == null) return null;
    return Perfil(
      id: row.id,
      rolId: row.rolId,
      rol: row.rol,
      nombreCompleto: row.nombreCompleto,
      correo: row.correo,
      activo: row.activo,
    );
  }

  Future<void> cacheProfile(Perfil perfil) async {
    final db = _db;
    if (db == null) return;
    await db.into(db.localPerfiles).insertOnConflictUpdate(
          LocalPerfilesCompanion.insert(
            id: Value(perfil.id),
            rolId: perfil.rolId,
            rol: perfil.rol,
            nombreCompleto: perfil.nombreCompleto,
            correo: Value(perfil.correo),
            activo: Value(perfil.activo),
          ),
        );
  }

  Future<Perfil> fetchRemoteProfile(int id) => _api.perfil(id);

  Future<Perfil> createProfile({
    required String nombreCompleto,
    required String rol,
  }) async {
    final perfil = await _api.crearPerfil(
      nombreCompleto: nombreCompleto,
      rol: rol,
    );
    await cacheProfile(perfil);
    return perfil;
  }

  Future<void> clearLocalSession() async {
    final db = _db;
    if (db != null) {
      await db.clearAllData();
    }
  }
}

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return ProfileRepository(
    api: ref.watch(solzenApiProvider),
    db: ref.watch(localDatabaseProvider),
  );
});
