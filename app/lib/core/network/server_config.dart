import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Dirección del servidor local de Solzen.
class ServerConfig {
  const ServerConfig({
    this.host = '127.0.0.1',
    this.port = 8000,
    this.scheme = 'http',
  });

  final String host;
  final int port;
  final String scheme;

  String get baseUrl => '$scheme://$host:$port';

  ServerConfig copyWith({String? host, int? port, String? scheme}) {
    return ServerConfig(
      host: host ?? this.host,
      port: port ?? this.port,
      scheme: scheme ?? this.scheme,
    );
  }

  static const _hostKey = 'solzen.server.host';
  static const _portKey = 'solzen.server.port';
  static const _schemeKey = 'solzen.server.scheme';

  factory ServerConfig.fromPrefs(SharedPreferences prefs) {
    return ServerConfig(
      host: prefs.getString(_hostKey) ?? '127.0.0.1',
      port: prefs.getInt(_portKey) ?? 8000,
      scheme: prefs.getString(_schemeKey) ?? 'http',
    );
  }

  Future<void> save(SharedPreferences prefs) async {
    await prefs.setString(_hostKey, host);
    await prefs.setInt(_portKey, port);
    await prefs.setString(_schemeKey, scheme);
  }
}

class ServerConfigNotifier extends StateNotifier<ServerConfig> {
  ServerConfigNotifier() : super(const ServerConfig()) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = ServerConfig.fromPrefs(prefs);
  }

  Future<void> save(ServerConfig config) async {
    final prefs = await SharedPreferences.getInstance();
    await config.save(prefs);
    state = config;
  }

  Future<void> reset() async {
    const defaults = ServerConfig();
    await save(defaults);
  }
}

final serverConfigProvider =
    StateNotifierProvider<ServerConfigNotifier, ServerConfig>((ref) {
  return ServerConfigNotifier();
});
