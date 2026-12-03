import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/network/api_providers.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/responsive_center.dart';
import '../../../auth/presentation/providers/session_providers.dart';
import '../../../learning/presentation/providers/solzen_providers.dart';
import '../../domain/ejercicio_docente.dart';

/// Lista y gestión de ejercicios de una lección.
class LessonEditorScreen extends ConsumerWidget {
  const LessonEditorScreen({required this.leccionId, super.key});

  final int leccionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final exercises = ref.watch(lessonExercisesProvider(leccionId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ejercicios'),
      ),
      body: exercises.when(
        data: (items) {
          if (items.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Esta lección aún no tiene ejercicios.',
                      style: theme.textTheme.titleSmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Crea el primero para que los estudiantes puedan '
                      'practicar.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => context.push(
                        '/docente/leccion/$leccionId/ejercicio/0',
                      ),
                      child: const Text('Crear ejercicio'),
                    ),
                  ],
                ),
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(lessonExercisesProvider(leccionId));
              await ref.read(lessonExercisesProvider(leccionId).future);
            },
            child: ResponsiveCenter(
              maxWidth: 820,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${items.length} '
                          '${items.length == 1 ? 'ejercicio' : 'ejercicios'}',
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: () => context.push(
                          '/docente/leccion/$leccionId/ejercicio/0',
                        ),
                        icon: const Icon(Icons.add_rounded, size: 19),
                        label: const Text('Nuevo'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  for (final exercise in items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _ExerciseCard(
                        exercise: exercise,
                        onEdit: () => context.push(
                          '/docente/leccion/$leccionId/ejercicio/${exercise.id}',
                          extra: exercise,
                        ),
                        onDelete: () => _delete(context, ref, exercise),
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
            child: Text('No se pudieron cargar los ejercicios: $error'),
          ),
        ),
      ),
    );
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    EjercicioDocente exercise,
  ) async {
    final perfil = ref.read(currentPerfilProvider);
    if (perfil == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('¿Desactivar ejercicio?'),
        content: const Text(
          'Dejará de aparecer para los estudiantes. El historial se conserva.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Desactivar'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(solzenApiProvider).eliminarEjercicio(
            ejercicioId: exercise.id,
            docenteId: perfil.id,
          );
      ref.invalidate(lessonExercisesProvider(leccionId));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ejercicio desactivado.')),
        );
      }
    } on ApiException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message)),
        );
      }
    }
  }
}

class _ExerciseCard extends StatelessWidget {
  const _ExerciseCard({
    required this.exercise,
    required this.onEdit,
    required this.onDelete,
  });

  final EjercicioDocente exercise;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return AppCard(
      onTap: onEdit,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${_typeLabel(exercise.tipo)} · Nivel '
                  '${exercise.dificultad} · '
                  '${exercise.activo ? 'activo' : 'inactivo'}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Editar',
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined, size: 20),
              ),
              IconButton(
                tooltip: 'Desactivar',
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline_rounded, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            exercise.enunciado,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 8),
          Text(
            '${exercise.opciones.length} opciones · '
            '${exercise.tiempoEstimadoSeg} s',
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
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
