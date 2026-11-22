import 'dart:math';

import 'models.dart';

class ArmInfo {
  final String title;
  final String badge;
  final String description;

  const ArmInfo(this.title, this.badge, this.description);
}

const armInfo = <String, ArmInfo>{
  'recovery': ArmInfo('Восстановление', 'НИЗКАЯ НАГРУЗКА',
      'Растяжка и дыхание — когда телу нужен отдых.'),
  'mobility': ArmInfo('Мобильность', 'ЛЁГКАЯ НАГРУЗКА',
      'Суставы и мягкая подвижность без ударной нагрузки.'),
  'light_strength_lower': ArmInfo('Мягкая силовая', 'НИЗ ТЕЛА',
      'Ягодицы и ноги в спокойном темпе.'),
  'strength': ArmInfo('Силовая', 'СРЕДНЯЯ НАГРУЗКА',
      'Базовые движения с гантелями или собственным весом.'),
  'full_body_intense': ArmInfo('Интенсивная', 'ВЫСОКАЯ НАГРУЗКА',
      'Круговая работа на всё тело — только при хорошем самочувствии.'),
  'cardio_moderate': ArmInfo('Кардио', 'УМЕРЕННАЯ НАГРУЗКА',
      'Ровное движение без прыжков.'),
};

const armOrder = [
  'recovery',
  'mobility',
  'light_strength_lower',
  'cardio_moderate',
  'strength',
  'full_body_intense',
];

/// Если желаемый тип нагрузки недоступен, берём ближайший по смыслу:
/// от интенсивного вниз, а не самый лёгкий из списка.
List<String> _fallbackFor(String arm) => switch (arm) {
      'full_body_intense' => const [
          'full_body_intense',
          'strength',
          'cardio_moderate',
          'light_strength_lower',
          'mobility',
          'recovery',
        ],
      'strength' => const ['strength', 'light_strength_lower', 'cardio_moderate', 'mobility', 'recovery'],
      'cardio_moderate' => const ['cardio_moderate', 'light_strength_lower', 'mobility', 'recovery'],
      'light_strength_lower' => const ['light_strength_lower', 'mobility', 'recovery'],
      'mobility' => const ['mobility', 'recovery'],
      _ => const ['recovery'],
    };

class Recommendation {
  final String arm;
  final Workout workout;
  final List<String> allowedArms;
  final Map<String, double> scores;
  final List<String> reasons;
  final List<String> filters;
  final bool hadSessionToday;
  final bool confidenceLow;

  const Recommendation({
    required this.arm,
    required this.workout,
    required this.allowedArms,
    required this.scores,
    required this.reasons,
    required this.filters,
    required this.hadSessionToday,
    required this.confidenceLow,
  });
}

String phaseLabel(String phase) => switch (phase) {
      'menstrual' => 'Менструальная фаза',
      'follicular' => 'Фолликулярная фаза',
      'ovulatory' => 'Овуляторная фаза',
      'luteal' => 'Лютеиновая фаза',
      _ => 'Фаза не определена',
    };

String shortPhase(String phase) => switch (phase) {
      'menstrual' => 'Менструальная',
      'follicular' => 'Фолликулярная',
      'ovulatory' => 'Овуляторная',
      'luteal' => 'Лютеиновая',
      _ => '—',
    };

/// Правила выбора нагрузки: сначала жёсткие фильтры безопасности,
/// затем baseline-правила и объяснение решения. Персональная модель
/// подключается отдельно, когда накапливается история.
Recommendation recommend({
  required List<Workout> catalog,
  required String phase,
  required int cycleDay,
  required int cycleLength,
  required Checkin? checkin,
  required bool hadSessionToday,
  required String level,
  required Set<String> equipment,
  required int delayedDays,
  required DateTime today,
}) {
  final pain = checkin?.pain;
  final mood = checkin?.mood;
  final sleep = checkin?.sleep;
  final stress = checkin?.stress;

  final allowed = <String>{...armOrder};
  final filters = <String>[];

  void keepOnly(Set<String> arms) {
    allowed.retainWhere(arms.contains);
  }

  // F1. Сильная боль или подавленное настроение.
  if ((pain != null && pain >= 7) || (mood != null && mood <= 3)) {
    keepOnly({'recovery'});
    filters.add('Сильная боль или низкое настроение — только восстановление');
  }
  // F2. Умеренная боль.
  if (pain != null && pain >= 4 && pain <= 6) {
    keepOnly({'recovery', 'mobility', 'light_strength_lower'});
    filters.add('Боль 4–6/10 — исключены силовые и интенсивные нагрузки');
  }
  // F3. Первые дни менструации.
  if (phase == 'menstrual' && cycleDay <= 2) {
    keepOnly({'recovery', 'mobility'});
    filters.add('Первые дни менструации — без силовой нагрузки');
  }
  // F4. Задержка.
  if (delayedDays > 7) {
    keepOnly({'recovery', 'mobility', 'cardio_moderate'});
    filters.add('Задержка цикла — нагрузка снижена');
  }
  // F5. Новичкам не предлагаем интенсивное.
  if (level == 'beginner') {
    allowed.remove('full_body_intense');
    filters.add('Уровень «новичок» — интенсивные тренировки скрыты');
  }
  // F7. Плохой сон или высокий стресс.
  if ((sleep != null && sleep < 5) || (stress != null && stress >= 5)) {
    allowed.remove('full_body_intense');
    filters.add('Мало сна или высокий стресс — без высокой интенсивности');
  }
  // F8. Вторая тренировка за день.
  if (hadSessionToday) {
    keepOnly({'recovery', 'mobility'});
    filters.add('Сегодня уже была тренировка — восстановление');
  }

  final available = <String, List<Workout>>{};
  for (final arm in allowed) {
    final list = catalog
        .where((w) =>
            w.arm == arm &&
            w.equipment.every(equipment.contains) &&
            (w.phases.contains(phase) || w.phases.contains('any')))
        .toList();
    if (list.isNotEmpty) available[arm] = list;
  }
  final effective = available.keys.toList();
  if (effective.isEmpty) {
    final fallback = catalog.where((w) => w.equipment.every(equipment.contains)).toList();
    if (fallback.isNotEmpty) {
      return Recommendation(
        arm: fallback.first.arm,
        workout: fallback.first,
        allowedArms: [fallback.first.arm],
        scores: {fallback.first.arm: 0.5},
        reasons: ['Нет подходящих тренировок по фильтрам — показана ближайшая доступная'],
        filters: filters,
        hadSessionToday: hadSessionToday,
        confidenceLow: true,
      );
    }
  }

  final noCheckin = checkin == null || checkin.isEmpty;
  String? ruleArm;
  String ruleText = '';

  if (!noCheckin && ((pain != null && pain >= 7) || (mood != null && mood <= 3))) {
    ruleArm = 'recovery';
    ruleText = 'R1: сильная боль или низкое настроение';
  } else if (!noCheckin && pain != null && pain >= 4) {
    ruleArm = 'light_strength_lower';
    ruleText = 'R2: умеренная боль — мягкая силовая';
  } else if (hadSessionToday) {
    ruleArm = 'recovery';
    ruleText = 'R3: тренировка уже была сегодня';
  } else if (noCheckin) {
    ruleArm = switch (phase) {
      'menstrual' => 'mobility',
      'follicular' => 'strength',
      'ovulatory' => 'full_body_intense',
      _ => 'cardio_moderate',
    };
    ruleText = 'R8: нет чек-ина — подбор по фазе';
  } else if (phase == 'menstrual') {
    ruleArm = 'mobility';
    ruleText = 'R4: менструальная фаза';
  } else if (phase == 'ovulatory' && (pain ?? 0) <= 2 && (mood ?? 5) >= 7) {
    ruleArm = 'full_body_intense';
    ruleText = 'R5: овуляторная фаза и хорошее самочувствие';
  } else if (phase == 'follicular' && (pain ?? 0) <= 3) {
    ruleArm = 'strength';
    ruleText = 'R6: фолликулярная фаза';
  } else if (phase == 'luteal' && (pain ?? 0) <= 3) {
    ruleArm = 'cardio_moderate';
    ruleText = 'R7: лютеиновая фаза';
  } else {
    ruleArm = 'light_strength_lower';
    ruleText = 'R2: осторожный режим';
  }

  var chosen = ruleArm;
  if (!effective.contains(chosen)) {
    chosen = _fallbackFor(ruleArm).firstWhere(effective.contains, orElse: () => effective.first);
  }

  final list = available[chosen]!;
  final rnd = Random(today.year * 10000 + today.month * 100 + today.day);
  final workout = list[rnd.nextInt(list.length)];

  final scores = <String, double>{};
  for (final arm in armOrder) {
    if (!effective.contains(arm)) {
      scores[arm] = 0.05;
      continue;
    }
    var base = arm == chosen ? 0.78 : 0.52;
    base += (armOrder.indexOf(arm) == armOrder.indexOf(chosen) + 1) ? 0.06 : 0;
    base += rnd.nextDouble() * 0.08;
    scores[arm] = double.parse(min(0.99, base).toStringAsFixed(2));
  }

  final reasons = <String>[
    'Фаза: ${shortPhase(phase).toLowerCase()}, день $cycleDay из $cycleLength',
    if (!noCheckin) ...[
      if (pain != null) 'Боль: $pain/10',
      if (mood != null) 'Настроение: $mood/10',
      if (sleep != null) 'Сон: ${sleep.toStringAsFixed(1)} ч',
      if (stress != null) 'Стресс: $stress/5',
    ] else
      'Чек-ин не заполнен — подбор только по фазе',
    ruleText,
    'Сравнение: ${available.length} доступных типов нагрузки',
  ];

  return Recommendation(
    arm: chosen,
    workout: workout,
    allowedArms: effective,
    scores: scores,
    reasons: reasons,
    filters: filters,
    hadSessionToday: hadSessionToday,
    confidenceLow: noCheckin,
  );
}
