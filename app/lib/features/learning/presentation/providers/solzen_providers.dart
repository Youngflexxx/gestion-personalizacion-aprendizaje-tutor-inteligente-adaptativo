import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_providers.dart';
import '../../../analytics/domain/analisis.dart';
import '../../../auth/presentation/providers/session_providers.dart';
import '../../../subjects/domain/ejercicio_docente.dart';
import '../../domain/sesion.dart';

/// XP, nivel y racha del estudiante actual.
final gamificationProvider = FutureProvider<GamificacionResumen>((ref) {
  final perfil = ref.watch(currentPerfilProvider);
  if (perfil == null) {
    return Future.value(
      const GamificacionResumen(
        xpTotal: 0,
        nivelActual: 1,
        rachaDiasActual: 0,
        mejorRachaDias: 0,
      ),
    );
  }
  return ref.watch(solzenApiProvider).gamificacion(perfil.id);
});

/// Sesión de una lección regular.
final lessonSessionProvider =
    FutureProvider.family<SesionLeccion, int>((ref, leccionId) {
  final perfil = ref.watch(currentPerfilProvider);
  if (perfil == null) {
    throw StateError('No hay un perfil activo.');
  }
  return ref.watch(solzenApiProvider).sesion(leccionId, perfil.id);
});

/// Fortalezas, debilidades y repaso pendiente de una materia.
final analysisProvider =
    FutureProvider.family<AnalisisEstudiante, int>((ref, materiaId) {
  final perfil = ref.watch(currentPerfilProvider);
  if (perfil == null) {
    throw StateError('No hay un perfil activo.');
  }
  return ref.watch(solzenApiProvider).analisis(
        estudianteId: perfil.id,
        materiaId: materiaId,
      );
});

/// Ejercicios fallados recurrentemente en una materia.
final reviewProvider =
    FutureProvider.family<RepasoEstudiante, int>((ref, materiaId) {
  final perfil = ref.watch(currentPerfilProvider);
  if (perfil == null) {
    throw StateError('No hay un perfil activo.');
  }
  return ref.watch(solzenApiProvider).repaso(
        estudianteId: perfil.id,
        materiaId: materiaId,
      );
});

/// Analítica de una materia para el docente actual.
final teacherAnalyticsProvider =
    FutureProvider.family<AnaliticaDocente, int>((ref, materiaId) {
  final perfil = ref.watch(currentPerfilProvider);
  if (perfil == null || !perfil.esDocente) {
    throw StateError('No hay un docente activo.');
  }
  return ref.watch(solzenApiProvider).analitica(
        materiaId: materiaId,
        docenteId: perfil.id,
      );
});

/// Ejercicios completos de una lección para el editor docente.
final lessonExercisesProvider =
    FutureProvider.family<List<EjercicioDocente>, int>((ref, leccionId) {
  final perfil = ref.watch(currentPerfilProvider);
  if (perfil == null || !perfil.esDocente) {
    throw StateError('No hay un docente activo.');
  }
  return ref.watch(solzenApiProvider).ejerciciosLeccion(
        leccionId: leccionId,
        docenteId: perfil.id,
      );
});
