import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/session_providers.dart';
import '../../data/subject_repository.dart';
import '../../domain/materia.dart';

/// Materias inscritas por el estudiante actual (Offline-First en nativo).
final studentSubjectsProvider = FutureProvider<List<Materia>>((ref) {
  final perfil = ref.watch(currentPerfilProvider);
  if (perfil == null) return Future.value(const <Materia>[]);
  return ref.watch(subjectRepositoryProvider).getStudentSubjects(perfil.id);
});

/// Materias creadas por el docente actual (caché de lectura offline en nativo).
final teacherSubjectsProvider = FutureProvider<List<Materia>>((ref) {
  final perfil = ref.watch(currentPerfilProvider);
  if (perfil == null) return Future.value(const <Materia>[]);
  return ref.watch(subjectRepositoryProvider).getTeacherSubjects(perfil.id);
});

/// Contenido (módulos/lecciones) de una materia.
final subjectContentProvider =
    FutureProvider.family<ContenidoMateria, int>((ref, materiaId) {
  final perfil = ref.watch(currentPerfilProvider);
  return ref
      .watch(subjectRepositoryProvider)
      .getSubjectContent(materiaId, usuarioId: perfil?.id);
});
