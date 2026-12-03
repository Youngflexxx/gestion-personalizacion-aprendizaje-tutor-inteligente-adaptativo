import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/analytics/presentation/screens/teacher_analytics_screen.dart';
import '../../features/auth/presentation/providers/session_providers.dart';
import '../../features/auth/presentation/screens/splash_screen.dart';
import '../../features/auth/presentation/screens/welcome_screen.dart';
import '../../features/learning/domain/sesion.dart';
import '../../features/learning/presentation/screens/lesson_session_screen.dart';
import '../../features/learning/presentation/screens/review_session_screen.dart';
import '../../features/learning/presentation/screens/session_summary_screen.dart';
import '../../features/settings/presentation/screens/server_settings_screen.dart';
import '../../features/subjects/domain/ejercicio_docente.dart';
import '../../features/subjects/presentation/screens/exercise_editor_screen.dart';
import '../../features/subjects/presentation/screens/lesson_editor_screen.dart';
import '../../features/subjects/presentation/screens/module_path_screen.dart';
import '../../features/subjects/presentation/screens/student_home_screen.dart';
import '../../features/subjects/presentation/screens/subject_editor_screen.dart';
import '../../features/subjects/presentation/screens/subject_screen.dart';
import '../../features/subjects/presentation/screens/teacher_home_screen.dart';
import 'route_error_screen.dart';

/// Router con guardas de sesión y rol.
final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);

  ref.listen<SessionState>(sessionProvider, (previous, next) {
    refresh.value++;
  });

  final router = GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) {
      final session = ref.read(sessionProvider);
      final path = state.matchedLocation;

      if (session.loading) {
        return path == '/splash' ? null : '/splash';
      }

      if (session.perfil == null) {
        if (path == '/bienvenida' || path == '/servidor') return null;
        return '/bienvenida';
      }

      final esDocente = session.perfil!.esDocente;
      if (path == '/splash' || path == '/bienvenida') {
        return esDocente ? '/docente' : '/estudiante';
      }
      if (!esDocente && path.startsWith('/docente')) return '/estudiante';
      if (esDocente && path.startsWith('/estudiante')) return '/docente';
      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/bienvenida',
        builder: (context, state) => const WelcomeScreen(),
      ),
      GoRoute(
        path: '/servidor',
        builder: (context, state) => const ServerSettingsScreen(),
      ),
      GoRoute(
        path: '/estudiante',
        builder: (context, state) => const StudentHomeScreen(),
        routes: [
          GoRoute(
            path: 'materia/:materiaId',
            builder: (context, state) {
              final materiaId =
                  int.tryParse(state.pathParameters['materiaId'] ?? '') ?? 0;
              return SubjectScreen(materiaId: materiaId);
            },
            routes: [
              GoRoute(
                path: 'modulo/:moduloId',
                builder: (context, state) {
                  final materiaId =
                      int.tryParse(state.pathParameters['materiaId'] ?? '') ??
                          0;
                  final moduloId =
                      int.tryParse(state.pathParameters['moduloId'] ?? '') ?? 0;
                  return ModulePathScreen(
                    materiaId: materiaId,
                    moduloId: moduloId,
                  );
                },
                routes: [
                  GoRoute(
                    path: 'leccion/:leccionId',
                    builder: (context, state) {
                      final materiaId = int.tryParse(
                            state.pathParameters['materiaId'] ?? '',
                          ) ??
                          0;
                      final moduloId = int.tryParse(
                            state.pathParameters['moduloId'] ?? '',
                          ) ??
                          0;
                      final leccionId = int.tryParse(
                            state.pathParameters['leccionId'] ?? '',
                          ) ??
                          0;
                      return LessonSessionScreen(
                        materiaId: materiaId,
                        moduloId: moduloId,
                        leccionId: leccionId,
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: 'resumen',
            builder: (context, state) {
              final extra = state.extra;
              return SessionSummaryScreen(
                args: extra is SummaryArgs ? extra : null,
              );
            },
          ),
          GoRoute(
            path: 'repaso/sesion',
            builder: (context, state) {
              final extra = state.extra;
              if (extra is SesionLeccion) {
                return ReviewSessionScreen(sesion: extra);
              }
              return const RouteErrorScreen(
                message: 'No encontramos los ejercicios de repaso.',
              );
            },
          ),
        ],
      ),
      GoRoute(
        path: '/docente',
        builder: (context, state) => const TeacherHomeScreen(),
        routes: [
          GoRoute(
            path: 'materia/:materiaId',
            builder: (context, state) {
              final materiaId =
                  int.tryParse(state.pathParameters['materiaId'] ?? '') ?? 0;
              return SubjectEditorScreen(materiaId: materiaId);
            },
          ),
          GoRoute(
            path: 'materia/:materiaId/analitica',
            builder: (context, state) {
              final materiaId =
                  int.tryParse(state.pathParameters['materiaId'] ?? '') ?? 0;
              return TeacherAnalyticsScreen(materiaId: materiaId);
            },
          ),
          GoRoute(
            path: 'leccion/:leccionId',
            builder: (context, state) {
              final leccionId =
                  int.tryParse(state.pathParameters['leccionId'] ?? '') ?? 0;
              return LessonEditorScreen(leccionId: leccionId);
            },
          ),
          GoRoute(
            path: 'leccion/:leccionId/ejercicio/:ejercicioId',
            builder: (context, state) {
              final leccionId =
                  int.tryParse(state.pathParameters['leccionId'] ?? '') ?? 0;
              final ejercicioId = int.tryParse(
                    state.pathParameters['ejercicioId'] ?? '',
                  ) ??
                  0;
              final extra = state.extra;
              return ExerciseEditorScreen(
                leccionId: leccionId,
                ejercicioId: ejercicioId,
                initial: extra is EjercicioDocente ? extra : null,
              );
            },
          ),
        ],
      ),
    ],
    errorBuilder: (context, state) => RouteErrorScreen(
      message: state.error?.toString() ?? 'La ruta solicitada no existe.',
    ),
  );

  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });

  return router;
});
