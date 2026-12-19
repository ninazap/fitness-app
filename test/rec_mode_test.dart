import 'package:fitness_app/app_state.dart';
import 'package:fitness_app/models.dart';
import 'package:fitness_app/persistence.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('режимы рекомендателя: rules/shadow/policy и лог', () async {
    await Store.clear();
    final app = AppState();
    await app.init();
    expect(app.policy, isNotNull);
    expect(app.recMode, 'policy', reason: 'пилотная сборка 1.3.0 стартует с активной политикой');

    app.onboarded = true;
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

    final activeRec = app.recommendation;
    expect(activeRec, isNotNull);
    expect(activeRec!.allowedArms, contains(activeRec.arm));

    app.setRecMode('rules');
    final rulesRec = app.recommendation;
    expect(rulesRec, isNotNull);
    final shadow = app.shadowFor(rulesRec!);
    expect(shadow?.chosenArm, isNotNull);
    expect(activeRec.arm, shadow!.chosenArm, reason: 'активный режим выбирает arm политики');
    expect(app.recommendation!.arm, rulesRec.arm);

    app.setRecMode('shadow');
    expect(app.recommendation!.arm, rulesRec.arm, reason: 'в тени показываются правила');

    app.setRecMode('policy');
    final policyRec = app.recommendation!;
    expect(policyRec.arm, shadow!.chosenArm);
    expect(policyRec.allowedArms, contains(policyRec.arm));

    app.logRecommendation(policyRec);
    final last = app.decisions.first;
    expect(last.mode, 'policy');
    expect(last.source, 'policy');
    expect(last.chosenArm, shadow.chosenArm);

    // Политику нельзя включить без артефакта.
    app.policy = null;
    expect(app.setRecMode('policy'), isNotNull);
  });
}
