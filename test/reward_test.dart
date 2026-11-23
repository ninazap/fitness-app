import 'package:fitness_app/models.dart';
import 'package:fitness_app/reward.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Map<String, Checkin> checkins({Checkin? day, Checkin? next, String nextKey = '2026-11-23'}) => {
        if (day != null) '2026-11-22': day,
        if (next != null) nextKey: next,
      };

  test('завершённая тренировка с хорошим RPE и стабильным самочувствием даёт 1.0', () {
    final outcome = outcomeFor(
      date: '2026-11-22',
      chosenArm: 'strength',
      session: {
        'completed': true,
        'rpe': 6,
        'completed_exercises': 5,
        'total_exercises': 5,
      },
      checkins: checkins(
        day: Checkin(pain: 2, mood: 7, energy: 3),
        next: Checkin(pain: 2, mood: 7, energy: 3),
      ),
      now: DateTime(2026, 11, 23),
    );
    expect(outcome, isNotNull);
    expect(outcome!.followed, isTrue);
    expect(outcome.finalReward, isTrue);
    expect(outcome.reward, closeTo(1.0, 1e-6));
  });

  test('рост боли на следующий день снижает награду до completion+rpe', () {
    final outcome = outcomeFor(
      date: '2026-11-22',
      chosenArm: 'full_body_intense',
      session: {
        'completed': true,
        'rpe': 7,
        'completed_exercises': 4,
        'total_exercises': 4,
      },
      checkins: checkins(
        day: Checkin(pain: 2, mood: 7, energy: 4),
        next: Checkin(pain: 6, mood: 5, energy: 3),
      ),
      now: DateTime(2026, 11, 23),
    );
    expect(outcome, isNotNull);
    // completion 0.45 + rpe 0.20 + wellbeing 0 = 0.65
    expect(outcome!.reward, closeTo(0.65, 1e-6));
    expect(outcome.nextDay!['pain_delta'], 4);
  });

  test('прерванная тренировка даёт меньше награды', () {
    final outcome = outcomeFor(
      date: '2026-11-22',
      chosenArm: 'strength',
      session: {
        'completed': false,
        'rpe': 4,
        'completed_exercises': 2,
        'total_exercises': 5,
      },
      checkins: checkins(
        day: Checkin(pain: 2, mood: 7, energy: 3),
        next: Checkin(pain: 2, mood: 7, energy: 3),
      ),
      now: DateTime(2026, 11, 23),
    );
    expect(outcome!.followed, isTrue);
    expect(outcome.reward, lessThan(0.7));
  });

  test('рекомендацию не взяли — награда 0 после смены дня', () {
    final outcome = outcomeFor(
      date: '2026-11-22',
      chosenArm: 'strength',
      session: null,
      checkins: checkins(),
      now: DateTime(2026, 11, 23),
    );
    expect(outcome, isNotNull);
    expect(outcome!.followed, isFalse);
    expect(outcome.reward, 0.0);
  });

  test('сегодняшнее решение без сессии ещё не финальное', () {
    final outcome = outcomeFor(
      date: '2026-11-23',
      chosenArm: 'strength',
      session: null,
      checkins: const {},
      now: DateTime(2026, 11, 23, 20),
    );
    expect(outcome, isNull);
  });

  test('ждём чек-ин следующего дня, пока день не прошёл', () {
    final outcome = outcomeFor(
      date: '2026-11-22',
      chosenArm: 'strength',
      session: {
        'completed': true,
        'rpe': 6,
        'completed_exercises': 5,
        'total_exercises': 5,
      },
      checkins: checkins(day: Checkin(pain: 2)),
      now: DateTime(2026, 11, 23, 9),
    );
    expect(outcome, isNull);
  });

  test('нет чек-ина следующего дня — финальная награда без wellbeing', () {
    final outcome = outcomeFor(
      date: '2026-11-20',
      chosenArm: 'strength',
      session: {
        'completed': true,
        'rpe': 6,
        'completed_exercises': 5,
        'total_exercises': 5,
      },
      checkins: const {},
      now: DateTime(2026, 11, 23),
    );
    expect(outcome, isNotNull);
    expect(outcome!.finalReward, isTrue);
    expect(outcome.parts['wellbeing'], isNull);
    expect(outcome.reward, closeTo(1.0, 1e-6));
  });
}
