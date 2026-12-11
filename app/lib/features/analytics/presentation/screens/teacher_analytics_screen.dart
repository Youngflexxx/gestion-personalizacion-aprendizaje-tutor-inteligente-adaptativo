import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/text_utils.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/gamified_progress_bar.dart';
import '../../../../core/widgets/responsive_center.dart';
import '../../../learning/presentation/providers/solzen_providers.dart';
import '../../domain/analisis.dart';

/// Panel analítico de una materia para el docente.
class TeacherAnalyticsScreen extends ConsumerStatefulWidget {
  const TeacherAnalyticsScreen({required this.materiaId, super.key});

  final int materiaId;

  @override
  ConsumerState<TeacherAnalyticsScreen> createState() =>
      _TeacherAnalyticsScreenState();
}

class _TeacherAnalyticsScreenState
    extends ConsumerState<TeacherAnalyticsScreen> {
  String _filtro = 'TODOS';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final analytics = ref.watch(teacherAnalyticsProvider(widget.materiaId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Analítica'),
        actions: [
          IconButton(
            tooltip: 'Actualizar',
            onPressed: () =>
                ref.invalidate(teacherAnalyticsProvider(widget.materiaId)),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: analytics.when(
        data: (data) => RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(teacherAnalyticsProvider(widget.materiaId));
            await ref.read(teacherAnalyticsProvider(widget.materiaId).future);
          },
          child: ResponsiveCenter(
            maxWidth: 900,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
              children: [
                Text(
                  'Panel del aula',
                  style: theme.textTheme.headlineMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  'Cómo va el grupo y qué conviene reforzar en clase.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                if (data.desdeCache) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.cloud_off,
                          size: 16,
                          color: scheme.onSecondaryContainer,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            data.obtenidoEn == null
                                ? 'Mostrando último resumen guardado sin conexión.'
                                : 'Sin conexión · datos guardados el ${data.obtenidoEn!.split('T').first}.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSecondaryContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                if (data.kpis != null) _KpiGrid(kpis: data.kpis!),
                const SizedBox(height: 28),
                Text(
                  'Temas que más cuestan',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  'Lecciones ordenadas por porcentaje de fallos.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                if (data.deficiencias.isEmpty)
                  AppCard(
                    child: Text(
                      'Todavía no hay intentos suficientes para calcular '
                      'errores.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  )
                else
                  AppCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        for (var i = 0;
                            i < data.deficiencias.take(5).length;
                            i++) ...[
                          if (i > 0) const Divider(),
                          _DeficiencyRow(
                            item: data.deficiencias[i],
                            index: i + 1,
                          ),
                        ],
                      ],
                    ),
                  ),
                const SizedBox(height: 28),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Semáforo de estudiantes',
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Rezago por debajo de 40 %, en progreso hasta 75 %.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                if (data.semaforo.isEmpty)
                  AppCard(
                    child: Text(
                      'Todavía no hay estudiantes inscritos con actividad.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  )
                else ...[
                  _SemaforoFilter(
                    selected: _filtro,
                    students: data.semaforo,
                    onChanged: (value) => setState(() => _filtro = value),
                  ),
                  const SizedBox(height: 12),
                  Builder(
                    builder: (context) {
                      final filtered = data.semaforo.where((student) {
                        if (_filtro == 'TODOS') return true;
                        return student.categoria == _filtro;
                      }).toList(growable: false);
                      if (filtered.isEmpty) {
                        return AppCard(
                          child: Text(
                            'No hay estudiantes en esta categoría.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        );
                      }
                      return AppCard(
                        padding: EdgeInsets.zero,
                        child: Column(
                          children: [
                            for (var i = 0; i < filtered.length; i++) ...[
                              if (i > 0) const Divider(),
                              _StudentRow(student: filtered[i]),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('No se pudo cargar la analítica: $error'),
          ),
        ),
      ),
    );
  }
}

class _KpiGrid extends StatelessWidget {
  const _KpiGrid({required this.kpis});

  final KpiMateria kpis;

  @override
  Widget build(BuildContext context) {
    final items = [
      _Kpi('Estudiantes', '${kpis.estudiantesInscritos}', 'inscritos'),
      _Kpi(
        'Dominio promedio',
        '${kpis.dominioPromedio.toStringAsFixed(0)}%',
        'del grupo',
      ),
      _Kpi('Activos hoy', '${kpis.estudiantesActivosHoy}', 'con actividad'),
      _Kpi(
        'Aciertos',
        '${kpis.porcentajeAcierto.toStringAsFixed(0)}%',
        '${kpis.totalIntentos} intentos',
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 640 ? 4 : 2;
        const spacing = 10.0;
        final width =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final item in items)
              SizedBox(
                width: width,
                child: AppCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.label,
                        style:
                            Theme.of(context).textTheme.labelMedium?.copyWith(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                      ),
                      const SizedBox(height: 6),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          item.value,
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.caption,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Kpi {
  const _Kpi(this.label, this.value, this.caption);

  final String label;
  final String value;
  final String caption;
}

class _DeficiencyRow extends StatelessWidget {
  const _DeficiencyRow({required this.item, required this.index});

  final Deficiencia item;
  final int index;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 22,
                child: Text(
                  '$index',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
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
                '${item.porcentajeError.toStringAsFixed(0)}%',
                style: theme.textTheme.titleSmall?.copyWith(
                  color: AppColors.dangerText(theme.brightness),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.only(left: 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GamifiedProgressBar(
                  value: item.porcentajeError / 100,
                  height: 6,
                  color: AppColors.danger,
                ),
                const SizedBox(height: 6),
                Text(
                  '${item.totalErrores} de ${item.totalIntentos} intentos · '
                  '${item.tiempoPromedioSeg.toStringAsFixed(1)} s de media',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SemaforoFilter extends StatelessWidget {
  const _SemaforoFilter({
    required this.selected,
    required this.students,
    required this.onChanged,
  });

  final String selected;
  final List<EstudianteSemaforo> students;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final counts = <String, int>{
      'TODOS': students.length,
      'REZAGO': students.where((student) => student.rezago).length,
      'EN_PROGRESO': students
          .where((student) => !student.rezago && !student.avanzado)
          .length,
      'AVANZADO': students.where((student) => student.avanzado).length,
    };
    const labels = {
      'TODOS': 'Todos',
      'REZAGO': 'Rezago',
      'EN_PROGRESO': 'En progreso',
      'AVANZADO': 'Avanzado',
    };
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final key in labels.keys)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilterChip(
                label: Text('${labels[key]} · ${counts[key] ?? 0}'),
                selected: selected == key,
                showCheckmark: false,
                onSelected: (_) => onChanged(key),
              ),
            ),
        ],
      ),
    );
  }
}

class _StudentRow extends StatelessWidget {
  const _StudentRow({required this.student});

  final EstudianteSemaforo student;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = student.rezago
        ? AppColors.dangerText(theme.brightness)
        : student.avanzado
            ? AppColors.successText(theme.brightness)
            : AppColors.warningText(theme.brightness);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  student.nombreCompleto,
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  '${student.xpTotal} XP · racha de '
                  '${daysLabel(student.rachaDias)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${student.dominioPromedio.toStringAsFixed(0)}%',
                style: theme.textTheme.titleMedium?.copyWith(color: color),
              ),
              Text(
                _categoryLabel(student.categoria),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String _categoryLabel(String category) {
    return switch (category) {
      'REZAGO' => 'Rezago',
      'AVANZADO' => 'Avanzado',
      _ => 'En progreso',
    };
  }
}
