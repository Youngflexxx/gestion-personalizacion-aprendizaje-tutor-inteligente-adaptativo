import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/network/api_providers.dart';
import '../../../auth/presentation/providers/session_providers.dart';
import '../providers/subject_providers.dart';

/// Formulario amplio para crear una materia.
class SubjectFormSheet extends ConsumerStatefulWidget {
  const SubjectFormSheet({super.key});

  @override
  ConsumerState<SubjectFormSheet> createState() => _SubjectFormSheetState();
}

class _SubjectFormSheetState extends ConsumerState<SubjectFormSheet> {
  final _name = TextEditingController();
  final _code = TextEditingController();
  final _description = TextEditingController();
  final _period = TextEditingController(text: '2026-II');
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    _description.dispose();
    _period.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final perfil = ref.read(currentPerfilProvider);
    if (perfil == null) return;
    final name = _name.text.trim();
    final code = _code.text.trim().toUpperCase();
    if (name.length < 2 || code.length < 3) {
      setState(() => _error = 'Nombre y código son obligatorios.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(solzenApiProvider).crearMateria(
            docenteId: perfil.id,
            nombre: name,
            codigoAcceso: code,
            descripcion: _description.text.trim(),
            periodoAcademico: _period.text.trim(),
          );
      ref.invalidate(teacherSubjectsProvider);
      if (mounted) Navigator.pop(context);
    } on ApiException catch (error) {
      setState(() {
        _saving = false;
        _error = error.message;
      });
    } catch (error) {
      setState(() {
        _saving = false;
        _error = 'No se pudo crear la materia: $error';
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
        TextField(
          controller: _name,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Nombre de la materia',
            hintText: 'Sistemas Administradores de BD',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _code,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(
            labelText: 'Código de acceso',
            hintText: 'SABD-2026-D2',
            helperText: 'Tus estudiantes lo usan para unirse.',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _description,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Descripción (opcional)',
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _period,
          decoration: const InputDecoration(
            labelText: 'Periodo académico',
          ),
        ),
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
        FilledButton(
          onPressed: _saving ? null : _create,
          child: Text(_saving ? 'Creando...' : 'Crear materia'),
        ),
      ],
    );
  }
}
