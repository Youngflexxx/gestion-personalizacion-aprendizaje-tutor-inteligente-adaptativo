import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_providers.dart';
import '../../../auth/presentation/providers/session_providers.dart';
import '../../domain/materia.dart';

/// Materias inscritas por el estudiante actual.
final studentSubjectsProvider = FutureProvider<List<Materia>>((ref) {
  final perfil = ref.watch(currentPerfilProvider);
  if (perfil == null) return Future.value(const <Materia>[]);
  return ref.watch(solzenApiProvider).materias(estudianteId: perfil.id);
});

/// Materias creadas por el docente actual.
final teacherSubjectsProvider = FutureProvider<List<Materia>>((ref) {
  final perfil = ref.watch(currentPerfilProvider);
  if (perfil == null) return Future.value(const <Materia>[]);
  return ref.watch(solzenApiProvider).materias(docenteId: perfil.id);
});

/// Contenido (módulos/lecciones) de una materia.
final subjectContentProvider =
    FutureProvider.family<ContenidoMateria, int>((ref, materiaId) {
  final perfil = ref.watch(currentPerfilProvider);
  return ref
      .watch(solzenApiProvider)
      .contenido(materiaId, usuarioId: perfil?.id);
});
