import 'dart:convert';
import 'dart:io';

import 'package:fitness_app/app_state.dart';
import 'package:fitness_app/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('shadow-решение логируется один раз и получает исход сессии', () async {
    final app = AppState();
    await app.init();
    expect(app.catalog, isNotEmpty, reason: 'каталог должен загрузиться из assets');
    expect(app.policy, isNotNull, reason: 'assets/policy.json должен загрузиться и пройти checksum');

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

    final export = jsonDecode(app.exportDecisionsJson()) as Map<String, dynamic>;
    expect(export['schema'], 1);
    expect(export['policy_version'], app.policy!.version);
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
    ]) {
      expect(decisions.first.containsKey(key), isTrue, reason: key);
    }
    final context = decisions.first['context'] as Map<String, dynamic>;
    for (final key in ['phase', 'cycle_day', 'cycle_length', 'pain', 'mood', 'energy', 'stress', 'sleep']) {
      expect(context.containsKey(key), isTrue, reason: 'context.$key');
    }

    // Контракт с Python-тренером: кладём лог в build/, оттуда его забирает
    // end-to-end прогон (run_all.py -- ingest_app_logs.py).
    final outDir = Directory('build/ml_stand');
    outDir.createSync(recursive: true);
    File('${outDir.path}/app_decisions.json').writeAsStringSync(app.exportDecisionsJson());

    // Даём отработать таймеру отложенного сохранения, чтобы не оставлять
    // висящий Timer после теста.
    await app.flush();
  });
}
