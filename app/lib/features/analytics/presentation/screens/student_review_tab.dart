import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/text_utils.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/tutor_tip_card.dart';
import '../../../learning/domain/sesion.dart';
import '../../../learning/presentation/providers/solzen_providers.dart';
import '../../../subjects/presentation/providers/subject_providers.dart';
import '../../../subjects/presentation/widgets/subject_picker.dart';

/// Inicia una sesión de repaso con los ejercicios recurrentes de una materia.
Future<void> startReview(
  BuildContext context,
  WidgetRef ref,
  int materiaId,
) async {
  try {
    final repaso = await ref.read(reviewProvider(materiaId).future);
    if (repaso.ejercicios.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No tienes preguntas pendientes.'),
          ),
        );
      }
      return;
    }
    final sesion = SesionLeccion.repaso(
      materiaId: materiaId,
      materiaNombre: repaso.materiaNombre,
      titulo: 'Repaso personalizado',
      ejercicios: repaso.ejercicios,
    );
    if (context.mounted) {
      context.push('/estudiante/repaso/sesion', extra: sesion);
    }
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo cargar el repaso: $error')),
      );
    }
  }
}

class StudentReviewTab extends ConsumerStatefulWidget {
  const StudentReviewTab({this.materiaId, super.key});

  final int? materiaId;

  @override
  ConsumerState<StudentReviewTab> createState() => _StudentReviewTabState();
}

class _StudentReviewTabState extends ConsumerState<StudentReviewTab> {
  int? _selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final subjects = ref.watch(studentSubjectsProvider);

    return subjects.when(
      data: (items) {
        if (items.isEmpty) {
          return const _EmptySubjects(
            message: 'Únete a una materia para repasar.',
          );
        }
        final selectedId = widget.materiaId ??
            (_selected != null && items.any((m) => m.id == _selected)
                ? _selected!
                : items.first.id);
        final review = ref.watch(reviewProvider(selectedId));

        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(reviewProvider(selectedId));
            await ref.read(reviewProvider(selectedId).future);
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
            children: [
              Text(
                'Repaso',
                style: theme.textTheme.headlineMedium,
              ),
              const SizedBox(height: 4),
              Text(
                'Vuelve sobre las preguntas que más te cuestan.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              if (widget.materiaId == null) ...[
                const SizedBox(height: 16),
                SubjectPicker(
                  subjects: items,
                  selectedId: selectedId,
                  onChanged: (value) => setState(() => _selected = value),
                ),
              ],
              const SizedBox(height: 16),
              const TutorTipCard(
                tip: 'Si aciertas, la pregunta sale de la lista. Si vuelves a '
                    'fallar, el tutor insiste en el mismo concepto.',
              ),
              const SizedBox(height: 16),
              review.when(
                data: (data) {
                  if (data.ejercicios.isEmpty) {
                    return AppCard(
                      child: Text(
                        'No tienes preguntas pendientes en esta materia. '
                        'Sigue con la siguiente lección.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    );
                  }
                  final totalErrores = data.ejercicios.fold<int>(
                    0,
                    (sum, item) => sum + (item.errores ?? 0),
                  );
                  return Column(
                    children: [
                      AppCard(
                        color: scheme.primary.withValues(alpha: 0.05),
                        borderColor: scheme.primary.withValues(alpha: 0.16),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${questionsLabel(data.ejercicios.length)} '
                                    'para repasar',
                                    style: theme.textTheme.titleSmall,
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '$totalErrores fallos acumulados · '
                                    'hasta 50 % de XP',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      AppCard(
                        padding: EdgeInsets.zero,
                        child: Column(
                          children: [
                            for (var i = 0;
                                i < data.ejercicios.length;
                                i++) ...[
                              if (i > 0) const Divider(),
                              _ReviewExerciseRow(
                                ejercicio: data.ejercicios[i],
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      PrimaryButton(
                        label: 'Empezar repaso',
                        onPressed: () => startReview(context, ref, selectedId),
                      ),
                    ],
                  );
                },
                loading: () => const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (error, stack) => AppCard(
                  child: Text(
                    'No se pudo cargar el repaso: $error',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.error,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stack) => Center(child: Text('$error')),
    );
  }
}

class _ReviewExerciseRow extends StatelessWidget {
  const _ReviewExerciseRow({required this.ejercicio});

  final EjercicioSesion ejercicio;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final errores = ejercicio.errores ?? 0;
    final total = ejercicio.totalIntentos ?? 0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${_typeLabel(ejercicio.tipo)} · Nivel '
                  '${ejercicio.dificultad}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              Text(
                '$errores/$total fallos',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: AppColors.dangerText(theme.brightness),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            ejercicio.enunciado,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }

  static String _typeLabel(String tipo) {
    return switch (tipo) {
      'TRUE_FALSE' => 'Verdadero o falso',
      'FILL_SQL' => 'Completar SQL',
      'ORDER_QUERY' => 'Ordenar consulta',
      _ => 'Opción múltiple',
    };
  }
}

class _EmptySubjects extends StatelessWidget {
  const _EmptySubjects({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(message, textAlign: TextAlign.center),
      ),
    );
  }
}
