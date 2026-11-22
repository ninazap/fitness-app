import 'dart:convert';
import 'dart:io';

import 'package:fitness_app/models.dart';
import 'package:fitness_app/session_planner.dart';
import 'package:flutter_test/flutter_test.dart';

List<Workout> loadCatalog() {
  final raw = File('assets/catalog.json').readAsStringSync();
  final data = jsonDecode(raw) as Map<String, dynamic>;
  return (data['workouts'] as List)
      .map((e) => Workout.fromJson(e as Map<String, dynamic>))
      .toList();
}

void main() {
  final catalog = loadCatalog();
  final workout = catalog.firstWhere((w) => w.id == 'w_recovery_15');

  test('план на день собирается из пула и подходит по инвентарю', () {
    final plan = planExercises(
      catalog: catalog,
      workout: workout,
      userName: 'Аня',
      level: 'beginner',
      equipment: const {'none'},
      day: DateTime(2026, 11, 20),
    );
    expect(plan.length, greaterThanOrEqualTo(4));
    expect(plan.map((e) => e.id).toSet().length, plan.length);
    final meta = buildMeta(catalog);
    for (final e in plan) {
      expect(meta[e.id]!.equipment.every((e) => e == 'none' || e.isEmpty), isTrue,
          reason: '${e.name} требует инвентарь, которого нет');
    }
  });

  test('набор меняется от дня к дню', () {
    Set<String> planForDay(int day) => planExercises(
          catalog: catalog,
          workout: workout,
          userName: 'Аня',
          level: 'beginner',
          equipment: const {'none'},
          day: DateTime(2026, 11, day),
        ).map((e) => e.id).toSet();

    final a = planForDay(20);
    final b = planForDay(21);
    final c = planForDay(22);
    expect({a, b, c}.map((s) => s.join(',')).toSet().length, greaterThan(1),
        reason: 'состав не должен быть одинаковым каждый день');
  });

  test('недавние упражнения не повторяются, если есть альтернативы', () {
    final first = planExercises(
      catalog: catalog,
      workout: workout,
      userName: 'Аня',
      level: 'beginner',
      equipment: const {'none'},
      day: DateTime(2026, 11, 20),
    );
    final second = planExercises(
      catalog: catalog,
      workout: workout,
      userName: 'Аня',
      level: 'beginner',
      equipment: const {'none'},
      day: DateTime(2026, 11, 21),
      recentIds: first.map((e) => e.id).toList(),
    );
    final overlap = second.map((e) => e.id).toSet().intersection(first.map((e) => e.id).toSet());
    expect(overlap.length, lessThan(second.length));
  });

  test('для замены есть варианты, которых нет в плане', () {
    final plan = planExercises(
      catalog: catalog,
      workout: workout,
      userName: 'Аня',
      level: 'beginner',
      equipment: const {'none'},
      day: DateTime(2026, 11, 20),
    );
    final options = alternativesFor(
      catalog: catalog,
      workout: workout,
      currentPlan: plan,
      current: plan[1],
      level: 'beginner',
      equipment: const {'none'},
      userName: 'Аня',
      day: DateTime(2026, 11, 20),
    );
    expect(options, isNotEmpty);
    expect(options.any((o) => plan.any((p) => p.id == o.id)), isFalse);
  });
}
