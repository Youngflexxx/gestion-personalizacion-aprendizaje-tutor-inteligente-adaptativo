import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/network/api_providers.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/responsive_center.dart';
import '../../../../core/widgets/tutor_tip_card.dart';
import '../../../adaptive_engine/domain/adaptive_calculator.dart';
import '../../../subjects/presentation/providers/subject_providers.dart';
import '../../domain/sesion.dart';
import '../providers/solzen_providers.dart';

class SummaryArgs {
  const SummaryArgs({required this.resumen, required this.ejercicios});

  final ResumenSesion resumen;
  final List<EjercicioSesion> ejercicios;
}

/// Resumen de una lección o repaso, con revisión de fallos.
class SessionSummaryScreen extends ConsumerStatefulWidget {
  const SessionSummaryScreen({required this.args, super.key});

  final SummaryArgs? args;

  @override
  ConsumerState<SessionSummaryScreen> createState() =>
      _SessionSummaryScreenState();
}

class _SessionSummaryScreenState extends ConsumerState<SessionSummaryScreen>
    with SingleTickerProviderStateMixin {
  late final ConfettiController _confetti;
  ResumenSesion? _resumen;
  bool _savingRetry = false;

  @override
  void initState() {
    super.initState();
    _confetti = ConfettiController(duration: const Duration(seconds: 2));
    _resumen = widget.args?.resumen;
    if (_resumen?.leccionCompletada == true) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _confetti.play();
      });
    }
  }

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  Future<void> _retrySave() async {
    final actual = _resumen;
    if (actual == null || _savingRetry) return;
    setState(() => _savingRetry = true);
    try {
      final api = ref.read(solzenApiProvider);
      final actualizado = actual.leccion != null
          ? await api.finalizarSesion(
              sesionId: actual.sesionId,
              usuarioId: actual.usuarioId,
              leccionId: actual.leccion!.id,
              contexto: 'LECCION',
              vidasRestantes: actual.vidasRestantes,
            )
          : await api.finalizarRepaso(
              sesionId: actual.sesionId,
              usuarioId: actual.usuarioId,
              vidasRestantes: actual.vidasRestantes,
            );
      if (!mounted) return;
      setState(() {
        _resumen = actualizado;
        _savingRetry = false;
      });
      ref.invalidate(gamificationProvider);
      ref.invalidate(studentSubjectsProvider);
      ref.invalidate(subjectContentProvider(actual.materiaId));
      ref.invalidate(analysisProvider(actual.materiaId));
      ref.invalidate(reviewProvider(actual.materiaId));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Progreso guardado en el servidor.')),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _savingRetry = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message)),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _savingRetry = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo guardar: $error')),
      );
    }
  }

  String _summaryTip(ResumenSesion resumen) {
    if (resumen.leccionCompletada) {
      return 'Completaste la lección. Antes de avanzar, intenta explicar '
          'con tus palabras el concepto que acabas de practicar.';
    }
    if (resumen.precision >= 0.6) {
      return 'Vas por buen camino: revisa los fallos y reintenta. '
          'La segunda pasada suele ser la que consolida.';
    }
    return 'No pasa nada. Este repaso existe justo para los temas que '
        'todavía se resisten; empieza por los fallos y vuelve a intentarlo.';
  }

  @override
  Widget build(BuildContext context) {
    final args = widget.args;
    final resumen = _resumen;
    if (args == null || resumen == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Resumen')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text('No encontramos los datos de esta sesión.'),
          ),
        ),
      );
    }
    final failedIds = resumen.fallos.map((item) => item.ejercicioId).toSet();
    final failedExercises = args.ejercicios
        .where((exercise) => failedIds.contains(exercise.id))
        .toList(growable: false);

    return Scaffold(
      body: Stack(
        children: [
          SafeArea(
            child: ResponsiveCenter(
              maxWidth: 820,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                children: [
                  Row(
                    children: [
                      IconButton(
                        onPressed: () => _close(context, resumen),
                        icon: const Icon(Icons.close_rounded),
                      ),
                      const Spacer(),
                    ],
                  ),
                  _SummaryHero(resumen: resumen),
                  const SizedBox(height: 16),
                  _StatsGrid(resumen: resumen),
                  if (resumen.guardadoPendiente) ...[
                    const SizedBox(height: 16),
                    _PendingSaveCard(
                      saving: _savingRetry,
                      onRetry: _retrySave,
                    ),
                  ],
                  const SizedBox(height: 16),
                  TutorTipCard(tip: _summaryTip(resumen)),
                  if (resumen.nuevasInsignias.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    _BadgesCard(badges: resumen.nuevasInsignias),
                  ],
                  if (failedExercises.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    _ReviewCard(
                      resumen: resumen,
                      failed: failedExercises,
                      onReview: () => _startReview(
                        context,
                        resumen,
                        failedExercises,
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  if (failedExercises.isNotEmpty)
                    PrimaryButton(
                      label: 'Repasar los fallos',
                      tone: AppButtonTone.primary,
                      onPressed: () => _startReview(
                        context,
                        resumen,
                        failedExercises,
                      ),
                    ),
                  const SizedBox(height: 10),
                  if (resumen.leccionCompletada)
                    PrimaryButton(
                      label: 'Volver a la materia',
                      tone: AppButtonTone.success,
                      onPressed: () => context.go(
                        '/estudiante/materia/${resumen.materiaId}',
                      ),
                    )
                  else if (resumen.leccion != null)
                    PrimaryButton(
                      label: 'Reintentar la lección',
                      onPressed: () => context.go(
                        '/estudiante/materia/${resumen.materiaId}/modulo/'
                        '${resumen.leccion!.moduloId}/leccion/'
                        '${resumen.leccion!.id}',
                      ),
                    )
                  else
                    PrimaryButton(
                      label: 'Volver al inicio',
                      onPressed: () => context.go('/estudiante'),
                    ),
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: () => _close(context, resumen),
                    child: Text(
                      resumen.leccion != null ? 'Volver a la ruta' : 'Volver',
                    ),
                  ),
                ],
              ),
            ),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: ConfettiWidget(
              confettiController: _confetti,
              blastDirectionality: BlastDirectionality.explosive,
              emissionFrequency: 0.05,
              numberOfParticles: 18,
              gravity: 0.2,
              colors: const [
                AppColors.primary,
                AppColors.accent,
                AppColors.warning,
                AppColors.success,
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _close(BuildContext context, ResumenSesion resumen) {
    context.go('/estudiante/materia/${resumen.materiaId}');
  }

  void _startReview(
    BuildContext context,
    ResumenSesion resumen,
    List<EjercicioSesion> exercises,
  ) {
    final sesion = SesionLeccion.repaso(
      materiaId: resumen.materiaId,
      materiaNombre: resumen.materiaNombre,
      titulo: 'Repaso de fallos',
      ejercicios: exercises,
    );
    context.push('/estudiante/repaso/sesion', extra: sesion);
  }
}

class _SummaryHero extends StatelessWidget {
  const _SummaryHero({required this.resumen});

  final ResumenSesion resumen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final completed = resumen.leccionCompletada;
    final accent = completed
        ? AppColors.successText(theme.brightness)
        : AppColors.warningText(theme.brightness);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(color: accent.withValues(alpha: 0.20)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            completed
                ? 'Lección completada'
                : resumen.leccion == null
                    ? 'Repaso terminado'
                    : 'Sesión terminada',
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: 3),
          Text(
            resumen.leccion?.titulo ?? resumen.materiaNombre,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              TweenAnimationBuilder<int>(
                tween: IntTween(begin: 0, end: resumen.xpTotal),
                duration: const Duration(milliseconds: 750),
                curve: Curves.easeOutCubic,
                builder: (context, value, _) => Text(
                  '+$value',
                  style: theme.textTheme.displaySmall?.copyWith(
                    color: accent,
                    height: 1,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(
                  'XP',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              const Spacer(),
              Text(
                '${(resumen.precision * 100).round()}% de precisión',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            completed
                ? 'Buen trabajo. La siguiente lección ya está disponible.'
                : resumen.leccion == null
                    ? 'Repasaste las preguntas que más te cuestan. '
                        'Cada intento cuenta.'
                    : 'Revisa los fallos y vuelve a intentarlo cuando quieras.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.resumen});

  final ResumenSesion resumen;

  @override
  Widget build(BuildContext context) {
    final items = [
      _StatData(
        label: 'XP ganada',
        value: '+${resumen.xpTotal}',
        caption: 'Sesión ${resumen.xpSesion} + bonus ${resumen.xpBonus}',
      ),
      _StatData(
        label: 'Precisión',
        value: '${(resumen.precision * 100).round()}%',
        caption:
            '${resumen.respuestasCorrectas} de ${resumen.respuestasTotales}',
      ),
      _StatData(
        label: 'Dominio',
        value:
            '${resumen.dominioAntes.toStringAsFixed(1)} → ${resumen.dominioDespues.toStringAsFixed(1)}',
        caption: '${resumen.deltaDominio >= 0 ? '+' : ''}'
            '${resumen.deltaDominio.toStringAsFixed(1)} puntos',
      ),
      _StatData(
        label: 'Dificultad',
        value: '${resumen.dificultadAntes} → ${resumen.dificultadDespues}',
        caption: AdaptiveCalculator.difficultyLabel(
          resumen.dificultadDespues,
        ),
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 560 ? 2 : 1;
        const spacing = 12.0;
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
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          item.value,
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.w700),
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

class _StatData {
  const _StatData({
    required this.label,
    required this.value,
    required this.caption,
  });

  final String label;
  final String value;
  final String caption;
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({
    required this.resumen,
    required this.failed,
    required this.onReview,
  });

  final ResumenSesion resumen;
  final List<EjercicioSesion> failed;
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final byId = {for (final item in failed) item.id: item};
    final failedAttempts = resumen.fallos;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Para repasar',
                  style: theme.textTheme.titleSmall,
                ),
              ),
              Text(
                '${failedAttempts.length}',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < failedAttempts.length; i++) ...[
            if (i > 0) const Divider(height: 18),
            _FailedRow(
              intento: failedAttempts[i],
              ejercicio: byId[failedAttempts[i].ejercicioId],
            ),
          ],
        ],
      ),
    );
  }
}

class _FailedRow extends StatelessWidget {
  const _FailedRow({required this.intento, required this.ejercicio});

  final IntentoResumen intento;
  final EjercicioSesion? ejercicio;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          intento.enunciado,
          style: theme.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w700,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 4),
        if (intento.respuestaCorrecta.isNotEmpty)
          Text(
            'Correcta: ${intento.respuestaCorrecta}',
            style: theme.textTheme.labelSmall?.copyWith(
              color: AppColors.successText(theme.brightness),
              fontWeight: FontWeight.w600,
            ),
          ),
        const SizedBox(height: 4),
        Text(
          intento.explicacion,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            height: 1.4,
          ),
        ),
        if (ejercicio != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Dificultad ${intento.dificultad} · '
              '${(intento.tiempoRespuestaMs / 1000).toStringAsFixed(1)} s',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }
}

class _PendingSaveCard extends StatelessWidget {
  const _PendingSaveCard({required this.saving, required this.onRetry});

  final bool saving;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      color: AppColors.warning.withValues(alpha: 0.08),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Guardado pendiente',
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: 6),
          Text(
            'No se pudo cerrar la sesión en el servidor. Tus respuestas están '
            'aquí abajo; reintenta para guardar el progreso.',
            style: theme.textTheme.bodySmall?.copyWith(height: 1.45),
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: saving ? null : () => onRetry(),
            child: Text(saving ? 'Guardando...' : 'Reintentar guardado'),
          ),
        ],
      ),
    );
  }
}

class _BadgesCard extends StatelessWidget {
  const _BadgesCard({required this.badges});

  final List<InsigniaResumen> badges;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Nuevas insignias',
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: 10),
          for (final badge in badges)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                '${badge.nombre}: ${badge.descripcion}',
                style: theme.textTheme.bodySmall,
              ),
            ),
        ],
      ),
    );
  }
}
