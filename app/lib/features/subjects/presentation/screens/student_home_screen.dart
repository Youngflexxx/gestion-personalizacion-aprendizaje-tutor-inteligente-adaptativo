import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/network/api_providers.dart';
import '../../../../core/utils/color_utils.dart';
import '../../../../core/utils/text_utils.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/gamified_progress_bar.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/solzen_wordmark.dart';
import '../../../../core/widgets/sync_status_banner.dart';
import '../../../../core/widgets/theme_toggle_button.dart';
import '../../../../core/widgets/tutor_tip_card.dart';
import '../../../analytics/presentation/screens/student_progress_tab.dart';
import '../../../analytics/presentation/screens/student_review_tab.dart';
import '../../../auth/presentation/providers/session_providers.dart';
import '../../../auth/presentation/widgets/profile_tab.dart';
import '../../../learning/presentation/providers/solzen_providers.dart';
import '../../../subjects/domain/materia.dart';
import '../../../subjects/presentation/providers/subject_providers.dart';

/// Inicio del estudiante: materias, progreso, repaso y perfil.
class StudentHomeScreen extends ConsumerStatefulWidget {
  const StudentHomeScreen({super.key});

  @override
  ConsumerState<StudentHomeScreen> createState() => _StudentHomeScreenState();
}

class _StudentHomeScreenState extends ConsumerState<StudentHomeScreen> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: const SolzenWordmark(fontSize: 22),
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
                  children: const [
                    _OverviewTab(),
                    StudentProgressTab(),
                    StudentReviewTab(),
                    ProfileTab(),
                  ],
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
                    icon: Icon(Icons.home_outlined),
                    selectedIcon: Icon(Icons.home_rounded),
                    label: Text('Inicio'),
                  ),
                  NavigationRailDestination(
                    icon: Icon(Icons.insights_outlined),
                    selectedIcon: Icon(Icons.insights_rounded),
                    label: Text('Progreso'),
                  ),
                  NavigationRailDestination(
                    icon: Icon(Icons.refresh_rounded),
                    selectedIcon: Icon(Icons.refresh_rounded),
                    label: Text('Repaso'),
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
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home_rounded),
                  label: 'Inicio',
                ),
                NavigationDestination(
                  icon: Icon(Icons.insights_outlined),
                  selectedIcon: Icon(Icons.insights_rounded),
                  label: 'Progreso',
                ),
                NavigationDestination(
                  icon: Icon(Icons.refresh_rounded),
                  selectedIcon: Icon(Icons.refresh_rounded),
                  label: 'Repaso',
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

class _OverviewTab extends ConsumerWidget {
  const _OverviewTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final perfil = ref.watch(currentPerfilProvider);
    final subjects = ref.watch(studentSubjectsProvider);
    final gamification = ref.watch(gamificationProvider);

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(studentSubjectsProvider);
        ref.invalidate(gamificationProvider);
        await ref.read(studentSubjectsProvider.future);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        children: [
          Text(
            'Hola, ${perfil?.nombreCorto ?? 'estudiante'}',
            style: theme.textTheme.headlineMedium,
          ),
          const SizedBox(height: 4),
          Text(
            'Estas son tus materias y tu avance.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 20),
          gamification.when(
            data: (data) => AppCard(
              padding: const EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 18,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _Stat(
                      label: 'XP total',
                      value: '${data.xpTotal}',
                    ),
                  ),
                  const _StatDivider(),
                  Expanded(
                    child: _Stat(
                      label: 'Racha',
                      value: daysLabel(data.rachaDiasActual),
                    ),
                  ),
                  const _StatDivider(),
                  Expanded(
                    child: _Stat(
                      label: 'Nivel',
                      value: '${data.nivelActual}',
                    ),
                  ),
                ],
              ),
            ),
            loading: () => const LinearProgressIndicator(),
            error: (error, stack) => const SizedBox.shrink(),
          ),
          const SizedBox(height: 18),
          TutorTipCard(tip: dailyTip()),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Mis materias',
                  style: theme.textTheme.titleLarge,
                ),
              ),
              TextButton(
                onPressed: () => _joinSubject(context, ref),
                child: const Text('Unirme'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          subjects.when(
            data: (items) {
              if (items.isEmpty) {
                return AppCard(
                  child: Column(
                    children: [
                      Text(
                        'Todavía no estás en una materia',
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Pídele el código de acceso a tu docente.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 16),
                      PrimaryButton(
                        label: 'Unirme con un código',
                        onPressed: () => _joinSubject(context, ref),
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
                      child: _SubjectCard(
                        subject: subject,
                        onTap: () => context.push(
                          '/estudiante/materia/${subject.id}',
                        ),
                      ),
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

  Future<void> _joinSubject(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    String? error;
    var loading = false;
    final joined = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setState) {
            return AlertDialog(
              title: const Text('Unirme a una materia'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Escribe el código que te compartió tu docente.',
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: controller,
                    autofocus: true,
                    textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(
                      labelText: 'Código de acceso',
                      hintText: 'SABD-2026-D2',
                      errorText: error,
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed:
                      loading ? null : () => Navigator.pop(dialogContext),
                  child: const Text('Cancelar'),
                ),
                FilledButton(
                  onPressed: loading
                      ? null
                      : () async {
                          final code = controller.text.trim().toUpperCase();
                          if (code.length < 3) {
                            setState(() => error = 'Escribe un código válido.');
                            return;
                          }
                          final perfil = ref.read(currentPerfilProvider);
                          if (perfil == null) return;
                          setState(() {
                            loading = true;
                            error = null;
                          });
                          try {
                            await ref.read(solzenApiProvider).unirse(
                                  estudianteId: perfil.id,
                                  codigoAcceso: code,
                                );
                            ref.invalidate(studentSubjectsProvider);
                            if (dialogContext.mounted) {
                              Navigator.pop(dialogContext, true);
                            }
                          } on ApiException catch (exception) {
                            setState(() {
                              loading = false;
                              error = exception.message;
                            });
                          } catch (exception) {
                            setState(() {
                              loading = false;
                              error = '$exception';
                            });
                          }
                        },
                  child: loading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Unirme'),
                ),
              ],
            );
          },
        );
      },
    );
    controller.dispose();
    if (joined == true && context.mounted) {
      ref.invalidate(studentSubjectsProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ya estás en la materia.')),
      );
    }
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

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

class _StatDivider extends StatelessWidget {
  const _StatDivider();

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

class _SubjectCard extends StatelessWidget {
  const _SubjectCard({required this.subject, required this.onTap});

  final Materia subject;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = colorFromHex(subject.color, scheme.primary);
    return AppCard(
      onTap: onTap,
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
                      '${subject.docenteNombre ?? 'Docente'}',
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
          GamifiedProgressBar(
            value: subject.dominioPromedio / 100,
            color: color,
          ),
        ],
      ),
    );
  }
}
