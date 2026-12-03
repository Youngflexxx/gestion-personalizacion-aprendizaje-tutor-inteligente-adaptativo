import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/text_utils.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/gamified_progress_bar.dart';
import '../../../../core/widgets/responsive_center.dart';
import '../../domain/materia.dart';
import '../providers/subject_providers.dart';

/// Ruta vertical de lecciones de un módulo.
class ModulePathScreen extends ConsumerWidget {
  const ModulePathScreen({
    required this.materiaId,
    required this.moduloId,
    super.key,
  });

  final int materiaId;
  final int moduloId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final content = ref.watch(subjectContentProvider(materiaId));

    return Scaffold(
      appBar: AppBar(title: const Text('Módulo')),
      body: content.when(
        data: (data) {
          ModuloContenido? module;
          for (final item in data.modulos) {
            if (item.id == moduloId) {
              module = item;
              break;
            }
          }
          if (module == null) {
            return const Center(child: Text('Módulo no encontrado.'));
          }
          final completed =
              module.lecciones.where((lesson) => lesson.completada).length;
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(subjectContentProvider(materiaId));
              await ref.read(subjectContentProvider(materiaId).future);
            },
            child: ResponsiveCenter(
              maxWidth: 820,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                children: [
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          module.titulo,
                          style: theme.textTheme.titleLarge,
                        ),
                        if (module.descripcion.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            module.descripcion,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        Text(
                          '$completed de '
                          '${lessonsLabel(module.lecciones.length)} · '
                          'Dominio ${module.nivelDominio.toStringAsFixed(0)}%',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 8),
                        GamifiedProgressBar(
                          value: module.lecciones.isEmpty
                              ? 0
                              : completed / module.lecciones.length,
                          color: AppColors.success,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Lecciones',
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Las lecciones se abren a medida que completas la anterior.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 14),
                  for (var i = 0; i < module.lecciones.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _LessonCard(
                        lesson: module.lecciones[i],
                        index: i,
                        onTap: module.lecciones[i].bloqueada
                            ? () => ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Completa la lección anterior para '
                                      'desbloquear esta.',
                                    ),
                                  ),
                                )
                            : () => context.push(
                                  '/estudiante/materia/$materiaId/modulo/'
                                  '$moduloId/leccion/${module!.lecciones[i].id}',
                                ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('No se pudo cargar el módulo: $error'),
          ),
        ),
      ),
    );
  }
}

class _LessonCard extends StatelessWidget {
  const _LessonCard({
    required this.lesson,
    required this.index,
    required this.onTap,
  });

  final LeccionResumen lesson;
  final int index;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final locked = lesson.bloqueada;
    final completed = lesson.completada;
    final color = completed
        ? AppColors.successText(theme.brightness)
        : locked
            ? scheme.onSurfaceVariant
            : scheme.primary;

    return AppCard(
      onTap: onTap,
      color: locked ? scheme.surface.withValues(alpha: 0.55) : null,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          SizedBox(
            width: 26,
            child: completed
                ? Icon(Icons.check_rounded, size: 20, color: color)
                : Text(
                    '${index + 1}',
                    style: theme.textTheme.titleSmall?.copyWith(color: color),
                  ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  lesson.titulo,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: locked ? scheme.onSurfaceVariant : null,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  completed
                      ? 'Completada · ${lesson.correctos}/${lesson.totalEjercicios}'
                      : '${lesson.correctos}/${lesson.totalEjercicios} '
                          'ejercicios · ${lesson.xpRecompensa} XP',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                if (!completed && lesson.correctos > 0) ...[
                  const SizedBox(height: 8),
                  GamifiedProgressBar(
                    value: lesson.progreso,
                    height: 6,
                    color: color,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          Icon(
            locked ? Icons.lock_outline_rounded : Icons.chevron_right_rounded,
            size: 20,
            color: scheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}
