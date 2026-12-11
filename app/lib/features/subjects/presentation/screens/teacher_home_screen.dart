import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/utils/color_utils.dart';
import '../../../../core/utils/text_utils.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_modal_sheet.dart';
import '../../../../core/widgets/gamified_progress_bar.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/solzen_wordmark.dart';
import '../../../../core/widgets/sync_status_banner.dart';
import '../../../../core/widgets/theme_toggle_button.dart';
import '../../../auth/presentation/widgets/profile_tab.dart';
import '../../../subjects/domain/materia.dart';
import '../../../subjects/presentation/providers/subject_providers.dart';
import '../widgets/subject_form_sheet.dart';

/// Inicio del docente: materias creadas y acceso al editor/analítica.
class TeacherHomeScreen extends ConsumerStatefulWidget {
  const TeacherHomeScreen({super.key});

  @override
  ConsumerState<TeacherHomeScreen> createState() => _TeacherHomeScreenState();
}

class _TeacherHomeScreenState extends ConsumerState<TeacherHomeScreen> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SolzenWordmark(fontSize: 22),
            const SizedBox(width: 8),
            Text(
              'Docente',
              style: theme.textTheme.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        actions: const [ThemeToggleButton(), SizedBox(width: 8)],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 900;
          final content = Column(
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: SyncStatusBanner(),
              ),
              Expanded(
                child: IndexedStack(
                  index: _index,
                  children: const [_TeacherSubjectsTab(), ProfileTab()],
                ),
              ),
            ],
          );
          if (!wide) {
            return SafeArea(top: false, child: content);
          }
          return Row(
            children: [
              NavigationRail(
                selectedIndex: _index,
                onDestinationSelected: (value) =>
                    setState(() => _index = value),
                extended: constraints.maxWidth >= 1150,
                destinations: const [
                  NavigationRailDestination(
                    icon: Icon(Icons.dashboard_outlined),
                    selectedIcon: Icon(Icons.dashboard_rounded),
                    label: Text('Materias'),
                  ),
                  NavigationRailDestination(
                    icon: Icon(Icons.person_outline_rounded),
                    selectedIcon: Icon(Icons.person_rounded),
                    label: Text('Perfil'),
                  ),
                ],
              ),
              const VerticalDivider(width: 1),
              Expanded(child: SafeArea(top: false, child: content)),
            ],
          );
        },
      ),
      bottomNavigationBar: MediaQuery.sizeOf(context).width >= 900
          ? null
          : NavigationBar(
              selectedIndex: _index,
              onDestinationSelected: (value) => setState(() => _index = value),
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.dashboard_outlined),
                  selectedIcon: Icon(Icons.dashboard_rounded),
                  label: 'Materias',
                ),
                NavigationDestination(
                  icon: Icon(Icons.person_outline_rounded),
                  selectedIcon: Icon(Icons.person_rounded),
                  label: 'Perfil',
                ),
              ],
            ),
    );
  }
}

class _TeacherSubjectsTab extends ConsumerWidget {
  const _TeacherSubjectsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final subjects = ref.watch(teacherSubjectsProvider);

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(teacherSubjectsProvider);
        await ref.read(teacherSubjectsProvider.future);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Mis materias',
                      style: theme.textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Crea, edita y revisa el avance de tus estudiantes.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              FilledButton.tonalIcon(
                onPressed: () => _createSubject(context, ref),
                icon: const Icon(Icons.add_rounded, size: 19),
                label: const Text('Nueva'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          subjects.when(
            data: (items) {
              if (items.isEmpty) {
                return AppCard(
                  child: Column(
                    children: [
                      Text(
                        'Aún no tienes materias',
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Crea la primera y comparte su código con tus '
                        'estudiantes.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 16),
                      PrimaryButton(
                        label: 'Crear mi primera materia',
                        onPressed: () => _createSubject(context, ref),
                      ),
                    ],
                  ),
                );
              }
              return Column(
                children: [
                  for (final subject in items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _TeacherSubjectCard(subject: subject),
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
                'No se pudieron cargar tus materias: $error',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.error,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _createSubject(BuildContext context, WidgetRef ref) async {
    await showAppModalSheet(
      context,
      title: 'Nueva materia',
      subtitle: 'Después podrás agregar módulos, lecciones y ejercicios.',
      builder: (_) => const SubjectFormSheet(),
    );
  }
}

class _TeacherSubjectCard extends StatelessWidget {
  const _TeacherSubjectCard({required this.subject});

  final Materia subject;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = colorFromHex(subject.color, scheme.primary);
    return AppCard(
      onTap: () => context.push('/docente/materia/${subject.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.only(top: 7),
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      subject.nombre,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${subject.codigoAcceso} · '
                      '${subject.periodoAcademico.isEmpty ? 'Sin periodo' : subject.periodoAcademico}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Text(
                'Dominio ${subject.dominioPromedio.toStringAsFixed(0)}%',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              Text(
                studentsLabel(subject.estudiantesInscritos),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          GamifiedProgressBar(value: subject.dominioPromedio / 100),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => context.push(
                    '/docente/materia/${subject.id}',
                  ),
                  child: const Text('Editar'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.tonal(
                  onPressed: () => context.push(
                    '/docente/materia/${subject.id}/analitica',
                  ),
                  child: const Text('Analítica'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
