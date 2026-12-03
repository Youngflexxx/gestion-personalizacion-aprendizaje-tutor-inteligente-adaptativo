import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_branding.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/network/api_providers.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/about_solzen_dialog.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/responsive_center.dart';
import '../../../../core/widgets/solzen_wordmark.dart';
import '../../../../core/widgets/theme_toggle_button.dart';
import '../../../auth/domain/perfil.dart';
import '../providers/session_providers.dart';

/// Bienvenida: crear un perfil local o entrar con uno existente.
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  final _name = TextEditingController();
  String _role = 'ESTUDIANTE';
  bool _creating = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _enter() async {
    final name = _name.text.trim();
    if (name.length < 2) {
      _snack('Escribe tu nombre para continuar.');
      return;
    }
    setState(() => _creating = true);
    try {
      await ref.read(sessionProvider.notifier).create(
            nombreCompleto: name,
            rol: _role,
          );
      if (mounted) {
        context.go(_role == 'DOCENTE' ? '/docente' : '/estudiante');
      }
    } on ApiException catch (error) {
      _snack(error.message);
    } catch (error) {
      _snack('No se pudo crear el perfil: $error');
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  Future<void> _select(Perfil perfil) async {
    await ref.read(sessionProvider.notifier).select(perfil);
    if (mounted) {
      context.go(perfil.esDocente ? '/docente' : '/estudiante');
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final health = ref.watch(apiHealthProvider);
    final profiles = ref.watch(perfilesProvider);

    return Scaffold(
      body: SafeArea(
        child: ResponsiveCenter(
          maxWidth: 760,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              const Row(
                children: [
                  SolzenWordmark(fontSize: 26),
                  Spacer(),
                  ThemeToggleButton(),
                ],
              ),
              const SizedBox(height: 40),
              Text(
                'Aprende a tu ritmo.',
                style: theme.textTheme.displayMedium,
              ),
              const SizedBox(height: 12),
              Text(
                AppBranding.shortDescription,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.55,
                ),
              ),
              const SizedBox(height: 28),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Crear un perfil',
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Es local y no necesita contraseña.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 18),
                    TextField(
                      controller: _name,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _enter(),
                      decoration: const InputDecoration(
                        labelText: 'Tu nombre',
                        hintText: 'Ej. María González',
                      ),
                    ),
                    const SizedBox(height: 14),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(
                          value: 'ESTUDIANTE',
                          label: Text('Estudiante'),
                        ),
                        ButtonSegment(
                          value: 'DOCENTE',
                          label: Text('Docente'),
                        ),
                      ],
                      selected: {_role},
                      showSelectedIcon: false,
                      onSelectionChanged: (value) {
                        setState(() => _role = value.first);
                      },
                    ),
                    const SizedBox(height: 18),
                    PrimaryButton(
                      label: _creating ? 'Creando perfil...' : 'Continuar',
                      onPressed: _creating ? null : _enter,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _ServerStatus(
                offline: health.hasError,
                onConfigure: () => context.push('/servidor'),
              ),
              const SizedBox(height: 28),
              Text(
                'Perfiles en este equipo',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              profiles.when(
                data: (items) {
                  if (items.isEmpty) {
                    return Text(
                      'Todavía no hay perfiles guardados.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    );
                  }
                  return Column(
                    children: [
                      for (final perfil in items)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _ProfileTile(
                            perfil: perfil,
                            onTap: () => _select(perfil),
                          ),
                        ),
                    ],
                  );
                },
                loading: () => const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (error, stack) => Text(
                  'No se pudieron cargar los perfiles: $error',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.error,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Center(
                child: TextButton(
                  onPressed: () => showAboutSolzen(context),
                  child: const Text('Acerca de Solzen'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ServerStatus extends StatelessWidget {
  const _ServerStatus({required this.offline, required this.onConfigure});

  final bool offline;
  final VoidCallback onConfigure;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = offline ? scheme.error : AppColors.success;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              offline
                  ? 'Sin conexión con el servidor local.'
                  : 'Servidor local conectado.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          if (offline)
            TextButton(
              onPressed: onConfigure,
              child: const Text('Configurar'),
            ),
        ],
      ),
    );
  }
}

class _ProfileTile extends StatelessWidget {
  const _ProfileTile({required this.perfil, required this.onTap});

  final Perfil perfil;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final initial = perfil.nombreCompleto.trim().isEmpty
        ? '?'
        : perfil.nombreCompleto.trim().substring(0, 1).toUpperCase();
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: onTap,
      child: Row(
        children: [
          CircleAvatar(
            radius: 19,
            backgroundColor: scheme.primary.withValues(alpha: 0.10),
            child: Text(
              initial,
              style: theme.textTheme.titleSmall?.copyWith(
                color: scheme.primary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  perfil.nombreCompleto,
                  style: theme.textTheme.titleSmall,
                ),
                Text(
                  perfil.esDocente ? 'Docente' : 'Estudiante',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: scheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}
