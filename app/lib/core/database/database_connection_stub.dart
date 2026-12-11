import 'package:drift/drift.dart';

/// En Web la aplicación opera en modo solo-online (sin SQLite/Drift).
const bool isLocalDbSupported = false;

QueryExecutor? openLocalDatabaseExecutor() => null;
