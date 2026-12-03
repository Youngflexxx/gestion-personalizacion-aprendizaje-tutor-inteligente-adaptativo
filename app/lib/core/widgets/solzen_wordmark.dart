import 'package:flutter/material.dart';

import '../../core/config/app_branding.dart';

/// Wordmark tipográfico de Solzen.
///
/// La marca se resuelve con la tipografía de display y un punto de color;
/// no depende de imágenes ni de iconos adicionales.
class SolzenWordmark extends StatelessWidget {
  const SolzenWordmark({
    this.fontSize = 24,
    this.color,
    this.showDot = true,
    super.key,
  });

  final double fontSize;
  final Color? color;
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final base = color ?? scheme.onSurface;
    return Semantics(
      label: AppBranding.appName,
      header: true,
      child: RichText(
        text: TextSpan(
          style: TextStyle(
            fontFamily: 'Fraunces',
            fontSize: fontSize,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.7,
            height: 1,
            color: base,
          ),
          children: [
            const TextSpan(text: AppBranding.appName),
            if (showDot)
              TextSpan(
                text: '.',
                style: TextStyle(color: scheme.primary.withValues(alpha: 0.9)),
              ),
          ],
        ),
      ),
    );
  }
}
