import 'package:fitness_app/app_state.dart';
import 'package:fitness_app/models.dart';
import 'package:fitness_app/persistence.dart';
import 'package:fitness_app/ui/profile_screen.dart';
import 'package:fitness_app/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('профиль показывает блок ML-стенда с загруженной политикой', (tester) async {
    final app = AppState();
    await tester.runAsync(() async {
      await Store.clear();
      await app.init();
    });
    app.onboarded = true;
    app.name = 'Тест';
    app.periods = [
      PeriodEntry(
        start: dateKey(DateTime.now().subtract(const Duration(days: 5))),
        end: dateKey(DateTime.now().subtract(const Duration(days: 1))),
      ),
    ];
    app.updateCheckin(DateTime.now(), Checkin(sleep: 7, stress: 3, energy: 3, pain: 2, mood: 7));

    final rec = app.recommendation;
    expect(rec, isNotNull);
    app.logRecommendation(rec!);
    expect(app.policy, isNotNull);

    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: app,
        child: MaterialApp(theme: buildTheme(), home: const ProfileScreen()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    // Блок ниже первого экрана — доскролливаем список.
    await tester.scrollUntilVisible(
      find.text('ML-стенд (активная политика)'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('ML-стенд (активная политика)'), findsOneWidget);
    expect(find.text('JSON'), findsOneWidget);
    expect(find.textContaining('v${app.policy!.version}'), findsOneWidget);
    expect(find.textContaining('Решений в логе: 1'), findsOneWidget);
  });
}
