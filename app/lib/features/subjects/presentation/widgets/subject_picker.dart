import 'package:flutter/material.dart';

import '../../../../core/widgets/app_modal_sheet.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/materia.dart';

/// Selector de materia compacto que evita desbordes de texto.
class SubjectPicker extends StatelessWidget {
  const SubjectPicker({
    required this.subjects,
    required this.selectedId,
    required this.onChanged,
    super.key,
  });

  final List<Materia> subjects;
  final int selectedId;
  final ValueChanged<int> onChanged;

  Materia get _selected {
    for (final subject in subjects) {
      if (subject.id == selectedId) return subject;
    }
    return subjects.first;
  }

  Future<void> _pick(BuildContext context) async {
    final selected = await showAppModalSheet<int>(
      context,
      title: 'Elegir materia',
      subtitle: 'Tu progreso, fortalezas y repaso se calculan por materia.',
      builder: (sheetContext) {
        return Column(
          children: [
            for (final subject in subjects)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                title: Text(
                  subject.nombre,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  '${subject.codigoAcceso} · '
                  '${subject.estudiantesInscritos} estudiantes',
                ),
                trailing: subject.id == selectedId
                    ? const Text(
                        'Actual',
                        style: TextStyle(
                          color: AppColors.success,
                          fontWeight: FontWeight.w600,
                        ),
                      )
                    : null,
                onTap: () => Navigator.pop(sheetContext, subject.id),
              ),
          ],
        );
      },
    );
    if (selected != null) onChanged(selected);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final subject = _selected;
    return Material(
      color: scheme.surface,
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: InkWell(
        onTap: () => _pick(context),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            border: Border.all(color: scheme.outlineVariant),
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Materia',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      subject.nombre,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.expand_more_rounded,
                size: 20,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
