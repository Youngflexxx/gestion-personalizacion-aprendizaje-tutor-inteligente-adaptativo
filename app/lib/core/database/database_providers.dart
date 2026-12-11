import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_database.dart';
import 'database_connection.dart';

/// Base de datos SQLite local (Drift). En Web devuelve null (modo solo-online).
final localDatabaseProvider = Provider<AppDatabase?>((ref) {
  final executor = openLocalDatabaseExecutor();
  if (executor == null) return null;
  final db = AppDatabase(executor);
  ref.onDispose(db.close);
  return db;
});
