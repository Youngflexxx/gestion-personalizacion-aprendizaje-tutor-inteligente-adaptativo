import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/color_utils.dart';
import '../../../../core/utils/text_utils.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/gamified_progress_bar.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/responsive_center.dart';
import '../../domain/materia.dart';
import '../providers/subject_providers.dart';

/// Módulos de una materia y acceso a la ruta de lecciones.
class SubjectScreen extends ConsumerWidget {
  const SubjectScreen({required this.materiaId, super.key});

  final int materiaId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final content = ref.watch(subjectContentProvider(materiaId));

    return Scaffold(
      appBar: AppBar(title: const Text('Materia')),
      body: content.when(
        data: (data) {
          final firstLesson = _firstAvailableLesson(data.modulos);
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(subjectContentProvider(materiaId));
              await ref.read(subjectContentProvider(materiaId).future);
            },
            child: ResponsiveCenter(
              maxWidth: 860,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                children: [
                  _SubjectHeader(materia: data.materia),
                  const SizedBox(height: 18),
                  if (firstLesson != null) ...[
                    PrimaryButton(
                      label: 'Continuar aprendiendo',
                      onPressed: () => context.push(
                        '/estudiante/materia/$materiaId/modulo/'
                        '${firstLesson.moduloId}/leccion/${firstLesson.id}',
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                  Text(
                    'Módulos',
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Avanza en orden. Cada lección ajusta la dificultad de '
                    'la siguiente.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 14),
                  for (final module in data.modulos)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _ModuleCard(
                        module: module,
                        onTap: () => context.push(
                          '/estudiante/materia/$materiaId/modulo/${module.id}',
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
            child: Text('No se pudo cargar la materia: $error'),
          ),
        ),
      ),
    );
  }

  static LeccionResumen? _firstAvailableLesson(List<ModuloContenido> modules) {
    for (final module in modules) {
      for (final lesson in module.lecciones) {
        if (!lesson.bloqueada && !lesson.completada) return lesson;
      }
    }
    return null;
  }
}

class _SubjectHeader extends StatelessWidget {
  const _SubjectHeader({required this.materia});

  final Materia materia;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = colorFromHex(materia.color, scheme.primary);
    return AppCard(
      color: scheme.primary.withValues(alpha: 0.06),
      borderColor: scheme.primary.withValues(alpha: 0.16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                materia.codigoAcceso,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: scheme.primary,
                  letterSpacing: 0.4,
                ),
              ),
              const Spacer(),
              Text(
                studentsLabel(materia.estudiantesInscritos),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            materia.nombre,
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: 4),
          Text(
            materia.docenteNombre ?? 'Docente',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          if (materia.descripcion.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              materia.descripcion,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 18),
          Row(
            children: [
              Text(
                'Tu dominio',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              Text(
                '${materia.dominioPromedio.toStringAsFixed(0)}%',
                style: theme.textTheme.titleSmall?.copyWith(
                  color: scheme.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          GamifiedProgressBar(
            value: materia.dominioPromedio / 100,
            color: color,
          ),
        ],
      ),
    );
  }
}

class _ModuleCard extends StatelessWidget {
  const _ModuleCard({required this.module, required this.onTap});

  final ModuloContenido module;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final total = module.lecciones.length;
    final completed =
        module.lecciones.where((lesson) => lesson.completada).length;

    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      module.titulo,
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$completed de $total lecciones · '
                      'Dominio ${module.nivelDominio.toStringAsFixed(0)}%',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              if (module.completado)
                Text(
                  'Completado',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: AppColors.successText(theme.brightness),
                  ),
                )
              else
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: scheme.onSurfaceVariant,
                ),
            ],
          ),
          const SizedBox(height: 12),
          GamifiedProgressBar(
            value: total == 0 ? 0 : completed / total,
            color: module.completado ? AppColors.success : scheme.primary,
          ),
          const SizedBox(height: 8),
          Text(
            'Dificultad ${module.dificultadActual} · '
            '${learningStateLabel(module.estado)}',
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
