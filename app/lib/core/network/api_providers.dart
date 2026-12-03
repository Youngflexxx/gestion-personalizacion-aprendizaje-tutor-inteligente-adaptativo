import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/domain/perfil.dart';
import 'server_config.dart';
import 'solzen_api.dart';

/// Cliente HTTP que se recrea cuando cambia la configuración del servidor.
final solzenApiProvider = Provider<SolzenApi>((ref) {
  final config = ref.watch(serverConfigProvider);
  return SolzenApi(baseUrl: config.baseUrl);
});

/// Healthcheck usado por la pantalla de configuración y el arranque.
final apiHealthProvider = FutureProvider<Map<String, dynamic>>((ref) {
  return ref.watch(solzenApiProvider).health();
});

/// Perfiles locales disponibles en el servidor.
final perfilesProvider = FutureProvider<List<Perfil>>((ref) {
  return ref.watch(solzenApiProvider).perfiles();
});
