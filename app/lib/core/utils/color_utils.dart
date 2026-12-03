import 'package:flutter/material.dart';

/// Convierte un color hexadecimal (`#RRGGBB`) en [Color].
Color colorFromHex(String value, Color fallback) {
  final clean = value.replaceAll('#', '').trim();
  if (clean.length != 6 && clean.length != 8) return fallback;
  final parsed = int.tryParse(clean, radix: 16);
  if (parsed == null) return fallback;
  if (clean.length == 6) return Color(0xFF000000 | parsed);
  return Color(parsed);
}
