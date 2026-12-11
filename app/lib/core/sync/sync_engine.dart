import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/presentation/providers/session_providers.dart';
import '../../features/learning/presentation/providers/solzen_providers.dart';
import '../../features/subjects/presentation/providers/subject_providers.dart';
import '../database/app_database.dart';
import '../database/database_providers.dart';
import '../network/api_exception.dart';
import '../network/api_providers.dart';
import '../network/solzen_api.dart';
import 'server_probe.dart';
import 'sync_pull_service.dart';

enum SyncStatus {
  idle,
  online,
  offline,
  syncing,
  incompatible,
  error,
}

class SyncState {
  const SyncState({
    this.status = SyncStatus.idle,
    this.pendingCount = 0,
    this.rejectedCount = 0,
    this.lastSyncOk,
    this.notice,
    this.lastError,
  });

  final SyncStatus status;
  final int pendingCount;
  final int rejectedCount;
  final DateTime? lastSyncOk;
  final String? notice;
  final String? lastError;

  bool get isOffline =>
      status == SyncStatus.offline || status == SyncStatus.error;
  bool get isSyncing => status == SyncStatus.syncing;
  bool get isOnline => status == SyncStatus.online;
  bool get isIncompatible => status == SyncStatus.incompatible;

  SyncState copyWith({
    SyncStatus? status,
    int? pendingCount,
    int? rejectedCount,
    Object? lastSyncOk = _unset,
    Object? notice = _unset,
    Object? lastError = _unset,
  }) {
    return SyncState(
      status: status ?? this.status,
      pendingCount: pendingCount ?? this.pendingCount,
      rejectedCount: rejectedCount ?? this.rejectedCount,
      lastSyncOk: identical(lastSyncOk, _unset)
          ? this.lastSyncOk
          : lastSyncOk as DateTime?,
      notice: identical(notice, _unset) ? this.notice : notice as String?,
      lastError:
          identical(lastError, _unset) ? this.lastError : lastError as String?,
    );
  }

  static const Object _unset = Object();
}

/// Motor de sincronización bidireccional:
/// - Single-flight (nunca corre dos sincronizaciones en paralelo).
/// - Push antes que Pull.
/// - Backoff exponencial cuando está offline (5 s -> 5 min) y sondeo cada 60 s online.
/// - Manejo de instancia cambiada (--reset) con aviso claro (Q6).
class SyncEngine extends StateNotifier<SyncState> {
  SyncEngine({
    required SolzenApi api,
    required AppDatabase? db,
    required SyncPullService pullService,
    required int? Function() getUserId,
    this.onDataSynced,
    this.enableTimers = true,
  })  : _api = api,
        _db = db,
        _probe = ServerProbe(api),
        _pullService = pullService,
        _getUserId = getUserId,
        super(const SyncState());

  final SolzenApi _api;
  final AppDatabase? _db;
  final ServerProbe _probe;
  final SyncPullService _pullService;
  final int? Function() _getUserId;
  final void Function()? onDataSynced;
  final bool enableTimers;

  bool _running = false;
  int _backoffAttempts = 0;
  Timer? _periodicTimer;
  Timer? _debounceTimer;

  static const int _batchSize = 100;

  void dismissNotice() {
    state = state.copyWith(notice: null);
  }

  Future<void> refreshPendingCount() async {
    final db = _db;
    if (db == null) return;
    final count = await _countPending(db);
    if (mounted) {
      state = state.copyWith(pendingCount: count);
    }
  }

  /// Dispara un intento de sincronización con debounce de 2 s tras escritura local.
  void requestSyncSoon() {
    refreshPendingCount();
    if (!enableTimers) return;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(seconds: 2), () {
      syncNow();
    });
  }

  /// Ejecuta un ciclo completo: probe -> (instancia) -> push -> pull.
  Future<bool> syncNow({int? usuarioIdOverride}) async {
    if (_running) return false;
    _running = true;
    _debounceTimer?.cancel();

    final db = _db;
    final userId = usuarioIdOverride ?? _getUserId();

    try {
      final initialPending = db == null ? 0 : await _countPending(db);
      if (mounted) {
        state = state.copyWith(
          status: SyncStatus.syncing,
          pendingCount: initialPending,
          lastError: null,
        );
      }

      // 1. Probe real al servidor
      final probe = await _probe.check();
      if (!probe.reachable) {
        _backoffAttempts = math.min(_backoffAttempts + 1, 6);
        if (mounted) {
          state = state.copyWith(
            status: SyncStatus.offline,
            pendingCount: initialPending,
          );
        }
        _scheduleNext(online: false);
        return false;
      }

      if (!probe.protocoloCompatible) {
        if (mounted) {
          state = state.copyWith(
            status: SyncStatus.incompatible,
            pendingCount: initialPending,
            notice:
                'La versión del servidor requiere actualizar la app. '
                'Puedes seguir leyendo tu contenido guardado.',
          );
        }
        _scheduleNext(online: true);
        return false;
      }

      // En Web (sin Drift) o sin usuario activo, basta confirmar que el servidor responde.
      if (db == null || userId == null) {
        _backoffAttempts = 0;
        if (mounted) {
          state = state.copyWith(
            status: SyncStatus.online,
            lastSyncOk: DateTime.now(),
          );
        }
        _scheduleNext(online: true);
        return true;
      }

      var notice = state.notice;
      var rejectedCount = 0;
      final savedInstance = await db.getMeta('instancia_id');
      final serverInstance = probe.instanciaId;

      // 2. Detectar --reset o servidor distinto (Q6)
      if (savedInstance != null &&
          serverInstance != null &&
          savedInstance != serverInstance) {
        final discarded = await _countPending(db);
        await db.clearAllData();
        if (discarded > 0) {
          notice =
              'El servidor se reinició o cambió. Se descartaron $discarded '
              '${discarded == 1 ? 'respuesta pendiente' : 'respuestas pendientes'} '
              'que no podían aplicarse a esta instancia.';
        }
      } else if (serverInstance != null) {
        // 3. Push en lotes FIFO antes del Pull
        final pushOutcome = await _pushAllPending(
          db: db,
          usuarioId: userId,
          instanciaId: serverInstance,
        );
        rejectedCount = pushOutcome.rejectedCount;
        if (pushOutcome.instanceChanged) {
          final discarded = await _countPending(db);
          await db.clearAllData();
          if (discarded > 0) {
            notice =
                'El servidor se reinició durante la sincronización. '
                'Se descartaron $discarded respuestas pendientes.';
          }
        }
      }

      // 4. Pull incremental para traer el estado autoritativo del servidor
      await _pullService.pull(userId);

      final remainingPending = await _countPending(db);
      _backoffAttempts = 0;
      if (mounted) {
        state = state.copyWith(
          status: SyncStatus.online,
          pendingCount: remainingPending,
          rejectedCount: rejectedCount,
          lastSyncOk: DateTime.now(),
          notice: notice,
          lastError: null,
        );
      }
      onDataSynced?.call();
      _scheduleNext(online: true);
      return true;
    } on ApiException catch (error) {
      _backoffAttempts = math.min(_backoffAttempts + 1, 6);
      final pending = db == null ? 0 : await _countPending(db);
      if (mounted) {
        state = state.copyWith(
          status: SyncStatus.offline,
          pendingCount: pending,
          lastError: error.message,
        );
      }
      _scheduleNext(online: false);
      return false;
    } catch (error) {
      _backoffAttempts = math.min(_backoffAttempts + 1, 6);
      final pending = db == null ? 0 : await _countPending(db);
      if (mounted) {
        state = state.copyWith(
          status: SyncStatus.error,
          pendingCount: pending,
          lastError: error.toString(),
        );
      }
      _scheduleNext(online: false);
      return false;
    } finally {
      _running = false;
    }
  }

  Future<_PushOutcome> _pushAllPending({
    required AppDatabase db,
    required int usuarioId,
    required String instanciaId,
  }) async {
    var totalRejected = 0;

    while (true) {
      final batch = await (db.select(db.localOutbox)
            ..where(
              (t) =>
                  t.usuarioId.equals(usuarioId) & t.estado.equals('PENDIENTE'),
            )
            ..orderBy([(t) => OrderingTerm.asc(t.seq)])
            ..limit(_batchSize))
          .get();

      if (batch.isEmpty) {
        return _PushOutcome(rejectedCount: totalRejected);
      }

      final opsPayload = batch.map((row) {
        return {
          'op_id': row.opId,
          'tipo': row.tipo,
          'payload': jsonDecode(row.payloadJson) as Map<String, dynamic>,
        };
      }).toList(growable: false);

      try {
        final response = await _api.syncPush(
          usuarioId: usuarioId,
          instanciaId: instanciaId,
          ops: opsPayload,
        );
        final results = response['resultados'] as List<dynamic>? ?? const [];

        await db.transaction(() async {
          for (final raw in results) {
            final item = raw as Map<String, dynamic>;
            final opId = item['op_id'] as String;
            final estado = item['estado'] as String;
            final servidorId = (item['servidor_id'] as num?)?.toInt();

            await (db.delete(db.localOutbox)..where((t) => t.opId.equals(opId)))
                .go();

            if (estado == 'APLICADA' || estado == 'DUPLICADA') {
              await (db.update(db.localIntentos)
                    ..where((t) => t.uuid.equals(opId)))
                  .write(
                LocalIntentosCompanion(
                  syncStatus: const Value('SINCRONIZADO'),
                  servidorId:
                      servidorId == null ? const Value.absent() : Value(servidorId),
                ),
              );
            } else {
              totalRejected++;
              await (db.update(db.localIntentos)
                    ..where((t) => t.uuid.equals(opId)))
                  .write(
                const LocalIntentosCompanion(
                  syncStatus: Value('RECHAZADO'),
                ),
              );
            }
          }
        });
      } on ApiException catch (error) {
        if (error.statusCode == 409) {
          return _PushOutcome(
            rejectedCount: totalRejected,
            instanceChanged: true,
          );
        }
        // Incrementar contador de reintentos y propagar para reintentar luego.
        for (final row in batch) {
          await (db.update(db.localOutbox)..where((t) => t.seq.equals(row.seq)))
              .write(
            LocalOutboxCompanion(
              reintentos: Value(row.reintentos + 1),
              ultimoError: Value(error.message),
            ),
          );
        }
        rethrow;
      }
    }
  }

  Future<int> _countPending(AppDatabase db) async {
    final rows = await (db.select(db.localOutbox)
          ..where((t) => t.estado.equals('PENDIENTE')))
        .get();
    return rows.length;
  }

  void _scheduleNext({required bool online}) {
    if (!enableTimers || !mounted) return;
    _periodicTimer?.cancel();
    final seconds = online
        ? 60
        : math.min(300, 5 * (1 << math.max(0, _backoffAttempts - 1)));
    _periodicTimer = Timer(Duration(seconds: seconds), () {
      if (mounted) syncNow();
    });
  }

  @override
  void dispose() {
    _periodicTimer?.cancel();
    _debounceTimer?.cancel();
    super.dispose();
  }
}

class _PushOutcome {
  const _PushOutcome({
    required this.rejectedCount,
    this.instanceChanged = false,
  });

  final int rejectedCount;
  final bool instanceChanged;
}

final syncEngineProvider = StateNotifierProvider<SyncEngine, SyncState>((ref) {
  final engine = SyncEngine(
    api: ref.watch(solzenApiProvider),
    db: ref.watch(localDatabaseProvider),
    pullService: ref.watch(syncPullServiceProvider),
    getUserId: () => ref.read(currentPerfilProvider)?.id,
    onDataSynced: () {
      ref.invalidate(gamificationProvider);
      ref.invalidate(studentSubjectsProvider);
      ref.invalidate(teacherSubjectsProvider);
    },
  );
  // Sondeo inicial al arrancar la app.
  Future.microtask(engine.syncNow);
  return engine;
});
