import 'package:flutter/material.dart';

import '../../domain/sesion.dart';
import 'lesson_session_screen.dart';

/// Sesión de repaso con ejercicios previamente seleccionados.
class ReviewSessionScreen extends StatelessWidget {
  const ReviewSessionScreen({required this.sesion, super.key});

  final SesionLeccion sesion;

  @override
  Widget build(BuildContext context) {
    return SessionView(sesion: sesion);
  }
}
