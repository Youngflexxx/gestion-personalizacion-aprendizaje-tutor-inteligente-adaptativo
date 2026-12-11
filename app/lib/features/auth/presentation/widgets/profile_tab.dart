import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/sync/sync_engine.dart';
import '../../../../core/utils/text_utils.dart';
import '../../../../core/widgets/about_solzen_dialog.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../learning/presentation/providers/solzen_providers.dart';
import '../providers/session_providers.dart';

/// Pestaña de perfil compartida por estudiantes y docentes.
class ProfileTab extends ConsumerWidget {
  const ProfileTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final perfil = ref.watch(currentPerfilProvider);
    final gamification = ref.watch(gamificationProvider);
    final sync = ref.watch(syncEngineProvider);

    if (perfil == null) {
      return const Center(child: CircularProgressIndicator());
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 30,
              backgroundColor: scheme.primary.withValues(alpha: 0.10),
              child: Text(
                perfil.nombreCorto.isEmpty
                    ? '?'
                    : perfil.nombreCorto.substring(0, 1).toUpperCase(),
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: scheme.primary,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    perfil.nombreCompleto,
                    style: theme.textTheme.titleLarge,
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
          ],
        ),
        const SizedBox(height: 22),
        if (!perfil.esDocente)
          gamification.when(
            data: (data) => AppCard(
              padding: const EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 18,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _ProfileStat(
                      label: 'XP total',
                      value: '${data.xpTotal}',
                    ),
                  ),
                  const _Divider(),
                  Expanded(
                    child: _ProfileStat(
                      label: 'Racha',
                      value: daysLabel(data.rachaDiasActual),
                    ),
                  ),
                  const _Divider(),
                  Expanded(
                    child: _ProfileStat(
                      label: 'Nivel',
                      value: '${data.nivelActual}',
                    ),
                  ),
                ],
              ),
            ),
            loading: () => const LinearProgressIndicator(),
            error: (error, stack) => Text('$error'),
          ),
        if (!perfil.esDocente) const SizedBox(height: 18),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _SettingsTile(
                title: sync.isSyncing
                    ? 'Sincronizando...'
                    : 'Sincronizar ahora',
                subtitle: sync.isOffline
                    ? 'Sin conexión · ${sync.pendingCount} cambios pendientes'
                    : sync.pendingCount > 0
                        ? '${sync.pendingCount} cambios pendientes por subir'
                        : 'En línea · todo sincronizado',
                onTap: sync.isSyncing
                    ? () {}
                    : () async {
                        final ok = await ref
                            .read(syncEngineProvider.notifier)
                            .syncNow();
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              ok
                                  ? 'Sincronización completada.'
                                  : 'No se pudo conectar con el servidor.',
                            ),
                          ),
                        );
                      },
              ),
              const Divider(),
              _SettingsTile(
                title: 'Servidor local',
                subtitle: 'Host, puerto y prueba de conexión',
                onTap: () => context.push('/servidor'),
              ),
              const Divider(),
              _SettingsTile(
                title: 'Acerca de Solzen',
                subtitle: 'Versión e información de la app',
                onTap: () => showAboutSolzen(context),
              ),
              const Divider(),
              _SettingsTile(
                title: 'Cambiar de perfil',
                subtitle: 'Volver a la pantalla de inicio',
                onTap: () async {
                  await ref.read(sessionProvider.notifier).logout();
                  if (context.mounted) context.go('/bienvenida');
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        PrimaryButton(
          label: 'Cerrar sesión',
          tone: AppButtonTone.danger,
          onPressed: () async {
            await ref.read(sessionProvider.notifier).logout();
            if (context.mounted) context.go('/bienvenida');
          },
        ),
        const SizedBox(height: 20),
        Text(
          'Tus datos se guardan en este equipo.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 18,
        vertical: 4,
      ),
      title: Text(title, style: theme.textTheme.titleSmall),
      subtitle: Text(
        subtitle,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      trailing: Icon(
        Icons.chevron_right_rounded,
        size: 20,
        color: theme.colorScheme.onSurfaceVariant,
      ),
      onTap: onTap,
    );
  }
}

class _ProfileStat extends StatelessWidget {
  const _ProfileStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 34,
      color:
          Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.6),
    );
  }
}
