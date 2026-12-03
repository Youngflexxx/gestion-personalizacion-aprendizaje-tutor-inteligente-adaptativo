import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/gamified_progress_bar.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/tutor_tip_card.dart';
import '../../../learning/presentation/providers/solzen_providers.dart';
import '../../../subjects/presentation/providers/subject_providers.dart';
import '../../../subjects/presentation/widgets/subject_picker.dart';
import '../../domain/analisis.dart';
import 'student_review_tab.dart';

class StudentProgressTab extends ConsumerStatefulWidget {
  const StudentProgressTab({super.key});

  @override
  ConsumerState<StudentProgressTab> createState() => _StudentProgressTabState();
}

class _StudentProgressTabState extends ConsumerState<StudentProgressTab> {
  int? _selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final subjects = ref.watch(studentSubjectsProvider);

    return subjects.when(
      data: (items) {
        if (items.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Text('Únete a una materia para ver tu progreso.'),
            ),
          );
        }
        final selectedId =
            _selected != null && items.any((subject) => subject.id == _selected)
                ? _selected!
                : items.first.id;
        final analysis = ref.watch(analysisProvider(selectedId));

        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(analysisProvider(selectedId));
            await ref.read(analysisProvider(selectedId).future);
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
            children: [
              Text(
                'Tu progreso',
                style: theme.textTheme.headlineMedium,
              ),
              const SizedBox(height: 4),
              Text(
                'Lo que ya dominas y lo que conviene repasar.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              SubjectPicker(
                subjects: items,
                selectedId: selectedId,
                onChanged: (value) => setState(() => _selected = value),
              ),
              const SizedBox(height: 16),
              analysis.when(
                data: (data) => Column(
                  children: [
                    const TutorTipCard(
                      tip: 'La mejor forma de subir tu dominio es repasar lo '
                          'que fallaste antes de avanzar. Cinco minutos hoy '
                          'valen más que una hora mañana.',
                    ),
                    const SizedBox(height: 16),
                    _AnalysisBody(
                      analysis: data,
                      materiaId: selectedId,
                    ),
                  ],
                ),
                loading: () => const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (error, stack) => AppCard(
                  child: Text(
                    'No se pudo cargar el progreso: $error',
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

class _AnalysisBody extends ConsumerWidget {
  const _AnalysisBody({required this.analysis, required this.materiaId});

  final AnalisisEstudiante analysis;
  final int materiaId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Dominio promedio',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  Text(
                    '${analysis.dominioPromedio.toStringAsFixed(1)}%',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: scheme.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              GamifiedProgressBar(
                value: analysis.dominioPromedio / 100,
                color: AppColors.success,
              ),
              const SizedBox(height: 10),
              Text(
                analysis.repasoPendiente == 0
                    ? 'Sin repaso pendiente. Vas al día.'
                    : '${analysis.repasoPendiente} preguntas te esperan '
                        'en Repaso.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Text(
          'Destacas en',
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        if (analysis.fortalezas.isEmpty)
          const _EmptyNote(
            text: 'Aún no hay suficientes intentos para detectar fortalezas.',
          )
        else
          _LessonList(items: analysis.fortalezas, positive: true),
        const SizedBox(height: 22),
        Text(
          'Para repasar',
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        if (analysis.debilidades.isEmpty)
          const _EmptyNote(text: 'Sin debilidades detectadas por ahora.')
        else
          _LessonList(items: analysis.debilidades, positive: false),
        const SizedBox(height: 20),
        PrimaryButton(
          label: analysis.repasoPendiente == 0
              ? 'No hay repaso pendiente'
              : 'Abrir repaso (${analysis.repasoPendiente})',
          onPressed: analysis.repasoPendiente == 0
              ? null
              : () => startReview(context, ref, materiaId),
        ),
      ],
    );
  }
}

class _LessonList extends StatelessWidget {
  const _LessonList({required this.items, required this.positive});

  final List<LeccionAnalisis> items;
  final bool positive;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final color = positive
        ? AppColors.successText(brightness)
        : AppColors.dangerText(brightness);
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const Divider(),
            _LessonAnalysisRow(item: items[i], color: color),
          ],
        ],
      ),
    );
  }
}

class _LessonAnalysisRow extends StatelessWidget {
  const _LessonAnalysisRow({required this.item, required this.color});

  final LeccionAnalisis item;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.leccionTitulo,
                      style: theme.textTheme.titleSmall,
                    ),
                    Text(
                      item.moduloTitulo,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '${item.porcentajeAcierto.toStringAsFixed(0)}%',
                style: theme.textTheme.titleSmall?.copyWith(color: color),
              ),
            ],
          ),
          const SizedBox(height: 8),
          GamifiedProgressBar(
            value: item.porcentajeAcierto / 100,
            height: 6,
            color: color,
          ),
          const SizedBox(height: 5),
          Text(
            '${item.totalIntentos} intentos · ${item.errores} fallos',
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyNote extends StatelessWidget {
  const _EmptyNote({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
    );
  }
}
