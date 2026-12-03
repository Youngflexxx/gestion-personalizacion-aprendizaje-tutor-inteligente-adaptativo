import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_providers.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/network/server_config.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/responsive_center.dart';
import '../../../auth/presentation/providers/session_providers.dart';

/// Configuración del servidor local (host, puerto y prueba de conexión).
class ServerSettingsScreen extends ConsumerStatefulWidget {
  const ServerSettingsScreen({super.key});

  @override
  ConsumerState<ServerSettingsScreen> createState() =>
      _ServerSettingsScreenState();
}

class _ServerSettingsScreenState extends ConsumerState<ServerSettingsScreen> {
  late final TextEditingController _host;
  late final TextEditingController _port;
  bool _saving = false;
  bool _testing = false;
  String? _testMessage;
  bool _testOk = false;

  @override
  void initState() {
    super.initState();
    final config = ref.read(serverConfigProvider);
    _host = TextEditingController(text: config.host);
    _port = TextEditingController(text: config.port.toString());
  }

  @override
  void dispose() {
    _host.dispose();
    _port.dispose();
    super.dispose();
  }

  Future<void> _test() async {
    final config = _readConfig();
    if (config == null) return;
    setState(() {
      _testing = true;
      _testMessage = null;
    });
    try {
      await ref.read(serverConfigProvider.notifier).save(config);
      ref.invalidate(apiHealthProvider);
      final health = await ref.read(apiHealthProvider.future);
      if (mounted) {
        setState(() {
          _testOk = true;
          _testMessage = 'Conectado · ${health['postgres'] ?? 'PostgreSQL'} · '
              '${health['tablas'] ?? 0} tablas';
        });
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _testOk = false;
          _testMessage = error.message;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _testOk = false;
          _testMessage = 'Error: $error';
        });
      }
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  Future<void> _save() async {
    final config = _readConfig();
    if (config == null) return;
    setState(() => _saving = true);
    await ref.read(serverConfigProvider.notifier).save(config);
    ref.invalidate(apiHealthProvider);
    ref.invalidate(perfilesProvider);
    await ref.read(sessionProvider.notifier).load();
    if (mounted) {
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Configuración guardada.')),
      );
    }
  }

  ServerConfig? _readConfig() {
    final host = _host.text.trim();
    final port = int.tryParse(_port.text.trim());
    if (host.isEmpty) {
      _snack('Escribe el host o la IP del servidor.');
      return null;
    }
    if (port == null || port < 1 || port > 65535) {
      _snack('El puerto debe estar entre 1 y 65535.');
      return null;
    }
    return ServerConfig(host: host, port: port);
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final config = ref.watch(serverConfigProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Servidor local')),
      body: ResponsiveCenter(
        maxWidth: 680,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Conexión de la app',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'La app Android se conecta a la API que corre en la PC. '
                    'Con ADB puedes usar 127.0.0.1 y ejecutar '
                    'adb reverse tcp:8000 tcp:8000.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _host,
                    decoration: const InputDecoration(
                      labelText: 'Host o IP',
                      hintText: '127.0.0.1 o 192.168.1.50',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _port,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Puerto de la API',
                      hintText: '8000',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'URL actual: ${config.baseUrl}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _testing ? null : _test,
                          child: Text(
                            _testing ? 'Probando...' : 'Probar conexión',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: PrimaryButton(
                          label: _saving ? 'Guardando...' : 'Guardar',
                          onPressed: _saving ? null : _save,
                        ),
                      ),
                    ],
                  ),
                  if (_testMessage != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: (_testOk ? AppColors.success : AppColors.danger)
                            .withValues(alpha: 0.10),
                        borderRadius:
                            BorderRadius.circular(AppSpacing.radiusSm),
                      ),
                      child: Text(
                        _testMessage!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: _testOk ? AppColors.success : AppColors.danger,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            AppCard(
              color: scheme.primary.withValues(alpha: 0.05),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '¿El servidor no responde?',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '1. En la PC ejecuta `python tools/server/run_server.py`.\n'
                    '2. Comprueba que el puerto coincida con el que muestra '
                    'la consola.\n'
                    '3. Con ADB wireless, ejecuta `adb reverse tcp:8000 tcp:8000`.\n'
                    '4. Si usas Wi-Fi, escribe la IP de la PC y permite el '
                    'puerto en el firewall.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.55,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
