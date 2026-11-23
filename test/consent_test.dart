import 'package:fitness_app/app_state.dart';
import 'package:fitness_app/models.dart';
import 'package:fitness_app/persistence.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('онбординг сохраняет согласие и цель', () async {
    await Store.clear();
    final app = AppState();
    await app.init();
    app.completeOnboarding(
      userName: 'Аня',
      lastPeriodStart: DateTime.now().subtract(const Duration(days: 5)),
      length: 28,
      periodLen: 5,
      trainingLevel: 'beginner',
      userEquipment: {'none'},
      trainingGoal: 'health',
      consented: true,
    );
    expect(app.onboarded, isTrue);
    expect(app.goal, 'health');
    expect(app.consentGiven, isTrue);
    expect(app.consentVersion, greaterThanOrEqualTo(1));
    expect(app.consentedAt, isNotNull);
    expect(app.cycleRegularity, 'unknown');

    await app.resetAll();
    expect(app.consentGiven, isFalse);
    expect(app.consentVersion, 0);
    expect(app.consentedAt, isNull);
    expect(app.goal, 'tone');
    expect(app.onboarded, isFalse);
  });

  test('регулярность цикла считается по разбросу длин', () async {
    await Store.clear();
    final app = AppState();
    await app.init();
    app.periods = [
      const PeriodEntry(start: '2026-09-01'),
      const PeriodEntry(start: '2026-09-29'),
      const PeriodEntry(start: '2026-10-27'),
    ];
    expect(app.cycleRegularity, 'regular');
    app.periods = [
      const PeriodEntry(start: '2026-09-01'),
      const PeriodEntry(start: '2026-09-29'),
      const PeriodEntry(start: '2026-11-03'),
    ];
    expect(app.cycleRegularity, 'irregular');
    app.periods = [const PeriodEntry(start: '2026-09-01')];
    expect(app.cycleRegularity, 'unknown');
  });
}
