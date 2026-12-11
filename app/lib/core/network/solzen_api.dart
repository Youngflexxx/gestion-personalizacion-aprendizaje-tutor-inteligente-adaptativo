import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../features/analytics/domain/analisis.dart';
import '../../features/auth/domain/perfil.dart';
import '../../features/learning/domain/sesion.dart';
import '../../features/subjects/domain/ejercicio_docente.dart';
import '../../features/subjects/domain/materia.dart';
import 'api_exception.dart';

/// Cliente HTTP de la API local de Solzen.
class SolzenApi {
  SolzenApi({required String baseUrl, http.Client? client})
      : baseUrl = baseUrl.endsWith('/')
            ? baseUrl.substring(0, baseUrl.length - 1)
            : baseUrl,
        _client = client ?? http.Client();

  final String baseUrl;
  final http.Client _client;

  Uri _uri(String path, [Map<String, dynamic>? query]) {
    final params = <String, String>{};
    query?.forEach((key, value) {
      if (value != null) params[key] = value.toString();
    });
    return Uri.parse('$baseUrl$path').replace(
      queryParameters: params.isEmpty ? null : params,
    );
  }

  Future<dynamic> _request(
    String method,
    String path, {
    Map<String, dynamic>? query,
    Object? body,
  }) async {
    final uri = _uri(path, query);
    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    };
    try {
      late http.Response response;
      final encoded = body == null ? null : jsonEncode(body);
      switch (method) {
        case 'GET':
          response = await _client.get(uri, headers: headers).timeout(
                const Duration(seconds: 8),
              );
        case 'POST':
          response =
              await _client.post(uri, headers: headers, body: encoded).timeout(
                    const Duration(seconds: 8),
                  );
        case 'PUT':
          response =
              await _client.put(uri, headers: headers, body: encoded).timeout(
                    const Duration(seconds: 8),
                  );
        case 'DELETE':
          response = await _client.delete(uri, headers: headers).timeout(
                const Duration(seconds: 8),
              );
        default:
          throw ApiException('Método HTTP no soportado: $method');
      }

      final text = utf8.decode(response.bodyBytes);
      dynamic decoded;
      if (text.isNotEmpty) {
        try {
          decoded = jsonDecode(text);
        } catch (_) {
          decoded = text;
        }
      }

      if (response.statusCode >= 400) {
        final detail = decoded is Map<String, dynamic>
            ? decoded['detail']?.toString()
            : null;
        throw ApiException(
          detail ?? 'El servidor respondió ${response.statusCode}.',
          statusCode: response.statusCode,
        );
      }
      return decoded;
    } on TimeoutException {
      throw const ApiException(
        'El servidor tardó demasiado en responder. Revisa que esté activo.',
      );
    } on http.ClientException catch (error) {
      throw ApiException(
        'No se pudo conectar con el servidor (${error.message}). '
        'Revisa la configuración de red.',
      );
    }
  }

  Future<Map<String, dynamic>> health() async {
    final data = await _request('GET', '/api/health');
    return data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> syncPull({
    required int usuarioId,
    required Map<int, int> versiones,
    required int cursorIntentos,
  }) async {
    final data = await _request('POST', '/api/sync/pull', body: {
      'usuario_id': usuarioId,
      'versiones': {
        for (final entry in versiones.entries) entry.key.toString(): entry.value,
      },
      'cursor_intentos': cursorIntentos,
    });
    return data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> syncPush({
    required int usuarioId,
    required String instanciaId,
    required List<Map<String, dynamic>> ops,
  }) async {
    final data = await _request('POST', '/api/sync/push', body: {
      'usuario_id': usuarioId,
      'instancia_id': instanciaId,
      'ops': ops,
    });
    return data as Map<String, dynamic>;
  }

  // -------------------------------------------------------------------------
  // Perfiles
  // -------------------------------------------------------------------------
  Future<List<Perfil>> perfiles({String? rol}) async {
    final data = await _request(
      'GET',
      '/api/perfiles',
      query: {'rol': rol},
    ) as List<dynamic>;
    return data
        .map((item) => Perfil.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  Future<Perfil> crearPerfil({
    required String nombreCompleto,
    required String rol,
  }) async {
    final data = await _request('POST', '/api/perfiles', body: {
      'nombre_completo': nombreCompleto,
      'rol': rol,
    }) as Map<String, dynamic>;
    return Perfil.fromJson(data);
  }

  Future<Perfil> perfil(int id) async {
    final data =
        await _request('GET', '/api/perfiles/$id') as Map<String, dynamic>;
    return Perfil.fromJson(data);
  }

  Future<GamificacionResumen> gamificacion(int estudianteId) async {
    final data = await _request(
      'GET',
      '/api/estudiantes/$estudianteId/gamificacion',
    ) as Map<String, dynamic>;
    return GamificacionResumen.fromJson(data);
  }

  // -------------------------------------------------------------------------
  // Materias
  // -------------------------------------------------------------------------
  Future<List<Materia>> materias({int? docenteId, int? estudianteId}) async {
    final data = await _request(
      'GET',
      '/api/materias',
      query: {
        'docente_id': docenteId,
        'estudiante_id': estudianteId,
      },
    ) as List<dynamic>;
    return data
        .map((item) => Materia.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  Future<Materia> crearMateria({
    required int docenteId,
    required String nombre,
    required String codigoAcceso,
    String descripcion = '',
    String periodoAcademico = '',
    String icono = 'menu_book',
    String color = '#5A5BD6',
  }) async {
    final data = await _request('POST', '/api/materias', body: {
      'docente_id': docenteId,
      'nombre': nombre,
      'codigo_acceso': codigoAcceso,
      'descripcion': descripcion,
      'periodo_academico': periodoAcademico,
      'icono': icono,
      'color': color,
    }) as Map<String, dynamic>;
    return Materia.fromJson(data);
  }

  Future<Materia> unirse({
    required int estudianteId,
    required String codigoAcceso,
  }) async {
    final data = await _request('POST', '/api/materias/unirse', body: {
      'estudiante_id': estudianteId,
      'codigo_acceso': codigoAcceso,
    }) as Map<String, dynamic>;
    return Materia.fromJson(data);
  }

  Future<ContenidoMateria> contenido(int materiaId, {int? usuarioId}) async {
    final data = await _request(
      'GET',
      '/api/materias/$materiaId/contenido',
      query: {'usuario_id': usuarioId ?? 0},
    ) as Map<String, dynamic>;
    return ContenidoMateria.fromJson(data);
  }

  // -------------------------------------------------------------------------
  // Aprendizaje
  // -------------------------------------------------------------------------
  Future<SesionLeccion> sesion(int leccionId, int usuarioId) async {
    final data = await _request(
      'GET',
      '/api/lecciones/$leccionId/sesion',
      query: {'usuario_id': usuarioId},
    ) as Map<String, dynamic>;
    return SesionLeccion.fromJson(data);
  }

  Future<ResultadoIntento> registrarIntento({
    required int usuarioId,
    required int ejercicioId,
    required String sesionId,
    required int tiempoRespuestaMs,
    required String contexto,
    int? opcionId,
    List<int>? ordenOpciones,
  }) async {
    final data = await _request('POST', '/api/intentos', body: {
      'usuario_id': usuarioId,
      'ejercicio_id': ejercicioId,
      'sesion_id': sesionId,
      'contexto': contexto,
      'tiempo_respuesta_ms': tiempoRespuestaMs,
      'opcion_id': opcionId,
      'orden_opciones': ordenOpciones,
    }) as Map<String, dynamic>;
    return ResultadoIntento.fromJson(data);
  }

  Future<ResumenSesion> finalizarSesion({
    required String sesionId,
    required int usuarioId,
    required int leccionId,
    required String contexto,
    required int vidasRestantes,
  }) async {
    final data = await _request(
      'POST',
      '/api/sesiones/$sesionId/finalizar',
      body: {
        'usuario_id': usuarioId,
        'leccion_id': leccionId,
        'contexto': contexto,
        'vidas_restantes': vidasRestantes,
      },
    ) as Map<String, dynamic>;
    return ResumenSesion.fromJson(data);
  }

  Future<ResumenSesion> finalizarRepaso({
    required String sesionId,
    required int usuarioId,
    required int vidasRestantes,
  }) async {
    final data = await _request(
      'POST',
      '/api/sesiones/$sesionId/finalizar-repaso',
      body: {
        'usuario_id': usuarioId,
        'vidas_restantes': vidasRestantes,
      },
    ) as Map<String, dynamic>;
    return ResumenSesion.fromJson(data);
  }

  Future<AnalisisEstudiante> analisis({
    required int estudianteId,
    required int materiaId,
  }) async {
    final data = await _request(
      'GET',
      '/api/estudiantes/$estudianteId/analisis',
      query: {'materia_id': materiaId},
    ) as Map<String, dynamic>;
    return AnalisisEstudiante.fromJson(data);
  }

  Future<RepasoEstudiante> repaso({
    required int estudianteId,
    required int materiaId,
    int limit = 7,
  }) async {
    final data = await _request(
      'GET',
      '/api/estudiantes/$estudianteId/repaso',
      query: {'materia_id': materiaId, 'limit': limit},
    ) as Map<String, dynamic>;
    return RepasoEstudiante.fromJson(data);
  }

  // -------------------------------------------------------------------------
  // Docente: contenido
  // -------------------------------------------------------------------------
  Future<List<EjercicioDocente>> ejerciciosLeccion({
    required int leccionId,
    required int docenteId,
  }) async {
    final data = await _request(
      'GET',
      '/api/lecciones/$leccionId/ejercicios',
      query: {'docente_id': docenteId},
    ) as List<dynamic>;
    return data
        .map((item) => EjercicioDocente.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  Future<ModuloContenido> crearModulo({
    required int materiaId,
    required int docenteId,
    required String titulo,
    String descripcion = '',
    String icono = 'layers',
  }) async {
    final data = await _request(
      'POST',
      '/api/materias/$materiaId/modulos',
      query: {'docente_id': docenteId},
      body: {
        'titulo': titulo,
        'descripcion': descripcion,
        'icono': icono,
      },
    ) as Map<String, dynamic>;
    return ModuloContenido.fromJson(data);
  }

  Future<LeccionResumen> crearLeccion({
    required int moduloId,
    required int docenteId,
    required String titulo,
    String? resumenTeorico,
    int xpRecompensa = 20,
  }) async {
    final data = await _request(
      'POST',
      '/api/modulos/$moduloId/lecciones',
      query: {'docente_id': docenteId},
      body: {
        'titulo': titulo,
        'resumen_teorico': resumenTeorico,
        'xp_recompensa': xpRecompensa,
      },
    ) as Map<String, dynamic>;
    return LeccionResumen.fromJson(data);
  }

  Future<EjercicioDocente> crearEjercicio({
    required int leccionId,
    required int docenteId,
    required String tipo,
    required int dificultad,
    required String enunciado,
    required String explicacion,
    String? fragmento,
    int tiempoEstimadoSeg = 30,
    required List<Map<String, dynamic>> opciones,
  }) async {
    final data = await _request(
      'POST',
      '/api/lecciones/$leccionId/ejercicios',
      query: {'docente_id': docenteId},
      body: {
        'tipo_ejercicio': tipo,
        'nivel_dificultad': dificultad,
        'enunciado': enunciado,
        'fragmento_codigo': fragmento,
        'tiempo_estimado_seg': tiempoEstimadoSeg,
        'explicacion_pedagogica': explicacion,
        'opciones': opciones,
      },
    ) as Map<String, dynamic>;
    return EjercicioDocente.fromJson(data);
  }

  Future<EjercicioDocente> actualizarEjercicio({
    required int ejercicioId,
    required int docenteId,
    required String tipo,
    required int dificultad,
    required String enunciado,
    required String explicacion,
    String? fragmento,
    int tiempoEstimadoSeg = 30,
    required List<Map<String, dynamic>> opciones,
  }) async {
    final data = await _request(
      'PUT',
      '/api/ejercicios/$ejercicioId',
      query: {'docente_id': docenteId},
      body: {
        'tipo_ejercicio': tipo,
        'nivel_dificultad': dificultad,
        'enunciado': enunciado,
        'fragmento_codigo': fragmento,
        'tiempo_estimado_seg': tiempoEstimadoSeg,
        'explicacion_pedagogica': explicacion,
        'opciones': opciones,
      },
    ) as Map<String, dynamic>;
    return EjercicioDocente.fromJson(data);
  }

  Future<void> eliminarEjercicio({
    required int ejercicioId,
    required int docenteId,
  }) async {
    await _request(
      'DELETE',
      '/api/ejercicios/$ejercicioId',
      query: {'docente_id': docenteId},
    );
  }

  Future<Map<String, dynamic>> analiticaRaw({
    required int materiaId,
    required int docenteId,
  }) async {
    final data = await _request(
      'GET',
      '/api/materias/$materiaId/analitica',
      query: {'docente_id': docenteId},
    ) as Map<String, dynamic>;
    return data;
  }

  Future<AnaliticaDocente> analitica({
    required int materiaId,
    required int docenteId,
  }) async {
    final data = await analiticaRaw(materiaId: materiaId, docenteId: docenteId);
    return AnaliticaDocente.fromJson(data);
  }
}
