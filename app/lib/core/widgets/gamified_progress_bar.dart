import 'package:flutter/material.dart';

/// Barra de progreso con animación suave entre valores.
class GamifiedProgressBar extends StatelessWidget {
  const GamifiedProgressBar({
    required this.value,
    this.height = 8,
    this.color,
    this.backgroundColor,
    super.key,
  });

  final double value;
  final double height;
  final Color? color;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final normalized = value.clamp(0.0, 1.0).toDouble();
    return Semantics(
      value: '${(normalized * 100).round()}%',
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: normalized),
        duration: const Duration(milliseconds: 560),
        curve: Curves.easeOutCubic,
        builder: (context, animated, _) {
          return ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: animated,
              minHeight: height,
              color: color ?? scheme.primary,
              backgroundColor:
                  backgroundColor ?? scheme.primary.withValues(alpha: 0.12),
            ),
          );
        },
      ),
    );
  }
}
