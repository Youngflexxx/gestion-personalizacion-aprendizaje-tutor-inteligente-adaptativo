import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_modal_sheet.dart';
import '../../../../core/widgets/responsive_center.dart';
import '../../../auth/presentation/providers/session_providers.dart';
import '../../domain/materia.dart';
import '../providers/subject_providers.dart';
import '../widgets/lesson_form_sheet.dart';
import '../widgets/module_form_sheet.dart';

/// Editor de módulos y lecciones de una materia.
class SubjectEditorScreen extends ConsumerWidget {
  const SubjectEditorScreen({required this.materiaId, super.key});

  final int materiaId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final content = ref.watch(subjectContentProvider(materiaId));

    return Scaffold(
      appBar: AppBar(title: const Text('Editar materia')),
      body: content.when(
        data: (data) {
          final perfil = ref.watch(currentPerfilProvider);
          final isOwner = perfil?.id == data.materia.docenteId;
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
                  AppCard(
                    color: scheme.primary.withValues(alpha: 0.05),
                    borderColor: scheme.primary.withValues(alpha: 0.16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          data.materia.nombre,
                          style: theme.textTheme.titleLarge,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Código para estudiantes: '
                          '${data.materia.codigoAcceso}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.primary,
                          ),
                        ),
                        if (data.materia.descripcion.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            data.materia.descripcion,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Módulos',
                          style: theme.textTheme.titleLarge,
                        ),
                      ),
                      if (isOwner)
                        FilledButton.tonalIcon(
                          onPressed: () => _addModule(context, ref),
                          icon: const Icon(Icons.add_rounded, size: 19),
                          label: const Text('Nuevo módulo'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (data.modulos.isEmpty)
                    AppCard(
                      child: Text(
                        'Esta materia aún no tiene módulos. Crea el primero.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    )
                  else
                    for (final module in data.modulos)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _EditorModuleCard(
                          module: module,
                          materiaId: materiaId,
                          canEdit: isOwner,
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

  Future<void> _addModule(BuildContext context, WidgetRef ref) async {
    await showAppModalSheet(
      context,
      title: 'Nuevo módulo',
      subtitle: 'Organiza las lecciones de esta materia.',
      builder: (_) => ModuleFormSheet(materiaId: materiaId),
    );
  }
}

class _EditorModuleCard extends ConsumerWidget {
  const _EditorModuleCard({
    required this.module,
    required this.materiaId,
    required this.canEdit,
  });

  final ModuloContenido module;
  final int materiaId;
  final bool canEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  module.titulo,
                  style: theme.textTheme.titleSmall,
                ),
              ),
              if (canEdit)
                TextButton.icon(
                  onPressed: () => _addLesson(context, ref, module.id),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Lección'),
                ),
            ],
          ),
          if (module.descripcion.isNotEmpty)
            Text(
              module.descripcion,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          const SizedBox(height: 10),
          if (module.lecciones.isEmpty)
            Text(
              'Sin lecciones todavía.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            )
          else
            for (final lesson in module.lecciones)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  radius: 16,
                  backgroundColor: scheme.primary.withValues(alpha: 0.12),
                  child: Text(
                    '${lesson.orden}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                title: Text(
                  lesson.titulo,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  '${lesson.totalEjercicios} ejercicios · '
                  '${lesson.xpRecompensa} XP',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push(
                  '/docente/leccion/${lesson.id}',
                ),
              ),
        ],
      ),
    );
  }

  Future<void> _addLesson(
    BuildContext context,
    WidgetRef ref,
    int moduloId,
  ) async {
    await showAppModalSheet(
      context,
      title: 'Nueva lección',
      subtitle: 'Añade una micro-lección al módulo "${module.titulo}".',
      builder: (_) => LessonFormSheet(
        materiaId: materiaId,
        moduloId: moduloId,
        moduloTitulo: module.titulo,
      ),
    );
  }
}
