import 'dart:convert';
import 'dart:io';

import 'package:fitness_app/models.dart';
import 'package:fitness_app/recommendation.dart';
import 'package:flutter_test/flutter_test.dart';

Workout _workout(String id, String arm, {List<String> equipment = const []}) => Workout(
      id: id,
      title: id,
      arm: arm,
      minutes: 20,
      level: 'beginner',
      equipment: equipment,
      phases: const ['menstrual', 'follicular', 'ovulatory', 'luteal'],
      description: '',
      exercises: const [Exercise(name: 'Тест', prescription: '1 подход')],
    );

List<Workout> _catalog() => [
      _workout('r', 'recovery'),
      _workout('m', 'mobility'),
      _workout('l', 'light_strength_lower'),
      _workout('s', 'strength', equipment: const ['dumbbells']),
      _workout('f', 'full_body_intense'),
      _workout('c', 'cardio_moderate'),
    ];

void main() {
  test('каталог содержит 24 тренировки и все шесть типов нагрузки', () {
    final raw = File('assets/catalog.json').readAsStringSync();
    final data = jsonDecode(raw) as Map<String, dynamic>;
    final workouts = (data['workouts'] as List).map((e) => Workout.fromJson(e as Map<String, dynamic>)).toList();
    expect(workouts.length, 24);
    expect(workouts.map((w) => w.arm).toSet().length, 6);
    expect(workouts.every((w) => w.exercises.length >= 4), isTrue);
  });

  test('сильная боль оставляет только восстановление', () {
    final rec = recommend(
      catalog: _catalog(),
      phase: 'follicular',
      cycleDay: 8,
      cycleLength: 28,
      checkin: Checkin(pain: 9, mood: 6, sleep: 7, stress: 3),
      hadSessionToday: false,
      level: 'intermediate',
      equipment: const {'none', 'dumbbells'},
      delayedDays: 0,
      today: DateTime(2026, 11, 19),
    );
    expect(rec.arm, 'recovery');
    expect(rec.allowedArms, ['recovery']);
    expect(rec.filters, isNotEmpty);
  });

  test('умеренная боль ведёт к мягкой силовой', () {
    final rec = recommend(
      catalog: _catalog(),
      phase: 'follicular',
      cycleDay: 8,
      cycleLength: 28,
      checkin: Checkin(pain: 5, mood: 7, sleep: 7, stress: 3),
      hadSessionToday: false,
      level: 'intermediate',
      equipment: const {'none', 'dumbbells'},
      delayedDays: 0,
      today: DateTime(2026, 11, 19),
    );
    expect(rec.arm, 'light_strength_lower');
    expect(rec.allowedArms.contains('strength'), isFalse);
  });

  test('инвентарь ограничивает доступные тренировки', () {
    final rec = recommend(
      catalog: _catalog(),
      phase: 'follicular',
      cycleDay: 8,
      cycleLength: 28,
      checkin: Checkin(pain: 1, mood: 9, sleep: 8, stress: 2),
      hadSessionToday: false,
      level: 'intermediate',
      equipment: const {'none'},
      delayedDays: 0,
      today: DateTime(2026, 11, 19),
    );
    expect(rec.workout.equipment, isEmpty);
  });

  test('без чек-ина выбор идёт по фазе', () {
    final rec = recommend(
      catalog: _catalog(),
      phase: 'ovulatory',
      cycleDay: 15,
      cycleLength: 28,
      checkin: null,
      hadSessionToday: false,
      level: 'intermediate',
      equipment: const {'none', 'dumbbells'},
      delayedDays: 0,
      today: DateTime(2026, 11, 19),
    );
    expect(rec.arm, 'full_body_intense');
    expect(rec.confidenceLow, isTrue);
  });
}
