import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/presentation/providers/session_providers.dart';
import '../../features/learning/presentation/providers/solzen_providers.dart';
import '../../features/subjects/presentation/providers/subject_providers.dart';
import '../sync/sync_engine.dart';

/// Banner discreto que muestra estado offline, pendientes de sincronización
/// o avisos importantes (ej. reinicio del servidor).
class SyncStatusBanner extends ConsumerWidget {
  const SyncStatusBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sync = ref.watch(syncEngineProvider);
    final hasNotice = sync.notice != null && sync.notice!.isNotEmpty;
    final showBanner =
        hasNotice || sync.isOffline || sync.isIncompatible || sync.pendingCount > 0;

    if (!showBanner) return const SizedBox.shrink();

    final colors = Theme.of(context).colorScheme;
    final isWarning = sync.isIncompatible || hasNotice;
    final bgColor = isWarning
        ? colors.errorContainer
        : sync.isOffline
            ? colors.secondaryContainer
            : colors.primaryContainer;
    final fgColor = isWarning
        ? colors.onErrorContainer
        : sync.isOffline
            ? colors.onSecondaryContainer
            : colors.onPrimaryContainer;

    final String message;
    final IconData icon;
    if (hasNotice) {
      message = sync.notice!;
      icon = Icons.info_outline;
    } else if (sync.isIncompatible) {
      message = 'Actualiza Solzen para sincronizar con este servidor.';
      icon = Icons.system_update_alt;
    } else if (sync.isOffline) {
      message = sync.pendingCount > 0
          ? 'Sin conexión · tus avances se guardan aquí (${sync.pendingCount} pendientes)'
          : 'Sin conexión · trabajando en modo local';
      icon = Icons.cloud_off;
    } else {
      message = sync.isSyncing
          ? 'Sincronizando ${sync.pendingCount} cambios...'
          : '${sync.pendingCount} cambios pendientes de sincronizar';
      icon = Icons.sync;
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: fgColor),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: fgColor, fontWeight: FontWeight.w500),
            ),
          ),
          if (hasNotice)
            IconButton(
              icon: Icon(Icons.close, size: 18, color: fgColor),
              tooltip: 'Cerrar aviso',
              visualDensity: VisualDensity.compact,
              onPressed: () =>
                  ref.read(syncEngineProvider.notifier).dismissNotice(),
            )
          else if (!sync.isIncompatible)
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: fgColor,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(0, 32),
              ),
              onPressed: sync.isSyncing
                  ? null
                  : () async {
                      final ok = await ref
                          .read(syncEngineProvider.notifier)
                          .syncNow();
                      if (ok) {
                        ref.invalidate(studentSubjectsProvider);
                        ref.invalidate(teacherSubjectsProvider);
                        ref.invalidate(gamificationProvider);
                        final perfil = ref.read(currentPerfilProvider);
                        if (perfil != null) {
                          ref.invalidate(sessionProvider);
                        }
                      }
                    },
              child: Text(sync.isSyncing ? 'Sincronizando...' : 'Sincronizar'),
            ),
        ],
      ),
    );
  }
}
