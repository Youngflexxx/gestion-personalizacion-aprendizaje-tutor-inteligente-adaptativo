import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// En Android y Desktop nativo se habilita la base de datos SQLite local.
const bool isLocalDbSupported = true;

QueryExecutor? openLocalDatabaseExecutor() {
  return LazyDatabase(() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, 'solzen_local.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
