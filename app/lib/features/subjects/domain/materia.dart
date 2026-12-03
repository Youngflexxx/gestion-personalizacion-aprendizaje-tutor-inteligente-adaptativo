/// Materia creada por un docente.
class Materia {
  const Materia({
    required this.id,
    required this.docenteId,
    required this.docenteNombre,
    required this.nombre,
    required this.descripcion,
    required this.codigoAcceso,
    required this.periodoAcademico,
    required this.icono,
    required this.color,
    required this.activa,
    required this.estudiantesInscritos,
    required this.dominioPromedio,
    required this.estudiantesActivosHoy,
    required this.totalIntentos,
    required this.porcentajeAcierto,
  });

  final int id;
  final int docenteId;
  final String? docenteNombre;
  final String nombre;
  final String descripcion;
  final String codigoAcceso;
  final String periodoAcademico;
  final String icono;
  final String color;
  final bool activa;
  final int estudiantesInscritos;
  final double dominioPromedio;
  final int estudiantesActivosHoy;
  final int totalIntentos;
  final double porcentajeAcierto;

  factory Materia.fromJson(Map<String, dynamic> json) {
    return Materia(
      id: (json['id'] as num).toInt(),
      docenteId: (json['docente_id'] as num).toInt(),
      docenteNombre: json['docente_nombre'] as String?,
      nombre: json['nombre'] as String,
      descripcion: json['descripcion'] as String? ?? '',
      codigoAcceso: json['codigo_acceso'] as String? ?? '',
      periodoAcademico: json['periodo_academico'] as String? ?? '',
      icono: json['icono'] as String? ?? 'menu_book',
      color: json['color'] as String? ?? '#5A5BD6',
      activa: json['activa'] as bool? ?? true,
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

/// Lección dentro de una materia, con su estado para un estudiante.
class LeccionResumen {
  const LeccionResumen({
    required this.id,
    required this.moduloId,
    required this.titulo,
    required this.resumenTeorico,
    required this.orden,
    required this.xpRecompensa,
    required this.totalEjercicios,
    required this.correctos,
    required this.completada,
    required this.bloqueada,
  });

  final int id;
  final int moduloId;
  final String titulo;
  final String? resumenTeorico;
  final int orden;
  final int xpRecompensa;
  final int totalEjercicios;
  final int correctos;
  final bool completada;
  final bool bloqueada;

  double get progreso {
    if (totalEjercicios == 0) return 0;
    return (correctos / totalEjercicios).clamp(0, 1);
  }

  factory LeccionResumen.fromJson(Map<String, dynamic> json) {
    return LeccionResumen(
      id: (json['id'] as num).toInt(),
      moduloId: (json['modulo_id'] as num).toInt(),
      titulo: json['titulo'] as String,
      resumenTeorico: json['resumen_teorico'] as String?,
      orden: (json['orden'] as num).toInt(),
      xpRecompensa: (json['xp_recompensa'] as num).toInt(),
      totalEjercicios: (json['total_ejercicios'] as num?)?.toInt() ?? 0,
      correctos: (json['correctos'] as num?)?.toInt() ?? 0,
      completada: json['completada'] as bool? ?? false,
      bloqueada: json['bloqueada'] as bool? ?? false,
    );
  }
}

/// Módulo con sus lecciones y el progreso del estudiante.
class ModuloContenido {
  const ModuloContenido({
    required this.id,
    required this.materiaId,
    required this.titulo,
    required this.descripcion,
    required this.orden,
    required this.icono,
    required this.nivelDominio,
    required this.dificultadActual,
    required this.estado,
    required this.lecciones,
  });

  final int id;
  final int materiaId;
  final String titulo;
  final String descripcion;
  final int orden;
  final String icono;
  final double nivelDominio;
  final int dificultadActual;
  final String estado;
  final List<LeccionResumen> lecciones;

  bool get completado =>
      lecciones.isNotEmpty && lecciones.every((leccion) => leccion.completada);

  factory ModuloContenido.fromJson(Map<String, dynamic> json) {
    final lessons = (json['lecciones'] as List<dynamic>? ?? const [])
        .map((item) => LeccionResumen.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
    return ModuloContenido(
      id: (json['id'] as num).toInt(),
      materiaId: (json['materia_id'] as num).toInt(),
      titulo: json['titulo'] as String,
      descripcion: json['descripcion'] as String? ?? '',
      orden: (json['orden'] as num).toInt(),
      icono: json['icono'] as String? ?? 'layers',
      nivelDominio: (json['nivel_dominio'] as num?)?.toDouble() ?? 20,
      dificultadActual: (json['dificultad_actual'] as num?)?.toInt() ?? 1,
      estado: json['estado'] as String? ?? 'EN_PROGRESO',
      lecciones: lessons,
    );
  }
}

/// Contenido completo de una materia para la ruta de aprendizaje.
class ContenidoMateria {
  const ContenidoMateria({required this.materia, required this.modulos});

  final Materia materia;
  final List<ModuloContenido> modulos;

  factory ContenidoMateria.fromJson(Map<String, dynamic> json) {
    return ContenidoMateria(
      materia: Materia.fromJson(json['materia'] as Map<String, dynamic>),
      modulos: (json['modulos'] as List<dynamic>? ?? const [])
          .map((item) => ModuloContenido.fromJson(item as Map<String, dynamic>))
          .toList(growable: false),
    );
  }
}
