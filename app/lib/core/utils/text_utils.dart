/// Etiquetas con concordancia singular/plural.
String daysLabel(int days) => '$days ${days == 1 ? 'día' : 'días'}';

String studentsLabel(int count) =>
    '$count ${count == 1 ? 'estudiante' : 'estudiantes'}';

String lessonsLabel(int count) =>
    '$count ${count == 1 ? 'lección' : 'lecciones'}';

String questionsLabel(int count) =>
    '$count ${count == 1 ? 'pregunta' : 'preguntas'}';

String learningStateLabel(String state) {
  return switch (state.toUpperCase()) {
    'DOMINADO' => 'Dominado',
    'BLOQUEADO' => 'Bloqueado',
    _ => 'En progreso',
  };
}
