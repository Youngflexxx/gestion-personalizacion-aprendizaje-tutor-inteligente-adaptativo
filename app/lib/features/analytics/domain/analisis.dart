import '../../learning/domain/sesion.dart';

/// Estadísticas de una lección para un estudiante.
class LeccionAnalisis {
  const LeccionAnalisis({
    required this.leccionId,
    required this.leccionTitulo,
    required this.moduloId,
    required this.moduloTitulo,
    required this.totalIntentos,
    required this.correctos,
    required this.errores,
    required this.porcentajeAcierto,
    required this.ultimoIntento,
    required this.ultimoEsCorrecto,
  });

  final int leccionId;
  final String leccionTitulo;
  final int moduloId;
  final String moduloTitulo;
  final int totalIntentos;
  final int correctos;
  final int errores;
  final double porcentajeAcierto;
  final String? ultimoIntento;
  final bool ultimoEsCorrecto;

  factory LeccionAnalisis.fromJson(Map<String, dynamic> json) {
    return LeccionAnalisis(
      leccionId: (json['leccion_id'] as num).toInt(),
      leccionTitulo: json['leccion_titulo'] as String? ?? '',
      moduloId: (json['modulo_id'] as num).toInt(),
      moduloTitulo: json['modulo_titulo'] as String? ?? '',
      totalIntentos: (json['total_intentos'] as num?)?.toInt() ?? 0,
      correctos: (json['correctos'] as num?)?.toInt() ?? 0,
      errores: (json['errores'] as num?)?.toInt() ?? 0,
      porcentajeAcierto: (json['porcentaje_acierto'] as num?)?.toDouble() ?? 0,
      ultimoIntento: json['ultimo_intento'] as String?,
      ultimoEsCorrecto: json['ultimo_es_correcto'] as bool? ?? false,
    );
  }
}

class AnalisisEstudiante {
  const AnalisisEstudiante({
    required this.estudianteId,
    required this.materiaId,
    required this.dominioPromedio,
    required this.fortalezas,
    required this.debilidades,
    required this.repasoPendiente,
  });

  final int estudianteId;
  final int materiaId;
  final double dominioPromedio;
  final List<LeccionAnalisis> fortalezas;
  final List<LeccionAnalisis> debilidades;
  final int repasoPendiente;

  bool get tieneDebilidades => debilidades.isNotEmpty;

  factory AnalisisEstudiante.fromJson(Map<String, dynamic> json) {
    List<LeccionAnalisis> parseList(dynamic value) {
      return (value as List<dynamic>? ?? const [])
          .map((item) => LeccionAnalisis.fromJson(item as Map<String, dynamic>))
          .toList(growable: false);
    }

    return AnalisisEstudiante(
      estudianteId: (json['estudiante_id'] as num).toInt(),
      materiaId: (json['materia_id'] as num).toInt(),
      dominioPromedio: (json['dominio_promedio'] as num?)?.toDouble() ?? 0,
      fortalezas: parseList(json['fortalezas']),
      debilidades: parseList(json['debilidades']),
      repasoPendiente: (json['repaso_pendiente'] as num?)?.toInt() ?? 0,
    );
  }
}

class RepasoEstudiante {
  const RepasoEstudiante({
    required this.materiaId,
    required this.titulo,
    required this.ejercicios,
    this.materiaNombre = '',
  });

  final int materiaId;
  final String titulo;
  final List<EjercicioSesion> ejercicios;
  final String materiaNombre;

  bool get vacio => ejercicios.isEmpty;

  factory RepasoEstudiante.fromJson(Map<String, dynamic> json) {
    return RepasoEstudiante(
      materiaId: (json['materia_id'] as num).toInt(),
      materiaNombre: json['materia_nombre'] as String? ?? '',
      titulo: json['titulo'] as String? ?? 'Repaso personalizado',
      ejercicios: (json['ejercicios'] as List<dynamic>? ?? const [])
          .map((item) => EjercicioSesion.fromJson(item as Map<String, dynamic>))
          .toList(growable: false),
    );
  }
}

class KpiMateria {
  const KpiMateria({
    required this.estudiantesInscritos,
    required this.dominioPromedio,
    required this.estudiantesActivosHoy,
    required this.totalIntentos,
    required this.porcentajeAcierto,
  });

  final int estudiantesInscritos;
  final double dominioPromedio;
  final int estudiantesActivosHoy;
  final int totalIntentos;
  final double porcentajeAcierto;

  factory KpiMateria.fromJson(Map<String, dynamic> json) {
    return KpiMateria(
      estudiantesInscritos:
          (json['estudiantes_inscritos'] as num?)?.toInt() ?? 0,
      dominioPromedio: (json['dominio_promedio'] as num?)?.toDouble() ?? 0,
      estudiantesActivosHoy:
          (json['estudiantes_activos_hoy'] as num?)?.toInt() ?? 0,
      totalIntentos: (json['total_intentos'] as num?)?.toInt() ?? 0,
      porcentajeAcierto: (json['porcentaje_acierto'] as num?)?.toDouble() ?? 0,
    );
  }
}

class Deficiencia {
  const Deficiencia({
    required this.moduloId,
    required this.moduloTitulo,
    required this.leccionId,
    required this.leccionTitulo,
    required this.totalIntentos,
    required this.totalErrores,
    required this.porcentajeError,
    required this.tiempoPromedioSeg,
  });

  final int moduloId;
  final String moduloTitulo;
  final int leccionId;
  final String leccionTitulo;
  final int totalIntentos;
  final int totalErrores;
  final double porcentajeError;
  final double tiempoPromedioSeg;

  factory Deficiencia.fromJson(Map<String, dynamic> json) {
    return Deficiencia(
      moduloId: (json['modulo_id'] as num).toInt(),
      moduloTitulo: json['modulo_titulo'] as String? ?? '',
      leccionId: (json['leccion_id'] as num).toInt(),
      leccionTitulo: json['leccion_titulo'] as String? ?? '',
      totalIntentos: (json['total_intentos'] as num?)?.toInt() ?? 0,
      totalErrores: (json['total_errores'] as num?)?.toInt() ?? 0,
      porcentajeError: (json['porcentaje_error'] as num?)?.toDouble() ?? 0,
      tiempoPromedioSeg: (json['tiempo_promedio_seg'] as num?)?.toDouble() ?? 0,
    );
  }
}

class EstudianteSemaforo {
  const EstudianteSemaforo({
    required this.estudianteId,
    required this.nombreCompleto,
    required this.dominioPromedio,
    required this.xpTotal,
    required this.rachaDias,
    required this.categoria,
  });

  final int estudianteId;
  final String nombreCompleto;
  final double dominioPromedio;
  final int xpTotal;
  final int rachaDias;
  final String categoria;

  bool get rezago => categoria == 'REZAGO';
  bool get avanzado => categoria == 'AVANZADO';

  factory EstudianteSemaforo.fromJson(Map<String, dynamic> json) {
    return EstudianteSemaforo(
      estudianteId: (json['estudiante_id'] as num).toInt(),
      nombreCompleto: json['nombre_completo'] as String? ?? '',
      dominioPromedio: (json['dominio_promedio'] as num?)?.toDouble() ?? 0,
      xpTotal: (json['xp_total'] as num?)?.toInt() ?? 0,
      rachaDias: (json['racha_dias'] as num?)?.toInt() ?? 0,
      categoria: json['categoria_rendimiento'] as String? ?? 'EN_PROGRESO',
    );
  }
}

class AnaliticaDocente {
  const AnaliticaDocente({
    required this.materiaId,
    required this.kpis,
    required this.deficiencias,
    required this.semaforo,
    this.desdeCache = false,
    this.obtenidoEn,
  });

  final int materiaId;
  final KpiMateria? kpis;
  final List<Deficiencia> deficiencias;
  final List<EstudianteSemaforo> semaforo;
  final bool desdeCache;
  final String? obtenidoEn;

  factory AnaliticaDocente.fromJson(
    Map<String, dynamic> json, {
    bool desdeCache = false,
    String? obtenidoEn,
  }) {
    final kpiJson = json['kpis'];
    return AnaliticaDocente(
      materiaId: (json['materia_id'] as num).toInt(),
      kpis:
          kpiJson is Map<String, dynamic> ? KpiMateria.fromJson(kpiJson) : null,
      deficiencias: (json['deficiencias'] as List<dynamic>? ?? const [])
          .map((item) => Deficiencia.fromJson(item as Map<String, dynamic>))
          .toList(growable: false),
      semaforo: (json['semaforo'] as List<dynamic>? ?? const [])
          .map((item) =>
              EstudianteSemaforo.fromJson(item as Map<String, dynamic>))
          .toList(growable: false),
      desdeCache: desdeCache,
      obtenidoEn: obtenidoEn,
    );
  }
}
