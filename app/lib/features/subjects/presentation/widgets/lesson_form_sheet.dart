import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/network/api_providers.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../auth/presentation/providers/session_providers.dart';
import '../providers/subject_providers.dart';

/// Formulario amplio para crear lecciones sin salir del módulo.
class LessonFormSheet extends ConsumerStatefulWidget {
  const LessonFormSheet({
    required this.materiaId,
    required this.moduloId,
    required this.moduloTitulo,
    super.key,
  });

  final int materiaId;
  final int moduloId;
  final String moduloTitulo;

  @override
  ConsumerState<LessonFormSheet> createState() => _LessonFormSheetState();
}

class _LessonFormSheetState extends ConsumerState<LessonFormSheet> {
  final _title = TextEditingController();
  final _summary = TextEditingController();
  final _xp = TextEditingController(text: '20');
  bool _saving = false;
  String? _error;
  String? _success;

  @override
  void dispose() {
    _title.dispose();
    _summary.dispose();
    _xp.dispose();
    super.dispose();
  }

  Future<void> _create({required bool another}) async {
    final perfil = ref.read(currentPerfilProvider);
    if (perfil == null) return;
    final title = _title.text.trim();
    if (title.length < 2) {
      setState(() => _error = 'Escribe un título para la lección.');
      return;
    }
    final xp = int.tryParse(_xp.text.trim());
    if (xp == null || xp < 0) {
      setState(() => _error = 'El XP debe ser un número mayor o igual a 0.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
      _success = null;
    });

    try {
      await ref.read(solzenApiProvider).crearLeccion(
            moduloId: widget.moduloId,
            docenteId: perfil.id,
            titulo: title,
            resumenTeorico:
                _summary.text.trim().isEmpty ? null : _summary.text.trim(),
            xpRecompensa: xp,
          );
      ref.invalidate(subjectContentProvider(widget.materiaId));
      ref.invalidate(teacherSubjectsProvider);
      if (!mounted) return;
      if (another) {
        _title.clear();
        _summary.clear();
        _xp.text = '20';
        setState(() {
          _saving = false;
          _success = 'Lección creada. Puedes añadir la siguiente.';
        });
        FocusScope.of(context).requestFocus(FocusNode());
      } else {
        Navigator.pop(context);
      }
    } on ApiException catch (error) {
      setState(() {
        _saving = false;
        _error = error.message;
      });
    } catch (error) {
      setState(() {
        _saving = false;
        _error = 'No se pudo crear la lección: $error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Módulo: ${widget.moduloTitulo}',
          style: theme.textTheme.labelMedium?.copyWith(
            color: scheme.primary,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _title,
          autofocus: true,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: 'Título de la lección',
            hintText: 'Ej. Claves primarias y foráneas',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _summary,
          maxLines: 3,
          textInputAction: TextInputAction.newline,
          decoration: const InputDecoration(
            labelText: 'Resumen teórico (opcional)',
            hintText:
                'Una idea clave que el estudiante verá antes de practicar.',
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 150,
              child: TextField(
                controller: _xp,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'XP',
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'El XP se otorga al completar la lección.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          'La lección se agrega al final del módulo. Podrás crear sus '
          'ejercicios después.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        if (_success != null) ...[
          const SizedBox(height: 10),
          Text(
            _success!,
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.success,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(
            _error!,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.error,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _saving ? null : () => _create(another: true),
                child: const Text('Crear y añadir otra'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                onPressed: _saving ? null : () => _create(another: false),
                child: Text(_saving ? 'Creando...' : 'Crear lección'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
