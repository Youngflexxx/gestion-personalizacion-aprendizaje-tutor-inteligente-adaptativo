/// Perfil local de Solzen (docente o estudiante).
class Perfil {
  const Perfil({
    required this.id,
    required this.rolId,
    required this.rol,
    required this.nombreCompleto,
    required this.correo,
    required this.activo,
  });

  final int id;
  final int rolId;
  final String rol;
  final String nombreCompleto;
  final String correo;
  final bool activo;

  bool get esDocente => rol == 'DOCENTE' || rol == 'ADMIN';
  bool get esEstudiante => rol == 'ESTUDIANTE';

  String get nombreCorto {
    final parts = nombreCompleto.trim().split(RegExp(r'\s+'));
    return parts.isEmpty ? nombreCompleto : parts.first;
  }

  factory Perfil.fromJson(Map<String, dynamic> json) {
    return Perfil(
      id: (json['id'] as num).toInt(),
      rolId: (json['rol_id'] as num).toInt(),
      rol: json['rol'] as String? ?? 'ESTUDIANTE',
      nombreCompleto: json['nombre_completo'] as String,
      correo: json['correo'] as String? ?? '',
      activo: json['activo'] as bool? ?? true,
    );
  }
}
