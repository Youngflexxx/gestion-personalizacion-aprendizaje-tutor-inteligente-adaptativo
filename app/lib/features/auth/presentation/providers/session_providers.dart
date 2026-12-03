import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/network/api_providers.dart';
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

/// Sesión local persistida por ID de perfil.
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
    try {
      final perfil = await ref.read(solzenApiProvider).perfil(savedId);
      if (mounted) {
        state = SessionState(perfil: perfil, loading: false);
      }
    } on ApiException catch (error) {
      if (error.statusCode == 404) {
        await prefs.remove(_userIdKey);
        if (mounted) {
          state = const SessionState(loading: false);
        }
      } else if (mounted) {
        state = SessionState(loading: false, error: error.message);
      }
    } catch (error) {
      if (mounted) {
        state = SessionState(loading: false, error: error.toString());
      }
    }
  }

  Future<void> select(Perfil perfil) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_userIdKey, perfil.id);
    state = SessionState(perfil: perfil, loading: false);
  }

  Future<Perfil> create({
    required String nombreCompleto,
    required String rol,
  }) async {
    final perfil = await ref.read(solzenApiProvider).crearPerfil(
          nombreCompleto: nombreCompleto,
          rol: rol,
        );
    await select(perfil);
    return perfil;
  }

  Future<void> refresh() async {
    final current = state.perfil;
    if (current == null) return;
    try {
      final perfil = await ref.read(solzenApiProvider).perfil(current.id);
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
