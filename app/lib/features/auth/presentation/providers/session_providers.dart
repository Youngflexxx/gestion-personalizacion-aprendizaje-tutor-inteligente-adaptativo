import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/sync/sync_pull_service.dart';
import '../../data/profile_repository.dart';
import '../../domain/perfil.dart';

class SessionState {
  const SessionState({
    this.perfil,
    this.loading = true,
    this.error,
  });

  final Perfil? perfil;
  final bool loading;
  final String? error;

  bool get hasProfile => perfil != null;
  bool get hasError => error != null;

  SessionState copyWith({
    Perfil? perfil,
    bool? loading,
    String? error,
    bool clearProfile = false,
    bool clearError = false,
  }) {
    return SessionState(
      perfil: clearProfile ? null : (perfil ?? this.perfil),
      loading: loading ?? this.loading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

/// Sesión local persistida por ID de perfil, con respaldo offline en Drift.
class SessionNotifier extends StateNotifier<SessionState> {
  SessionNotifier(this.ref) : super(const SessionState()) {
    load();
  }

  final Ref ref;
  static const _userIdKey = 'solzen.user.id';

  Future<void> load() async {
    state = const SessionState(loading: true);
    final prefs = await SharedPreferences.getInstance();
    final savedId = prefs.getInt(_userIdKey);
    if (savedId == null) {
      if (mounted) {
        state = const SessionState(loading: false);
      }
      return;
    }

    final repo = ref.read(profileRepositoryProvider);
    final pullService = ref.read(syncPullServiceProvider);

    try {
      final perfil = await repo.fetchRemoteProfile(savedId);
      await repo.cacheProfile(perfil);
      try {
        await pullService.pull(savedId);
      } catch (_) {
        // Si falla el pull tras obtener perfil, continuamos con caché previo.
      }
      if (mounted) {
        state = SessionState(perfil: perfil, loading: false);
      }
    } on ApiException catch (error) {
      if (error.statusCode == 404) {
        await prefs.remove(_userIdKey);
        await repo.clearLocalSession();
        if (mounted) {
          state = const SessionState(loading: false);
        }
        return;
      }
      // Servidor no disponible: intentar cargar perfil desde Drift.
      final cached = await repo.getCachedProfile(savedId);
      if (mounted) {
        if (cached != null) {
          state = SessionState(perfil: cached, loading: false);
        } else {
          state = SessionState(loading: false, error: error.message);
        }
      }
    } catch (error) {
      final cached = await repo.getCachedProfile(savedId);
      if (mounted) {
        if (cached != null) {
          state = SessionState(perfil: cached, loading: false);
        } else {
          state = SessionState(loading: false, error: error.toString());
        }
      }
    }
  }

  Future<void> select(Perfil perfil) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_userIdKey, perfil.id);
    final repo = ref.read(profileRepositoryProvider);
    await repo.cacheProfile(perfil);
    try {
      await ref.read(syncPullServiceProvider).pull(perfil.id);
    } catch (_) {
      // Continuar con el perfil seleccionado aunque no se haya podido hidratar.
    }
    if (mounted) {
      state = SessionState(perfil: perfil, loading: false);
    }
  }

  Future<Perfil> create({
    required String nombreCompleto,
    required String rol,
  }) async {
    final perfil = await ref.read(profileRepositoryProvider).createProfile(
          nombreCompleto: nombreCompleto,
          rol: rol,
        );
    await select(perfil);
    return perfil;
  }

  Future<void> refresh() async {
    final current = state.perfil;
    if (current == null) return;
    final repo = ref.read(profileRepositoryProvider);
    try {
      final perfil = await repo.fetchRemoteProfile(current.id);
      await repo.cacheProfile(perfil);
      try {
        await ref.read(syncPullServiceProvider).pull(current.id);
      } catch (_) {}
      if (mounted) {
        state = SessionState(perfil: perfil, loading: false);
      }
    } on ApiException catch (error) {
      if (mounted) {
        state = state.copyWith(error: error.message);
      }
    }
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_userIdKey);
    await ref.read(profileRepositoryProvider).clearLocalSession();
    state = const SessionState(loading: false);
  }
}

final sessionProvider =
    StateNotifierProvider<SessionNotifier, SessionState>((ref) {
  return SessionNotifier(ref);
});

final currentPerfilProvider = Provider<Perfil?>((ref) {
  return ref.watch(sessionProvider).perfil;
});
