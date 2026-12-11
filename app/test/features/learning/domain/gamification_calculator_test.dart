import 'package:flutter_test/flutter_test.dart';
import 'package:tutor_adaptativo_sabd/features/learning/domain/gamification_calculator.dart';

void main() {
  group('GamificationCalculator paridad con PostgreSQL', () {
    test('XP por acierto rápido, lento, error y repaso (50%)', () {
      // d=2, rápido -> 10 + 4 + 3 = 17
      expect(
        GamificationCalculator.xpForAttempt(
          isCorrect: true,
          difficulty: 2,
          responseTimeMs: 10000,
          expectedTimeMs: 30000,
          contexto: 'LECCION',
        ),
        17,
      );
      // d=2, lento -> 10 + 4 = 14
      expect(
        GamificationCalculator.xpForAttempt(
          isCorrect: true,
          difficulty: 2,
          responseTimeMs: 45000,
          expectedTimeMs: 30000,
          contexto: 'LECCION',
        ),
        14,
      );
      // d=2, rápido en REPASO -> 17 ~/ 2 = 8 (división entera igual que SQL)
      expect(
        GamificationCalculator.xpForAttempt(
          isCorrect: true,
          difficulty: 2,
          responseTimeMs: 10000,
          expectedTimeMs: 30000,
          contexto: 'REPASO',
        ),
        8,
      );
      // Error -> 0 XP
      expect(
        GamificationCalculator.xpForAttempt(
          isCorrect: false,
          difficulty: 5,
          responseTimeMs: 1000,
          expectedTimeMs: 30000,
          contexto: 'LECCION',
        ),
        0,
      );
    });

    test('Racha diaria usa zona horaria America/Caracas (UTC-4)', () {
      // 2026-12-10 23:30 UTC == 19:30 Caracas (día 10)
      final g1 = GamificationCalculator.evaluateAttempt(
        currentXpTotal: 0,
        currentStreak: 0,
        bestStreak: 0,
        lastPracticeDate: null,
        isCorrect: true,
        difficulty: 1,
        responseTimeMs: 5000,
        expectedTimeMs: 30000,
        contexto: 'LECCION',
        attemptUtc: DateTime.utc(2026, 12, 10, 23, 30),
      );
      expect(g1.rachaDiasActual, 1);
      expect(g1.ultimaFechaPractica, '2026-12-10');

      // 2026-12-11 01:30 UTC == 21:30 Caracas (sigue siendo día 10)
      final g2 = GamificationCalculator.evaluateAttempt(
        currentXpTotal: g1.xpTotal,
        currentStreak: g1.rachaDiasActual,
        bestStreak: g1.mejorRachaDias,
        lastPracticeDate: g1.ultimaFechaPractica,
        isCorrect: true,
        difficulty: 1,
        responseTimeMs: 5000,
        expectedTimeMs: 30000,
        contexto: 'LECCION',
        attemptUtc: DateTime.utc(2026, 12, 11, 1, 30),
      );
      expect(g2.rachaDiasActual, 1);
      expect(g2.ultimaFechaPractica, '2026-12-10');

      // 2026-12-11 04:30 UTC == 00:30 Caracas (día 11 -> racha sube a 2)
      final g3 = GamificationCalculator.evaluateAttempt(
        currentXpTotal: g2.xpTotal,
        currentStreak: g2.rachaDiasActual,
        bestStreak: g2.mejorRachaDias,
        lastPracticeDate: g2.ultimaFechaPractica,
        isCorrect: true,
        difficulty: 1,
        responseTimeMs: 5000,
        expectedTimeMs: 30000,
        contexto: 'LECCION',
        attemptUtc: DateTime.utc(2026, 12, 11, 4, 30),
      );
      expect(g3.rachaDiasActual, 2);
      expect(g3.mejorRachaDias, 2);
      expect(g3.ultimaFechaPractica, '2026-12-11');
    });
  });
}
