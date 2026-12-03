/// Ejercicio completo para el editor docente.
class OpcionDocente {
  const OpcionDocente({
    required this.id,
    required this.texto,
    required this.esCorrecta,
    required this.ordenCorrecto,
  });

  final int id;
  final String texto;
  final bool esCorrecta;
  final int? ordenCorrecto;

  factory OpcionDocente.fromJson(Map<String, dynamic> json) {
    return OpcionDocente(
      id: (json['id'] as num).toInt(),
      texto: json['texto_opcion'] as String,
      esCorrecta: json['es_correcta'] as bool? ?? false,
      ordenCorrecto: (json['orden_correcto'] as num?)?.toInt(),
    );
  }
}

class EjercicioDocente {
  const EjercicioDocente({
    required this.id,
    required this.leccionId,
    required this.tipo,
    required this.dificultad,
    required this.enunciado,
    required this.fragmento,
    required this.tiempoEstimadoSeg,
    required this.explicacion,
    required this.activo,
    required this.opciones,
  });

  final int id;
  final int leccionId;
  final String tipo;
  final int dificultad;
  final String enunciado;
  final String? fragmento;
  final int tiempoEstimadoSeg;
  final String explicacion;
  final bool activo;
  final List<OpcionDocente> opciones;

  factory EjercicioDocente.fromJson(Map<String, dynamic> json) {
    return EjercicioDocente(
      id: (json['id'] as num).toInt(),
      leccionId: (json['leccion_id'] as num).toInt(),
      tipo: json['tipo_ejercicio'] as String? ?? 'MULTIPLE_CHOICE',
      dificultad: (json['nivel_dificultad'] as num).toInt(),
      enunciado: json['enunciado'] as String,
      fragmento: json['fragmento_codigo'] as String?,
      tiempoEstimadoSeg: (json['tiempo_estimado_seg'] as num?)?.toInt() ?? 30,
      explicacion: json['explicacion_pedagogica'] as String? ?? '',
      activo: json['activo'] as bool? ?? true,
      opciones: (json['opciones'] as List<dynamic>? ?? const [])
          .map((item) => OpcionDocente.fromJson(item as Map<String, dynamic>))
          .toList(growable: false),
    );
  }
}
