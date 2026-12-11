import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_providers.dart';
import '../../../analytics/data/teacher_analytics_repository.dart';
import '../../../analytics/domain/analisis.dart';
import '../../../auth/presentation/providers/session_providers.dart';
import '../../../subjects/domain/ejercicio_docente.dart';
import '../../data/gamification_repository.dart';
import '../../data/learning_repository.dart';
import '../../domain/sesion.dart';

/// XP, nivel y racha del estudiante actual (con respaldo offline en Drift).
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
  return ref.watch(gamificationRepositoryProvider).getGamification(perfil.id);
});

/// Sesión de una lección regular (Offline-First en nativo).
final lessonSessionProvider =
    FutureProvider.family<SesionLeccion, int>((ref, leccionId) {
  final perfil = ref.watch(currentPerfilProvider);
  if (perfil == null) {
    throw StateError('No hay un perfil activo.');
  }
  return ref
      .watch(learningRepositoryProvider)
      .getLessonSession(leccionId, perfil.id);
});

/// Fortalezas, debilidades y repaso pendiente de una materia (Offline-First).
final analysisProvider =
    FutureProvider.family<AnalisisEstudiante, int>((ref, materiaId) {
  final perfil = ref.watch(currentPerfilProvider);
  if (perfil == null) {
    throw StateError('No hay un perfil activo.');
  }
  return ref.watch(learningRepositoryProvider).getStudentAnalysis(
        estudianteId: perfil.id,
        materiaId: materiaId,
      );
});

/// Ejercicios fallados recurrentemente en una materia (Offline-First).
final reviewProvider =
    FutureProvider.family<RepasoEstudiante, int>((ref, materiaId) {
  final perfil = ref.watch(currentPerfilProvider);
  if (perfil == null) {
    throw StateError('No hay un perfil activo.');
  }
  return ref.watch(learningRepositoryProvider).getStudentReview(
        estudianteId: perfil.id,
        materiaId: materiaId,
      );
});

/// Analítica de una materia para el docente actual (con caché offline de solo lectura).
final teacherAnalyticsProvider =
    FutureProvider.family<AnaliticaDocente, int>((ref, materiaId) {
  final perfil = ref.watch(currentPerfilProvider);
  if (perfil == null || !perfil.esDocente) {
    throw StateError('No hay un docente activo.');
  }
  return ref.watch(teacherAnalyticsRepositoryProvider).getAnalytics(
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
