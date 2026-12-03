import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/network/api_providers.dart';
import '../../../auth/presentation/providers/session_providers.dart';
import '../providers/subject_providers.dart';

/// Formulario amplio para crear módulos.
class ModuleFormSheet extends ConsumerStatefulWidget {
  const ModuleFormSheet({required this.materiaId, super.key});

  final int materiaId;

  @override
  ConsumerState<ModuleFormSheet> createState() => _ModuleFormSheetState();
}

class _ModuleFormSheetState extends ConsumerState<ModuleFormSheet> {
  final _title = TextEditingController();
  final _description = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _create({required bool another}) async {
    final perfil = ref.read(currentPerfilProvider);
    if (perfil == null) return;
    if (_title.text.trim().length < 2) {
      setState(() => _error = 'Escribe un título para el módulo.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(solzenApiProvider).crearModulo(
            materiaId: widget.materiaId,
            docenteId: perfil.id,
            titulo: _title.text.trim(),
            descripcion: _description.text.trim(),
          );
      ref.invalidate(subjectContentProvider(widget.materiaId));
      ref.invalidate(teacherSubjectsProvider);
      if (!mounted) return;
      if (another) {
        _title.clear();
        _description.clear();
        setState(() => _saving = false);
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
        _error = 'No se pudo crear el módulo: $error';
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
          controller: _title,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Título del módulo',
            hintText: 'Ej. Modelo Entidad-Relación',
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
        const SizedBox(height: 14),
        Text(
          'El módulo se agrega al final. Después puedes crear sus lecciones.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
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
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _saving ? null : () => _create(another: true),
                child: const Text('Crear y añadir otro'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                onPressed: _saving ? null : () => _create(another: false),
                child: Text(_saving ? 'Creando...' : 'Crear módulo'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
