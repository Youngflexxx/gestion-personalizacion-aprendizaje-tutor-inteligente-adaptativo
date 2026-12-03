import 'package:flutter/material.dart';

import 'app_card.dart';

/// Tarjeta de consejo del tutor adaptativo.
class TutorTipCard extends StatelessWidget {
  const TutorTipCard({
    required this.tip,
    this.title = 'Consejo del tutor',
    this.icon = Icons.auto_awesome_rounded,
    super.key,
  });

  final String tip;
  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return AppCard(
      color: scheme.primary.withValues(alpha: 0.06),
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: scheme.primary, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  tip,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.45,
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

/// Consejo corto para la pantalla de inicio del estudiante.
String dailyTip() {
  const tips = [
    'Estudia en bloques de 5 minutos: la constancia vale más que una sesión larga.',
    'Antes de avanzar, revisa los fallos. El repaso está para eso.',
    'Explica la respuesta en voz baja: si puedes enseñarla, la entendiste.',
    'No temas fallar. Cada error ajusta la dificultad a tu ritmo.',
    'Alterna temas: tu cerebro aprende mejor cuando varía el contexto.',
  ];
  return tips[DateTime.now().day % tips.length];
}
