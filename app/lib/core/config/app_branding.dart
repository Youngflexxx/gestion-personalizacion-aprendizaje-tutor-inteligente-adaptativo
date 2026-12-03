/// Identidad centralizada del proyecto.
///
/// **Solzen** nace de la unión de *Solarium* y *Zenith*: la idea de que el
/// cielo también se puede alcanzar. El nombre comercial se define aquí y en
/// los metadatos de cada plataforma (Android, iOS y Web). El paquete Dart
/// conserva el identificador interno para no romper imports ni herramientas.
abstract final class AppBranding {
  static const String internalId = 'tutor_adaptativo_sabd';

  static const String appName = 'Solzen';

  /// Nombre de la etapa de desarrollo. Solo se muestra en «Acerca de».
  static const String betaName = 'Delta';

  static const String version = '0.4.0';

  static const int buildNumber = 4;

  static const String versionLabel = 'Versión $version · $betaName';

  static const String tagline = 'Aprende, refuerza y avanza';

  static const String shortDescription =
      'Lecciones cortas que se adaptan a tu ritmo, con repaso de lo que '
      'todavía se te resiste.';

  static const String academicTitle =
      'Gestión y Personalización del Aprendizaje en Aulas Multigrado o '
      'Numerosas mediante un Tutor Inteligente de Micro-Aprendizaje '
      'Adaptativo';

  static const String institution =
      'UNEFA — Núcleo Falcón, Extensión Punto Fijo';

  static const String subject =
      'Sistemas Administradores de Bases de Datos (SABD)';

  static const String demoAulaCode = 'SABD-2026-D2';

  static const String demoAulaName = 'SABD Sección D2';
}
