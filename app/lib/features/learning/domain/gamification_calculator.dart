import '../../adaptive_engine/domain/adaptive_calculator.dart';

/// Resultado del cálculo local de gamificación tras un intento.
/// Espejo exacto de `fn_procesar_intento_adaptativo` en PostgreSQL.
class GamificationUpdate {
  const GamificationUpdate({
    required this.xpGanado,
    required this.xpTotal,
    required this.nivelActual,
    required this.rachaDiasActual,
    required this.mejorRachaDias,
    required this.ultimaFechaPractica,
  });

  final int xpGanado;
  final int xpTotal;
  final int nivelActual;
  final int rachaDiasActual;
  final int mejorRachaDias;
  final String ultimaFechaPractica;
}

/// Motor puro de gamificación (XP, nivel y racha diaria en zona America/Caracas).
abstract final class GamificationCalculator {
  /// Venezuela (America/Caracas) es UTC-4 fijo sin horario de verano.
  static const Duration _caracasOffset = Duration(hours: -4);

  /// XP otorgado por intento (espejo del trigger SQL).
  static int xpForAttempt({
    required bool isCorrect,
    required int difficulty,
    required int responseTimeMs,
    required int expectedTimeMs,
    required String contexto,
  }) {
    if (!isCorrect) return 0;
    final d = AdaptiveCalculator.clampDifficulty(difficulty);
    var xp = 10 + (2 * d) + (responseTimeMs <= expectedTimeMs ? 3 : 0);
    if (contexto == 'REPASO') {
      xp = xp ~/ 2;
    }
    return xp;
  }

  static int levelForXp(int xpTotal) {
    final safe = xpTotal < 0 ? 0 : xpTotal;
    return 1 + (safe ~/ 100);
  }

  /// Fecha local en formato YYYY-MM-DD según `America/Caracas` (UTC-4).
  static String caracasDateString(DateTime utc) {
    final local = utc.toUtc().add(_caracasOffset);
    final y = local.year.toString().padLeft(4, '0');
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static DateTime? _parseDate(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final parts = raw.split('T').first.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime.utc(y, m, d);
  }

  /// Calcula el nuevo estado de gamificación tras un intento.
  static GamificationUpdate evaluateAttempt({
    required int currentXpTotal,
    required int currentStreak,
    required int bestStreak,
    required String? lastPracticeDate,
    required bool isCorrect,
    required int difficulty,
    required int responseTimeMs,
    required int expectedTimeMs,
    required String contexto,
    required DateTime attemptUtc,
  }) {
    final xp = xpForAttempt(
      isCorrect: isCorrect,
      difficulty: difficulty,
      responseTimeMs: responseTimeMs,
      expectedTimeMs: expectedTimeMs,
      contexto: contexto,
    );

    final todayStr = caracasDateString(attemptUtc);
    final today = _parseDate(todayStr)!;
    final last = _parseDate(lastPracticeDate);

    int nextStreak;
    String nextLastDateStr;
    if (last == null) {
      nextStreak = 1;
      nextLastDateStr = todayStr;
    } else {
      final diffDays = today.difference(last).inDays;
      if (diffDays == 0) {
        nextStreak = currentStreak < 1 ? 1 : currentStreak;
        nextLastDateStr = todayStr;
      } else if (diffDays == 1) {
        nextStreak = currentStreak + 1;
        nextLastDateStr = todayStr;
      } else if (diffDays > 1) {
        nextStreak = 1;
        nextLastDateStr = todayStr;
      } else {
        // Intento histórico fuera de orden: no reducimos la racha.
        nextStreak = currentStreak < 1 ? 1 : currentStreak;
        nextLastDateStr = lastPracticeDate!;
      }
    }

    final nextXpTotal = currentXpTotal + xp;
    final nextLevel = levelForXp(nextXpTotal);
    final nextBest = nextStreak > bestStreak ? nextStreak : bestStreak;

    return GamificationUpdate(
      xpGanado: xp,
      xpTotal: nextXpTotal,
      nivelActual: nextLevel,
      rachaDiasActual: nextStreak,
      mejorRachaDias: nextBest,
      ultimaFechaPractica: nextLastDateStr,
    );
  }
}
