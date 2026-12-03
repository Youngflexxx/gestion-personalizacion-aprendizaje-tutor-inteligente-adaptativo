/// Modelos de la sesión de aprendizaje y del resumen.
class OpcionSesion {
  const OpcionSesion({required this.id, required this.texto});

  final int id;
  final String texto;

  factory OpcionSesion.fromJson(Map<String, dynamic> json) {
    return OpcionSesion(
      id: (json['id'] as num).toInt(),
      texto: json['texto_opcion'] as String,
    );
  }
}

class EjercicioSesion {
  const EjercicioSesion({
    required this.id,
    required this.leccionId,
    required this.tipo,
    required this.dificultad,
    required this.enunciado,
    required this.fragmento,
    required this.tiempoEstimadoSeg,
    required this.opciones,
    this.errores,
    this.totalIntentos,
  });

  final int id;
  final int leccionId;
  final String tipo;
  final int dificultad;
  final String enunciado;
  final String? fragmento;
  final int tiempoEstimadoSeg;
  final List<OpcionSesion> opciones;
  final int? errores;
  final int? totalIntentos;

  bool get esOrdenar => tipo == 'ORDER_QUERY';
  bool get esVerdaderoFalso => tipo == 'TRUE_FALSE';

  factory EjercicioSesion.fromJson(Map<String, dynamic> json) {
    return EjercicioSesion(
      id: (json['id'] as num).toInt(),
      leccionId: (json['leccion_id'] as num).toInt(),
      tipo: json['tipo_ejercicio'] as String? ?? 'MULTIPLE_CHOICE',
      dificultad: (json['nivel_dificultad'] as num).toInt(),
      enunciado: json['enunciado'] as String,
      fragmento: json['fragmento_codigo'] as String?,
      tiempoEstimadoSeg: (json['tiempo_estimado_seg'] as num?)?.toInt() ?? 30,
      opciones: (json['opciones'] as List<dynamic>? ?? const [])
          .map((item) => OpcionSesion.fromJson(item as Map<String, dynamic>))
          .toList(growable: false),
      errores: (json['errores'] as num?)?.toInt(),
      totalIntentos: (json['total_intentos'] as num?)?.toInt(),
    );
  }
}

class LeccionSesion {
  const LeccionSesion({
    required this.id,
    required this.moduloId,
    required this.titulo,
    required this.resumenTeorico,
    required this.orden,
    required this.xpRecompensa,
  });

  final int id;
  final int moduloId;
  final String titulo;
  final String? resumenTeorico;
  final int orden;
  final int xpRecompensa;

  factory LeccionSesion.fromJson(Map<String, dynamic> json) {
    return LeccionSesion(
      id: (json['id'] as num).toInt(),
      moduloId: (json['modulo_id'] as num).toInt(),
      titulo: json['titulo'] as String,
      resumenTeorico: json['resumen_teorico'] as String?,
      orden: (json['orden'] as num?)?.toInt() ?? 0,
      xpRecompensa: (json['xp_recompensa'] as num?)?.toInt() ?? 0,
    );
  }
}

class SesionLeccion {
  const SesionLeccion({
    required this.leccion,
    required this.materiaId,
    required this.moduloId,
    required this.dominioActual,
    required this.dificultadObjetivo,
    required this.refuerzo,
    required this.ejercicios,
    this.materiaNombre = '',
    this.esRepaso = false,
    this.tituloRepaso,
  });

  final LeccionSesion? leccion;
  final int materiaId;
  final String materiaNombre;
  final int moduloId;
  final double dominioActual;
  final int dificultadObjetivo;
  final bool refuerzo;
  final List<EjercicioSesion> ejercicios;
  final bool esRepaso;
  final String? tituloRepaso;

  String get titulo => esRepaso
      ? (tituloRepaso ?? 'Repaso personalizado')
      : (leccion?.titulo ?? 'Lección');

  factory SesionLeccion.fromJson(Map<String, dynamic> json) {
    final lessonJson = json['leccion'];
    return SesionLeccion(
      leccion: lessonJson is Map<String, dynamic>
          ? LeccionSesion.fromJson(lessonJson)
          : null,
      materiaId: (json['materia_id'] as num).toInt(),
      materiaNombre: json['materia_nombre'] as String? ?? '',
      moduloId: (json['modulo_id'] as num).toInt(),
      dominioActual: (json['dominio_actual'] as num?)?.toDouble() ?? 20,
      dificultadObjetivo: (json['dificultad_objetivo'] as num?)?.toInt() ?? 1,
      refuerzo: json['refuerzo'] as bool? ?? false,
      ejercicios: (json['ejercicios'] as List<dynamic>? ?? const [])
          .map((item) => EjercicioSesion.fromJson(item as Map<String, dynamic>))
          .toList(growable: false),
    );
  }

  factory SesionLeccion.repaso({
    required int materiaId,
    required String titulo,
    required List<EjercicioSesion> ejercicios,
    String materiaNombre = '',
  }) {
    return SesionLeccion(
      leccion: null,
      materiaId: materiaId,
      materiaNombre: materiaNombre,
      moduloId: 0,
      dominioActual: 20,
      dificultadObjetivo: 2,
      refuerzo: true,
      ejercicios: ejercicios,
      esRepaso: true,
      tituloRepaso: titulo,
    );
  }
}

class ProgresoResumen {
  const ProgresoResumen({
    required this.nivelDominio,
    required this.dificultadActual,
    required this.rachaErroresConsecutivos,
    required this.estado,
  });

  final double nivelDominio;
  final int dificultadActual;
  final int rachaErroresConsecutivos;
  final String estado;

  factory ProgresoResumen.fromJson(Map<String, dynamic> json) {
    return ProgresoResumen(
      nivelDominio: (json['nivel_dominio'] as num?)?.toDouble() ?? 0,
      dificultadActual: (json['dificultad_actual'] as num?)?.toInt() ?? 1,
      rachaErroresConsecutivos:
          (json['racha_errores_consecutivos'] as num?)?.toInt() ?? 0,
      estado: json['estado'] as String? ?? 'EN_PROGRESO',
    );
  }
}

class GamificacionResumen {
  const GamificacionResumen({
    required this.xpTotal,
    required this.nivelActual,
    required this.rachaDiasActual,
    required this.mejorRachaDias,
  });

  final int xpTotal;
  final int nivelActual;
  final int rachaDiasActual;
  final int mejorRachaDias;

  factory GamificacionResumen.fromJson(Map<String, dynamic> json) {
    return GamificacionResumen(
      xpTotal: (json['xp_total'] as num?)?.toInt() ?? 0,
      nivelActual: (json['nivel_actual'] as num?)?.toInt() ?? 1,
      rachaDiasActual: (json['racha_dias_actual'] as num?)?.toInt() ?? 0,
      mejorRachaDias: (json['mejor_racha_dias'] as num?)?.toInt() ?? 0,
    );
  }
}

class DecisionAdaptativa {
  const DecisionAdaptativa({
    required this.deltaDominio,
    required this.dominioActual,
    required this.dificultadObjetivo,
    required this.erroresConsecutivos,
    required this.refuerzo,
    required this.xpGanado,
  });

  final double deltaDominio;
  final double dominioActual;
  final int dificultadObjetivo;
  final int erroresConsecutivos;
  final bool refuerzo;
  final int xpGanado;

  factory DecisionAdaptativa.fromJson(Map<String, dynamic> json) {
    return DecisionAdaptativa(
      deltaDominio: (json['delta_dominio'] as num?)?.toDouble() ?? 0,
      dominioActual: (json['dominio_actual'] as num?)?.toDouble() ?? 0,
      dificultadObjetivo: (json['dificultad_objetivo'] as num?)?.toInt() ?? 1,
      erroresConsecutivos: (json['errores_consecutivos'] as num?)?.toInt() ?? 0,
      refuerzo: json['refuerzo'] as bool? ?? false,
      xpGanado: (json['xp_ganado'] as num?)?.toInt() ?? 0,
    );
  }
}

class ResultadoIntento {
  const ResultadoIntento({
    required this.esCorrecto,
    required this.explicacion,
    required this.respuestaCorrecta,
    required this.decision,
    required this.progreso,
    required this.gamificacion,
  });

  final bool esCorrecto;
  final String explicacion;
  final String respuestaCorrecta;
  final DecisionAdaptativa decision;
  final ProgresoResumen progreso;
  final GamificacionResumen gamificacion;

  factory ResultadoIntento.fromJson(Map<String, dynamic> json) {
    return ResultadoIntento(
      esCorrecto: json['es_correcto'] as bool? ?? false,
      explicacion: json['explicacion'] as String? ?? '',
      respuestaCorrecta: json['respuesta_correcta'] as String? ?? '',
      decision: DecisionAdaptativa.fromJson(
        json['decision'] as Map<String, dynamic>? ?? const {},
      ),
      progreso: ProgresoResumen.fromJson(
        json['progreso'] as Map<String, dynamic>? ?? const {},
      ),
      gamificacion: GamificacionResumen.fromJson(
        json['gamificacion'] as Map<String, dynamic>? ?? const {},
      ),
    );
  }
}

class IntentoResumen {
  const IntentoResumen({
    required this.ejercicioId,
    required this.enunciado,
    required this.esCorrecto,
    required this.tiempoRespuestaMs,
    required this.dificultad,
    required this.explicacion,
    required this.respuestaCorrecta,
  });

  final int ejercicioId;
  final String enunciado;
  final bool esCorrecto;
  final int tiempoRespuestaMs;
  final int dificultad;
  final String explicacion;
  final String respuestaCorrecta;

  factory IntentoResumen.fromJson(Map<String, dynamic> json) {
    return IntentoResumen(
      ejercicioId: (json['ejercicio_id'] as num).toInt(),
      enunciado: json['enunciado'] as String? ?? '',
      esCorrecto: json['es_correcto'] as bool? ?? false,
      tiempoRespuestaMs: (json['tiempo_respuesta_ms'] as num?)?.toInt() ?? 0,
      dificultad: (json['dificultad_al_momento'] as num?)?.toInt() ?? 1,
      explicacion: json['explicacion'] as String? ?? '',
      respuestaCorrecta: json['respuesta_correcta'] as String? ?? '',
    );
  }
}

class InsigniaResumen {
  const InsigniaResumen({
    required this.id,
    required this.codigo,
    required this.nombre,
    required this.descripcion,
    required this.icono,
  });

  final int id;
  final String codigo;
  final String nombre;
  final String descripcion;
  final String icono;

  factory InsigniaResumen.fromJson(Map<String, dynamic> json) {
    return InsigniaResumen(
      id: (json['id'] as num).toInt(),
      codigo: json['codigo'] as String? ?? '',
      nombre: json['nombre'] as String? ?? '',
      descripcion: json['descripcion'] as String? ?? '',
      icono: json['icono'] as String? ?? 'military_tech',
    );
  }
}

class ResumenSesion {
  const ResumenSesion({
    required this.sesionId,
    required this.leccion,
    required this.materiaId,
    required this.materiaNombre,
    required this.leccionCompletada,
    required this.xpSesion,
    required this.xpBonus,
    required this.xpTotal,
    required this.respuestasTotales,
    required this.respuestasCorrectas,
    required this.dominioAntes,
    required this.dominioDespues,
    required this.dificultadAntes,
    required this.dificultadDespues,
    required this.vidasRestantes,
    required this.intentos,
    required this.nuevasInsignias,
    required this.gamificacion,
    this.usuarioId = 0,
    this.guardadoPendiente = false,
  });

  final String sesionId;
  final int usuarioId;
  final LeccionSesion? leccion;
  final int materiaId;
  final String materiaNombre;
  final bool leccionCompletada;
  final int xpSesion;
  final int xpBonus;
  final int xpTotal;
  final int respuestasTotales;
  final int respuestasCorrectas;
  final double dominioAntes;
  final double dominioDespues;
  final int dificultadAntes;
  final int dificultadDespues;
  final int vidasRestantes;
  final List<IntentoResumen> intentos;
  final List<InsigniaResumen> nuevasInsignias;
  final GamificacionResumen gamificacion;
  final bool guardadoPendiente;

  double get precision =>
      respuestasTotales == 0 ? 0 : respuestasCorrectas / respuestasTotales;
  double get deltaDominio => dominioDespues - dominioAntes;
  List<IntentoResumen> get fallos =>
      intentos.where((intento) => !intento.esCorrecto).toList(growable: false);

  factory ResumenSesion.fromJson(Map<String, dynamic> json) {
    final lessonJson = json['leccion'];
    final materiaJson = json['materia'] as Map<String, dynamic>? ?? const {};
    return ResumenSesion(
      sesionId: json['sesion_id'] as String? ?? '',
      usuarioId: (json['usuario_id'] as num?)?.toInt() ?? 0,
      leccion: lessonJson is Map<String, dynamic>
          ? LeccionSesion.fromJson(lessonJson)
          : null,
      materiaId: (materiaJson['id'] as num?)?.toInt() ?? 0,
      materiaNombre: materiaJson['nombre'] as String? ?? '',
      leccionCompletada: json['leccion_completada'] as bool? ?? false,
      xpSesion: (json['xp_sesion'] as num?)?.toInt() ?? 0,
      xpBonus: (json['xp_bonus'] as num?)?.toInt() ?? 0,
      xpTotal: (json['xp_total'] as num?)?.toInt() ?? 0,
      respuestasTotales: (json['respuestas_totales'] as num?)?.toInt() ?? 0,
      respuestasCorrectas: (json['respuestas_correctas'] as num?)?.toInt() ?? 0,
      dominioAntes: (json['dominio_antes'] as num?)?.toDouble() ?? 0,
      dominioDespues: (json['dominio_despues'] as num?)?.toDouble() ?? 0,
      dificultadAntes: (json['dificultad_antes'] as num?)?.toInt() ?? 1,
      dificultadDespues: (json['dificultad_despues'] as num?)?.toInt() ?? 1,
      vidasRestantes: (json['vidas_restantes'] as num?)?.toInt() ?? 0,
      intentos: (json['intentos'] as List<dynamic>? ?? const [])
          .map((item) => IntentoResumen.fromJson(item as Map<String, dynamic>))
          .toList(growable: false),
      nuevasInsignias: (json['nuevas_insignias'] as List<dynamic>? ?? const [])
          .map((item) => InsigniaResumen.fromJson(item as Map<String, dynamic>))
          .toList(growable: false),
      gamificacion: GamificacionResumen.fromJson(
        json['gamificacion'] as Map<String, dynamic>? ?? const {},
      ),
    );
  }
}
