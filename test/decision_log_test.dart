import 'dart:convert';
import 'dart:io';

import 'package:fitness_app/app_state.dart';
import 'package:fitness_app/decision_log.dart';
import 'package:fitness_app/models.dart';
import 'package:fitness_app/persistence.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('shadow-решение логируется один раз и получает исход сессии', () async {
    await Store.clear();
    final app = AppState();
    await app.init();
    expect(app.catalog, isNotEmpty, reason: 'каталог должен загрузиться из assets');
    expect(app.policy, isNotNull, reason: 'assets/policy.json должен загрузиться и пройти checksum');
    expect(app.setRecMode('shadow'), isNull, reason: 'тест проверяет именно shadow-логирование');

    app.onboarded = true;
    app.name = 'Тест';
    app.level = 'intermediate';
    app.equipment = {'none'};
    app.cycleLength = 28;
    app.periodLength = 5;
    final today = DateTime.now();
    app.periods = [
      PeriodEntry(
        start: dateKey(today.subtract(const Duration(days: 13))),
        end: dateKey(today.subtract(const Duration(days: 9))),
      ),
    ];
    app.checkins.clear();
    app.updateCheckin(today, Checkin(sleep: 7.5, stress: 3, energy: 3, pain: 2, mood: 7));

    final rec = app.recommendation;
    expect(rec, isNotNull);

    // Повторный вызов на том же контексте не должен размножать лог.
    app.logRecommendation(rec!);
    app.logRecommendation(rec);
    expect(app.decisions, hasLength(1));

    final entry = app.decisions.first;
    expect(entry.chosenArm, rec.arm);
    expect(entry.allowedArms, rec.allowedArms);
    expect(entry.mode, 'shadow');
    expect(entry.policyChosenArm, isNotNull);
    expect(entry.allowedArms, contains(entry.policyChosenArm));
    expect(entry.propensity, 1.0);
    expect(
      entry.scores.keys.toSet(),
      {
        'recovery',
        'mobility',
        'light_strength_lower',
        'cardio_moderate',
        'strength',
        'full_body_intense',
      },
    );

    app.addSession(
      workout: rec.workout,
      startedAt: today.subtract(const Duration(minutes: 20)),
      rpe: 5,
      completedExercises: 4,
      completed: true,
    );
    expect(app.decisions.first.session, isNotNull);
    expect(app.decisions.first.session!['completed'], isTrue);
    expect(app.decisions.first.session!['total_exercises'], greaterThan(0));
    // Награда финализируется только после чек-ина следующего дня.
    expect(app.decisions.first.outcome, isNull);

    final export = jsonDecode(app.exportDecisionsJson()) as Map<String, dynamic>;
    expect(export['schema'], 1);
    expect(export['policy_version'], app.policy!.version);
    expect(export['rec_mode'], 'shadow');
    expect(export.containsKey('consent_version'), isTrue);
    final decisions = (export['decisions'] as List).cast<Map<String, dynamic>>();
    expect(decisions, hasLength(1));
    for (final key in [
      'id',
      'date',
      'mode',
      'context',
      'allowed_arms',
      'chosen_arm',
      'scores',
      'source',
      'policy_version',
      'filters_version',
      'propensity',
      'session',
      'outcome',
    ]) {
      expect(decisions.first.containsKey(key), isTrue, reason: key);
    }
    final context = decisions.first['context'] as Map<String, dynamic>;
    for (final key in [
      'phase',
      'cycle_day',
      'cycle_length',
      'pain',
      'mood',
      'energy',
      'stress',
      'sleep',
      'goal',
      'cycle_regularity',
    ]) {
      expect(context.containsKey(key), isTrue, reason: 'context.$key');
    }

    // Даём отработать таймеру отложенного сохранения, чтобы не оставлять
    // висящий Timer после теста.
    await app.flush();
  });

  test('исход решения финализируется чек-ином следующего дня', () async {
    await Store.clear();
    final app = AppState();
    await app.init();
    final today = DateTime.now();
    final yesterday = today.subtract(const Duration(days: 1));
    app.checkins.clear();
    app.decisions.insert(
      0,
      DecisionEntry(
        id: 'e2e-1',
        date: dateKey(yesterday),
        mode: 'shadow',
        context: {
          'phase': 'luteal',
          'cycle_day': 20,
          'cycle_length': 28,
          'pain': 3,
          'mood': 6,
          'energy': 3,
          'stress': 3,
          'sleep': 7.0,
          'delayed': 0,
          'session_today': false,
          'days_since_session': 2,
          'checkin_present': true,
          'level': 'intermediate',
          'goal': 'tone',
          'cycle_regularity': 'unknown',
          'equipment': ['none'],
        },
        allowedArms: const ['recovery', 'mobility', 'strength'],
        chosenArm: 'strength',
        policyChosenArm: 'strength',
        scores: const {'recovery': 0.4, 'mobility': 0.45, 'strength': 0.6},
        source: 'rules',
        policyVersion: 1,
        filtersVersion: 1,
        propensity: 1.0,
        session: const {
          'completed': true,
          'rpe': 6,
          'completed_exercises': 5,
          'total_exercises': 5,
        },
      ),
    );
    app.updateCheckin(yesterday, Checkin(pain: 3, mood: 6, energy: 3, sleep: 7.0, stress: 3));
    app.updateCheckin(today, Checkin(pain: 2, mood: 7, energy: 3, sleep: 7.5, stress: 3));

    final entry = app.decisions.firstWhere((item) => item.id == 'e2e-1');
    expect(entry.outcome, isNotNull);
    expect(entry.outcome!['final'], isTrue);
    expect(entry.outcome!['followed'], isTrue);
    final reward = (entry.outcome!['reward'] as num).toDouble();
    expect(reward, greaterThan(0.5));
    expect(reward, lessThanOrEqualTo(1.0));

    // Контракт с Python-тренером: кладём лог в build/, оттуда его забирает
    // end-to-end прогон (run_all.py -> ingest_app_logs.py).
    final outDir = Directory('build/ml_stand');
    outDir.createSync(recursive: true);
    File('${outDir.path}/app_decisions.json').writeAsStringSync(app.exportDecisionsJson());
    await app.flush();
  });
}
