import '../network/solzen_api.dart';

/// Protocolo de sincronización soportado por esta versión de la app.
const int supportedSyncProtocol = 1;

/// Resultado del chequeo real del servidor (`GET /api/health`).
class ProbeResult {
  const ProbeResult({
    required this.reachable,
    this.instanciaId,
    this.protocoloSync,
    this.horaServidor,
  });

  final bool reachable;
  final String? instanciaId;
  final int? protocoloSync;
  final DateTime? horaServidor;

  bool get protocoloCompatible =>
      protocoloSync == null || protocoloSync == supportedSyncProtocol;
}

/// Verifica si el servidor FastAPI + PostgreSQL está realmente operativo.
/// No depende de Wi-Fi/datos (funciona también sobre `adb reverse`).
class ServerProbe {
  ServerProbe(this._api);

  final SolzenApi _api;

  Future<ProbeResult> check() async {
    try {
      final data = await _api.health().timeout(const Duration(seconds: 3));
      final ok = data['status'] == 'ok' && data['db'] == 'ok';
      if (!ok) {
        return const ProbeResult(reachable: false);
      }
      final rawHora = data['hora_servidor'] as String?;
      return ProbeResult(
        reachable: true,
        instanciaId: data['instancia_id'] as String?,
        protocoloSync: (data['protocolo_sync'] as num?)?.toInt(),
        horaServidor: rawHora == null ? null : DateTime.tryParse(rawHora),
      );
    } catch (_) {
      return const ProbeResult(reachable: false);
    }
  }
}
