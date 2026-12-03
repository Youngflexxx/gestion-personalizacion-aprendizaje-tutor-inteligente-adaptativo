import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/network/api_providers.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/responsive_center.dart';
import '../../../auth/presentation/providers/session_providers.dart';
import '../../../learning/presentation/providers/solzen_providers.dart';
import '../../domain/ejercicio_docente.dart';
import '../providers/subject_providers.dart';

class _OptionDraft {
  _OptionDraft({String text = '', this.correct = false})
      : controller = TextEditingController(text: text);

  final TextEditingController controller;
  bool correct;

  void dispose() => controller.dispose();
}

/// Editor de un ejercicio de los 4 tipos soportados.
class ExerciseEditorScreen extends ConsumerStatefulWidget {
  const ExerciseEditorScreen({
    required this.leccionId,
    required this.ejercicioId,
    this.initial,
    super.key,
  });

  final int leccionId;
  final int ejercicioId;
  final EjercicioDocente? initial;

  @override
  ConsumerState<ExerciseEditorScreen> createState() =>
      _ExerciseEditorScreenState();
}

class _ExerciseEditorScreenState extends ConsumerState<ExerciseEditorScreen> {
  late final TextEditingController _enunciado;
  late final TextEditingController _fragmento;
  late final TextEditingController _explicacion;
  late final TextEditingController _tiempo;
  late String _tipo;
  late int _dificultad;
  late int? _correctIndex;
  final List<_OptionDraft> _options = [];
  bool _saving = false;
  String? _error;

  bool get _isOrder => _tipo == 'ORDER_QUERY';
  bool get _isTrueFalse => _tipo == 'TRUE_FALSE';
  bool get _isEdit => widget.ejercicioId != 0;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _tipo = initial?.tipo ?? 'MULTIPLE_CHOICE';
    _dificultad = initial?.dificultad ?? 1;
    _enunciado = TextEditingController(text: initial?.enunciado ?? '');
    _fragmento = TextEditingController(text: initial?.fragmento ?? '');
    _explicacion = TextEditingController(text: initial?.explicacion ?? '');
    _tiempo = TextEditingController(
      text: (initial?.tiempoEstimadoSeg ?? 30).toString(),
    );
    _correctIndex = null;

    if (initial != null && initial.opciones.isNotEmpty) {
      final options = List<OpcionDocente>.of(initial.opciones);
      if (_isOrder) {
        options.sort(
            (a, b) => (a.ordenCorrecto ?? 0).compareTo(b.ordenCorrecto ?? 0));
      }
      for (final option in options) {
        _options.add(
          _OptionDraft(text: option.texto, correct: option.esCorrecta),
        );
      }
      _correctIndex = options.indexWhere((option) => option.esCorrecta);
      if (_correctIndex == -1) _correctIndex = null;
    }

    if (_options.isEmpty) {
      if (_isTrueFalse) {
        _options
          ..add(_OptionDraft(text: 'Verdadero', correct: true))
          ..add(_OptionDraft(text: 'Falso'));
        _correctIndex = 0;
      } else {
        for (var i = 0; i < 4; i++) {
          _options.add(_OptionDraft());
        }
      }
    }
  }

  @override
  void dispose() {
    _enunciado.dispose();
    _fragmento.dispose();
    _explicacion.dispose();
    _tiempo.dispose();
    for (final option in _options) {
      option.dispose();
    }
    super.dispose();
  }

  void _changeType(String? value) {
    if (value == null || value == _tipo) return;
    setState(() {
      _tipo = value;
      _error = null;
      if (_tipo == 'TRUE_FALSE') {
        _resetTrueFalse();
      } else {
        if (_options.length < 2) {
          while (_options.length < 2) {
            _options.add(_OptionDraft());
          }
        }
        if (_isOrder) {
          for (final option in _options) {
            option.correct = false;
          }
          _correctIndex = null;
        }
      }
    });
  }

  void _resetTrueFalse() {
    for (final option in _options) {
      option.dispose();
    }
    _options
      ..clear()
      ..add(_OptionDraft(text: 'Verdadero', correct: true))
      ..add(_OptionDraft(text: 'Falso'));
    _correctIndex = 0;
  }

  void _selectCorrect(int index) {
    setState(() {
      _correctIndex = index;
      for (var i = 0; i < _options.length; i++) {
        _options[i].correct = i == index;
      }
    });
  }

  void _addOption() {
    if (_isTrueFalse) return;
    setState(() => _options.add(_OptionDraft()));
  }

  void _removeOption(int index) {
    if (_options.length <= 2 || _isTrueFalse) return;
    setState(() {
      final removed = _options.removeAt(index);
      removed.dispose();
      if (_correctIndex == index) {
        _correctIndex = null;
        for (final option in _options) {
          option.correct = false;
        }
      } else if (_correctIndex != null && _correctIndex! > index) {
        _correctIndex = _correctIndex! - 1;
      }
    });
  }

  void _moveOption(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= _options.length) return;
    setState(() {
      final item = _options.removeAt(index);
      _options.insert(target, item);
      final correctText = _correctIndex == null
          ? null
          : _options[_correctIndex!].controller.text;
      _correctIndex = correctText == null
          ? null
          : _options.indexWhere((o) => o.controller.text == correctText);
      for (var i = 0; i < _options.length; i++) {
        _options[i].correct = i == _correctIndex;
      }
    });
  }

  Future<void> _save() async {
    final perfil = ref.read(currentPerfilProvider);
    if (perfil == null) return;
    final enunciado = _enunciado.text.trim();
    final explicacion = _explicacion.text.trim();
    if (enunciado.length < 4 || explicacion.length < 4) {
      setState(() => _error = 'Completa el enunciado y la explicación.');
      return;
    }
    if (_options.any((option) => option.controller.text.trim().isEmpty)) {
      setState(() => _error = 'Todas las opciones deben tener texto.');
      return;
    }
    if (_isOrder) {
      if (_options.length < 2) {
        setState(() => _error = 'Agrega al menos 2 bloques.');
        return;
      }
    } else {
      if (_options.length < 2) {
        setState(() => _error = 'Agrega al menos 2 opciones.');
        return;
      }
      if (_correctIndex == null) {
        setState(() => _error = 'Marca la opción correcta.');
        return;
      }
    }

    final options = <Map<String, dynamic>>[];
    for (var i = 0; i < _options.length; i++) {
      options.add({
        'texto_opcion': _options[i].controller.text.trim(),
        'es_correcta': _isOrder ? false : i == _correctIndex,
        'orden_correcto': _isOrder ? i + 1 : null,
      });
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final api = ref.read(solzenApiProvider);
      if (_isEdit) {
        await api.actualizarEjercicio(
          ejercicioId: widget.ejercicioId,
          docenteId: perfil.id,
          tipo: _tipo,
          dificultad: _dificultad,
          enunciado: enunciado,
          explicacion: explicacion,
          fragmento:
              _fragmento.text.trim().isEmpty ? null : _fragmento.text.trim(),
          tiempoEstimadoSeg: int.tryParse(_tiempo.text.trim()) ?? 30,
          opciones: options,
        );
      } else {
        await api.crearEjercicio(
          leccionId: widget.leccionId,
          docenteId: perfil.id,
          tipo: _tipo,
          dificultad: _dificultad,
          enunciado: enunciado,
          explicacion: explicacion,
          fragmento:
              _fragmento.text.trim().isEmpty ? null : _fragmento.text.trim(),
          tiempoEstimadoSeg: int.tryParse(_tiempo.text.trim()) ?? 30,
          opciones: options,
        );
      }
      ref.invalidate(lessonExercisesProvider(widget.leccionId));
      ref.invalidate(subjectContentProvider);
      if (mounted) {
        context.pop();
      }
    } on ApiException catch (error) {
      setState(() {
        _saving = false;
        _error = error.message;
      });
    } catch (error) {
      setState(() {
        _saving = false;
        _error = 'No se pudo guardar: $error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Editar ejercicio' : 'Nuevo ejercicio'),
        actions: [
          IconButton(
            tooltip: 'Guardar',
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.save_rounded),
          ),
        ],
      ),
      body: ResponsiveCenter(
        maxWidth: 760,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Datos del ejercicio',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _tipo,
                    decoration: const InputDecoration(
                      labelText: 'Tipo',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'MULTIPLE_CHOICE',
                        child: Text('Opción múltiple'),
                      ),
                      DropdownMenuItem(
                        value: 'TRUE_FALSE',
                        child: Text('Verdadero / falso'),
                      ),
                      DropdownMenuItem(
                        value: 'FILL_SQL',
                        child: Text('Completar SQL'),
                      ),
                      DropdownMenuItem(
                        value: 'ORDER_QUERY',
                        child: Text('Ordenar consulta'),
                      ),
                    ],
                    onChanged: _changeType,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    initialValue: _dificultad,
                    decoration: const InputDecoration(
                      labelText: 'Dificultad',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(value: 1, child: Text('1 · Básico')),
                      DropdownMenuItem(value: 2, child: Text('2 · Elemental')),
                      DropdownMenuItem(value: 3, child: Text('3 · Intermedio')),
                      DropdownMenuItem(value: 4, child: Text('4 · Avanzado')),
                      DropdownMenuItem(value: 5, child: Text('5 · Experto')),
                    ],
                    onChanged: (value) {
                      if (value != null) setState(() => _dificultad = value);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _enunciado,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Enunciado',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _fragmento,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Fragmento SQL (opcional)',
                      hintText: 'SELECT * FROM estudiantes ___ nivel = 3;',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _tiempo,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Tiempo estimado (segundos)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _explicacion,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Explicación pedagógica',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _isOrder ? 'Bloques en orden correcto' : 'Opciones',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (!_isTrueFalse)
                        IconButton(
                          tooltip: 'Agregar',
                          onPressed: _addOption,
                          icon: const Icon(Icons.add_rounded),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _isOrder
                        ? 'El orden de esta lista será la respuesta correcta.'
                        : _isTrueFalse
                            ? 'Marca cuál de las dos es la correcta.'
                            : 'Marca la única opción correcta.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 10),
                  for (var i = 0; i < _options.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          if (_isOrder) ...[
                            IconButton(
                              onPressed: () => _moveOption(i, -1),
                              icon: const Icon(Icons.arrow_upward_rounded),
                              visualDensity: VisualDensity.compact,
                            ),
                            IconButton(
                              onPressed: () => _moveOption(i, 1),
                              icon: const Icon(Icons.arrow_downward_rounded),
                              visualDensity: VisualDensity.compact,
                            ),
                          ] else
                            Radio<int>(
                              value: i,
                              groupValue: _correctIndex,
                              onChanged: (value) => _selectCorrect(value ?? 0),
                            ),
                          Expanded(
                            child: TextField(
                              controller: _options[i].controller,
                              decoration: InputDecoration(
                                hintText: _isOrder
                                    ? 'Bloque ${i + 1}'
                                    : 'Opción ${i + 1}',
                                border: const OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          if (!_isTrueFalse)
                            IconButton(
                              onPressed: () => _removeOption(i),
                              icon: const Icon(Icons.close_rounded),
                              visualDensity: VisualDensity.compact,
                            ),
                        ],
                      ),
                    ),
                  if (_error != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _error!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            AnimatedBuilder(
              animation: Listenable.merge([
                _enunciado,
                _fragmento,
                _explicacion,
                for (final option in _options) option.controller,
              ]),
              builder: (context, _) {
                final options = [
                  for (var i = 0; i < _options.length; i++)
                    _PreviewOption(
                      text: _options[i].controller.text.trim(),
                      correct: _isOrder ? false : i == _correctIndex,
                    ),
                ];
                return _ExercisePreview(
                  tipo: _tipo,
                  dificultad: _dificultad,
                  enunciado: _enunciado.text.trim(),
                  fragmento: _fragmento.text.trim(),
                  explicacion: _explicacion.text.trim(),
                  opciones: options,
                );
              },
            ),
            const SizedBox(height: 16),
            PrimaryButton(
              label: _saving ? 'Guardando...' : 'Guardar ejercicio',
              onPressed: _saving ? null : _save,
            ),
          ],
        ),
      ),
    );
  }
}

class _PreviewOption {
  const _PreviewOption({required this.text, required this.correct});

  final String text;
  final bool correct;
}

class _ExercisePreview extends StatelessWidget {
  const _ExercisePreview({
    required this.tipo,
    required this.dificultad,
    required this.enunciado,
    required this.fragmento,
    required this.explicacion,
    required this.opciones,
  });

  final String tipo;
  final int dificultad;
  final String enunciado;
  final String fragmento;
  final String explicacion;
  final List<_PreviewOption> opciones;

  bool get _isOrder => tipo == 'ORDER_QUERY';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Vista previa',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              Text(
                'Así lo verá el estudiante',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            '${_typeLabel(tipo)} · Nivel $dificultad',
            style: theme.textTheme.labelMedium?.copyWith(
              color: scheme.primary,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            enunciado.isEmpty ? 'Escribe el enunciado...' : enunciado,
            style: theme.textTheme.titleMedium?.copyWith(
              color: enunciado.isEmpty
                  ? scheme.onSurfaceVariant
                  : scheme.onSurface,
              fontStyle: enunciado.isEmpty ? FontStyle.italic : null,
              height: 1.35,
            ),
          ),
          if (fragmento.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Text(
                  fragmento,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          for (var i = 0; i < opciones.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _PreviewOptionRow(
                index: i,
                option: opciones[i],
                isOrder: _isOrder,
              ),
            ),
          if (explicacion.isNotEmpty) ...[
            const Divider(height: 26),
            Text(
              'Explicación al responder',
              style: theme.textTheme.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            Text(explicacion, style: theme.textTheme.bodySmall),
          ],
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

class _PreviewOptionRow extends StatelessWidget {
  const _PreviewOptionRow({
    required this.index,
    required this.option,
    required this.isOrder,
  });

  final int index;
  final _PreviewOption option;
  final bool isOrder;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = option.text.isEmpty
        ? (isOrder ? 'Bloque ${index + 1}' : 'Opción ${index + 1}')
        : option.text;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: option.correct
            ? AppColors.success.withValues(alpha: 0.07)
            : scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        border: Border.all(
          color: option.correct
              ? AppColors.success.withValues(alpha: 0.45)
              : scheme.outlineVariant,
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 22,
            child: Text(
              isOrder ? '${index + 1}' : String.fromCharCode(65 + index),
              style: theme.textTheme.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodySmall?.copyWith(
                color: option.text.isEmpty
                    ? scheme.onSurfaceVariant
                    : scheme.onSurface,
                fontStyle: option.text.isEmpty ? FontStyle.italic : null,
              ),
            ),
          ),
          if (option.correct)
            Text(
              'Correcta',
              style: theme.textTheme.labelSmall?.copyWith(
                color: AppColors.successText(theme.brightness),
              ),
            ),
        ],
      ),
    );
  }
}
