import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/error_panel.dart';
import '../../../../core/widgets/gamified_progress_bar.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/responsive_center.dart';
import '../../../../core/widgets/tutor_tip_card.dart';
import '../../../auth/presentation/providers/session_providers.dart'
    hide SessionState;
import '../../../subjects/presentation/providers/subject_providers.dart';
import '../../data/learning_repository.dart';
import '../../domain/sesion.dart';
import '../controllers/session_controller.dart';
import '../providers/solzen_providers.dart';
import 'session_summary_screen.dart';

/// Carga la sesión de una lección regular.
class LessonSessionScreen extends ConsumerWidget {
  const LessonSessionScreen({
    required this.materiaId,
    required this.moduloId,
    required this.leccionId,
    super.key,
  });

  final int materiaId;
  final int moduloId;
  final int leccionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(lessonSessionProvider(leccionId));
    return session.when(
      data: (data) => SessionView(sesion: data),
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (error, stack) => Scaffold(
        appBar: AppBar(title: const Text('Lección')),
        body: ErrorPanel(
          message: 'No se pudo cargar la lección: $error',
          retryLabel: 'Reintentar',
          onRetry: () => ref.invalidate(lessonSessionProvider(leccionId)),
        ),
      ),
    );
  }
}

/// Vista compartida por lección y repaso.
class SessionView extends ConsumerStatefulWidget {
  const SessionView({required this.sesion, super.key});

  final SesionLeccion sesion;

  @override
  ConsumerState<SessionView> createState() => _SessionViewState();
}

class _SessionViewState extends ConsumerState<SessionView> {
  late final SessionController _controller;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    final perfil = ref.read(currentPerfilProvider);
    _controller = SessionController(
      repository: ref.read(learningRepositoryProvider),
      usuarioId: perfil?.id ?? 0,
      sesion: widget.sesion,
      onDataChanged: () {
        ref.invalidate(gamificationProvider);
        ref.invalidate(studentSubjectsProvider);
        ref.invalidate(subjectContentProvider(widget.sesion.materiaId));
        ref.invalidate(analysisProvider(widget.sesion.materiaId));
        ref.invalidate(reviewProvider(widget.sesion.materiaId));
      },
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _exit() async {
    final shouldExit = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('¿Salir de la sesión?'),
        content: const Text(
          'Tus intentos ya se guardaron, pero la sesión quedará incompleta.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Seguir'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Salir'),
          ),
        ],
      ),
    );
    if (shouldExit == true && mounted) {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/estudiante');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final state = _controller.state;
        if (state.resumen != null && !_navigated) {
          _navigated = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              context.push(
                '/estudiante/resumen',
                extra: SummaryArgs(
                  resumen: state.resumen!,
                  ejercicios: state.sesion.ejercicios,
                ),
              );
            }
          });
        }
        return Scaffold(
          appBar: AppBar(
            leading: IconButton(
              tooltip: 'Salir',
              onPressed: _exit,
              icon: const Icon(Icons.close_rounded),
            ),
            title: Text(state.sesion.titulo),
          ),
          body: _SessionBody(
            state: state,
            controller: _controller,
          ),
        );
      },
    );
  }
}

class _SessionBody extends StatelessWidget {
  const _SessionBody({required this.state, required this.controller});

  final SessionState state;
  final SessionController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final ejercicio = state.ejercicio;
    final resultado = state.resultado;

    return ResponsiveCenter(
      maxWidth: 760,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          _SessionHeader(state: state),
          const SizedBox(height: 20),
          if (state.error != null) ...[
            AppCard(
              color: scheme.error.withValues(alpha: 0.06),
              borderColor: scheme.error.withValues(alpha: 0.25),
              child: Text(
                state.error!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.error,
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (state.sesion.esRepaso) ...[
            Text(
              'Repaso · cada acierto suma la mitad de XP.',
              style: theme.textTheme.labelMedium?.copyWith(
                color: AppColors.warning,
              ),
            ),
            const SizedBox(height: 10),
          ],
          TutorTipCard(tip: _tipForExercise(state)),
          const SizedBox(height: 14),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) {
              return FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0.025, 0),
                    end: Offset.zero,
                  ).animate(animation),
                  child: child,
                ),
              );
            },
            child: AppCard(
              key: ValueKey(ejercicio.id),
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _ExerciseMeta(
                    tipo: _typeLabel(ejercicio.tipo),
                    dificultad: ejercicio.dificultad,
                    refuerzo: state.refuerzoActivo,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    ejercicio.enunciado,
                    style: theme.textTheme.titleLarge?.copyWith(height: 1.35),
                  ),
                  if (ejercicio.fragmento != null) ...[
                    const SizedBox(height: 14),
                    _CodeBlock(
                      text: _fragmentWithSelection(ejercicio, state) ?? '',
                    ),
                  ],
                  const SizedBox(height: 20),
                  if (ejercicio.esOrdenar)
                    _OrderOptions(
                      ejercicio: ejercicio,
                      orden: state.orden,
                      enabled: !state.verificada && !state.finalizado,
                      onReorder: controller.moverOrden,
                    )
                  else if (ejercicio.esVerdaderoFalso &&
                      ejercicio.opciones.length == 2)
                    _TrueFalseOptions(
                      ejercicio: ejercicio,
                      selected: state.opcionSeleccionada,
                      verified: state.verificada,
                      onSelected: controller.seleccionarOpcion,
                    )
                  else
                    _ChoiceOptions(
                      ejercicio: ejercicio,
                      selected: state.opcionSeleccionada,
                      verified: state.verificada,
                      onSelected: controller.seleccionarOpcion,
                    ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: state.verificada && resultado != null
                ? Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: _FeedbackCard(resultado: resultado),
                  )
                : const SizedBox(width: double.infinity),
          ),
          const SizedBox(height: 20),
          if (state.finalizando)
            const Center(child: CircularProgressIndicator())
          else if (state.verificada)
            PrimaryButton(
              label: state.sinVidas || state.esUltimo
                  ? 'Ver resumen'
                  : 'Continuar',
              tone: resultado?.esCorrecto == true
                  ? AppButtonTone.success
                  : AppButtonTone.primary,
              onPressed: controller.continuar,
            )
          else
            PrimaryButton(
              label: 'Comprobar',
              onPressed: state.puedeComprobar ? controller.comprobar : null,
            ),
        ],
      ),
    );
  }

  static String _tipForExercise(SessionState state) {
    final ejercicio = state.ejercicio;
    if (state.refuerzoActivo) {
      return 'Dos errores seguidos activaron el refuerzo. Respira, lee la '
          'pregunta completa y descarta una opción a la vez.';
    }
    switch (ejercicio.tipo) {
      case 'FILL_SQL':
        return 'Lee la consulta completa y pregúntate qué cláusula falta '
            'antes de mirar las opciones.';
      case 'ORDER_QUERY':
        return 'Busca primero SELECT, FROM y WHERE. El orden de las cláusulas '
            'SQL suele ser la mejor pista.';
      case 'TRUE_FALSE':
        return 'Ojo con palabras como “siempre”, “nunca” o “automáticamente”: '
            'suelen esconder generalizaciones falsas.';
      default:
        if (ejercicio.dificultad >= 4) {
          return 'Nivel avanzado: intenta explicar por qué las otras opciones '
              'son incorrectas. Ese esfuerzo consolida el concepto.';
        }
        return 'Descarta primero las opciones que contradicen una regla '
            'básica y luego elige entre las que quedan.';
    }
  }

  static String _typeLabel(String tipo) {
    return switch (tipo) {
      'TRUE_FALSE' => 'Verdadero / falso',
      'FILL_SQL' => 'Completar SQL',
      'ORDER_QUERY' => 'Ordenar consulta',
      _ => 'Opción múltiple',
    };
  }

  static String? _fragmentWithSelection(
    EjercicioSesion ejercicio,
    SessionState state,
  ) {
    final fragment = ejercicio.fragmento;
    if (fragment == null) return null;
    final selectedId = state.opcionSeleccionada;
    if (selectedId == null) return fragment;
    for (final option in ejercicio.opciones) {
      if (option.id == selectedId) {
        return fragment.replaceAll('___', option.texto);
      }
    }
    return fragment;
  }
}

class _SessionHeader extends StatelessWidget {
  const _SessionHeader({required this.state});

  final SessionState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      children: [
        Row(
          children: [
            Text(
              '${state.index + 1} de ${state.total}',
              style: theme.textTheme.labelLarge?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const Spacer(),
            Text(
              '${state.xpSesion} XP',
              style: theme.textTheme.labelLarge?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: GamifiedProgressBar(
                value: (state.index + 1) / state.total,
              ),
            ),
            const SizedBox(width: 14),
            _Lives(vidas: state.vidas),
          ],
        ),
      ],
    );
  }
}

class _Lives extends StatelessWidget {
  const _Lives({required this.vidas});

  final int vidas;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: '$vidas vidas restantes',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++)
            Container(
              width: 7,
              height: 7,
              margin: const EdgeInsets.only(left: 4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i < vidas
                    ? AppColors.danger.withValues(alpha: 0.8)
                    : scheme.outlineVariant,
              ),
            ),
        ],
      ),
    );
  }
}

class _ExerciseMeta extends StatelessWidget {
  const _ExerciseMeta({
    required this.tipo,
    required this.dificultad,
    required this.refuerzo,
  });

  final String tipo;
  final int dificultad;
  final bool refuerzo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final style = theme.textTheme.labelMedium?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: tipo),
          TextSpan(text: '  ·  Nivel $dificultad'),
          if (refuerzo)
            TextSpan(
              text: '  ·  Refuerzo',
              style: TextStyle(
                color: AppColors.warningText(theme.brightness),
              ),
            ),
        ],
      ),
      style: style,
    );
  }
}

class _ChoiceOptions extends StatelessWidget {
  const _ChoiceOptions({
    required this.ejercicio,
    required this.selected,
    required this.verified,
    required this.onSelected,
  });

  final EjercicioSesion ejercicio;
  final int? selected;
  final bool verified;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < ejercicio.opciones.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: _OptionButton(
              letter: String.fromCharCode(65 + i),
              text: ejercicio.opciones[i].texto,
              selected: selected == ejercicio.opciones[i].id,
              verified: verified,
              monospace: ejercicio.tipo == 'FILL_SQL',
              onTap: () => onSelected(ejercicio.opciones[i].id),
            ),
          ),
      ],
    );
  }
}

class _TrueFalseOptions extends StatelessWidget {
  const _TrueFalseOptions({
    required this.ejercicio,
    required this.selected,
    required this.verified,
    required this.onSelected,
  });

  final EjercicioSesion ejercicio;
  final int? selected;
  final bool verified;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final opciones = List<OpcionSesion>.of(ejercicio.opciones)
      ..sort((a, b) {
        final aVerdadero = _isTrue(a.texto);
        final bVerdadero = _isTrue(b.texto);
        if (aVerdadero == bVerdadero) return 0;
        return aVerdadero ? -1 : 1;
      });
    return Row(
      children: [
        for (var i = 0; i < opciones.length; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            child: _OptionButton(
              text: opciones[i].texto,
              selected: selected == opciones[i].id,
              verified: verified,
              centered: true,
              onTap: () => onSelected(opciones[i].id),
            ),
          ),
        ],
      ],
    );
  }

  static bool _isTrue(String text) => text.toLowerCase().contains('verdader');
}

class _OptionButton extends StatelessWidget {
  const _OptionButton({
    required this.text,
    required this.selected,
    required this.verified,
    required this.onTap,
    this.letter,
    this.monospace = false,
    this.centered = false,
  });

  final String text;
  final bool selected;
  final bool verified;
  final VoidCallback onTap;
  final String? letter;
  final bool monospace;
  final bool centered;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final borderColor = selected ? scheme.primary : scheme.outlineVariant;

    return Material(
      color: selected
          ? scheme.primary.withValues(alpha: 0.07)
          : scheme.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: InkWell(
        onTap: verified ? null : onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            border: Border.all(
              color: borderColor,
              width: selected ? 1.6 : 1,
            ),
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          ),
          child: Row(
            mainAxisAlignment:
                centered ? MainAxisAlignment.center : MainAxisAlignment.start,
            children: [
              if (letter != null && !centered) ...[
                SizedBox(
                  width: 20,
                  child: Text(
                    letter!,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color:
                          selected ? scheme.primary : scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  text,
                  textAlign: centered ? TextAlign.center : TextAlign.start,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontFamily: monospace ? 'monospace' : null,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OrderOptions extends StatelessWidget {
  const _OrderOptions({
    required this.ejercicio,
    required this.orden,
    required this.enabled,
    required this.onReorder,
  });

  final EjercicioSesion ejercicio;
  final List<int> orden;
  final bool enabled;
  final void Function(int oldIndex, int newIndex) onReorder;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final byId = {for (final option in ejercicio.opciones) option.id: option};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Arrastra los bloques hasta formar el orden correcto.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        ReorderableListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: orden.length,
          onReorder: enabled ? onReorder : (_, __) {},
          buildDefaultDragHandles: false,
          itemBuilder: (context, index) {
            final id = orden[index];
            final option = byId[id];
            if (option == null) return const SizedBox.shrink();
            return Padding(
              key: ValueKey(id),
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: theme.colorScheme.outlineVariant,
                    ),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  ),
                  child: Row(
                    children: [
                      ReorderableDragStartListener(
                        index: index,
                        enabled: enabled,
                        child: const Icon(Icons.drag_indicator_rounded),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          option.texto,
                          style: const TextStyle(fontFamily: 'monospace'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _FeedbackCard extends StatelessWidget {
  const _FeedbackCard({required this.resultado});

  final ResultadoIntento resultado;

  static String _domainLabel(ResultadoIntento resultado) {
    final delta = resultado.decision.deltaDominio;
    if (delta == 0 && resultado.decision.dominioActual >= 100) {
      return 'Dominio 100%';
    }
    return 'Dominio ${delta >= 0 ? '+' : ''}${delta.toStringAsFixed(0)}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final correct = resultado.esCorrecto;
    final color = correct
        ? AppColors.successText(theme.brightness)
        : AppColors.dangerText(theme.brightness);
    final background = AppColors.successSoft(theme.brightness);
    final tint = correct ? background : AppColors.dangerSoft(theme.brightness);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                correct ? Icons.check_rounded : Icons.info_outline_rounded,
                size: 19,
                color: color,
              ),
              const SizedBox(width: 8),
              Text(
                correct ? 'Correcto' : 'Casi',
                style: theme.textTheme.titleSmall?.copyWith(color: color),
              ),
              const Spacer(),
              Text(
                _domainLabel(resultado),
                style: theme.textTheme.labelSmall?.copyWith(color: color),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            resultado.explicacion,
            style: theme.textTheme.bodySmall?.copyWith(height: 1.5),
          ),
          if (!correct && resultado.respuestaCorrecta.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Respuesta correcta: ${resultado.respuestaCorrecta}',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (resultado.decision.refuerzo) ...[
            const SizedBox(height: 8),
            Text(
              'Dos fallos seguidos: la dificultad baja y el próximo ejercicio '
              'refuerza el mismo tema.',
              style: theme.textTheme.labelSmall?.copyWith(
                color: AppColors.warningText(theme.brightness),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CodeBlock extends StatelessWidget {
  const _CodeBlock({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Text(
          text,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontFamily: 'monospace',
            fontSize: 13.5,
            height: 1.55,
            color: scheme.onSurface,
          ),
        ),
      ),
    );
  }
}
