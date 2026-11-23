import 'dart:math' as math;

import 'models.dart';

/// Продуктовая награда для обучения политики (черновик для беты).
///
/// Награда 0..1 складывается из трёх частей:
///   completion — завершила ли и какая доля упражнений выполнена;
///   rpe        — попадание субъективной тяжести в целевой диапазон arm;
///   wellbeing  — самочувствие следующего дня: боль не выросла, настроение
///                и энергия не просели.
///
/// Пока нет чек-ина следующего дня, награда не финальная: решение
/// остаётся в логе, но `final = false` и в датасет обучения не идёт.
/// Если рекомендацию не взяли (сессии нет), после смены дня она получает
/// `followed = false` и reward = 0 — это тоже сигнал.
const Map<String, int> kTargetRpe = {
  'recovery': 4,
  'mobility': 4,
  'light_strength_lower': 5,
  'cardio_moderate': 5,
  'strength': 6,
  'full_body_intense': 7,
};

class DecisionOutcome {
  final bool followed;
  final bool finalReward;
  final double reward;
  final Map<String, dynamic> parts;
  final Map<String, dynamic>? nextDay;

  const DecisionOutcome({
    required this.followed,
    required this.finalReward,
    required this.reward,
    required this.parts,
    this.nextDay,
  });

  Map<String, dynamic> toJson() => {
        'followed': followed,
        'final': finalReward,
        'reward': reward,
        'parts': parts,
        'next_day': nextDay,
      };

  factory DecisionOutcome.fromJson(Map<String, dynamic> json) => DecisionOutcome(
        followed: json['followed'] == true,
        finalReward: json['final'] == true,
        reward: (json['reward'] as num?)?.toDouble() ?? 0.0,
        parts: (json['parts'] as Map?)?.cast<String, dynamic>() ?? const {},
        nextDay: (json['next_day'] as Map?)?.cast<String, dynamic>(),
      );
}

double _round6(double value) => double.parse(value.toStringAsFixed(6));

class _Wellbeing {
  final double score;
  final Map<String, dynamic> deltas;

  const _Wellbeing(this.score, this.deltas);
}

_Wellbeing _wellbeingScore(Checkin? day, Checkin next) {
  int? painDelta;
  int? moodDelta;
  int? energyDelta;
  if (day != null) {
    if (day.pain != null && next.pain != null) painDelta = next.pain! - day.pain!;
    if (day.mood != null && next.mood != null) moodDelta = next.mood! - day.mood!;
    if (day.energy != null && next.energy != null) energyDelta = next.energy! - day.energy!;
  }

  // Если боли в чек-ине нет, считаем нейтрально, а не «всё хорошо».
  var score = painDelta == null ? 0.5 : 1.0;
  if (painDelta != null && painDelta > 0) {
    score -= math.min(1.0, painDelta / 4.0);
  }
  if (moodDelta != null && moodDelta <= -3) score -= 0.25;
  if (energyDelta != null && energyDelta <= -2) score -= 0.15;

  return _Wellbeing(
    score.clamp(0.0, 1.0),
    {
      'pain_delta': painDelta,
      'mood_delta': moodDelta,
      'energy_delta': energyDelta,
      'checkin': true,
    },
  );
}

/// Посчитать исход решения. null — ещё рано: ждём сессию или чек-ин
/// следующего дня.
DecisionOutcome? outcomeFor({
  required String date,
  required String chosenArm,
  required Map<String, dynamic>? session,
  required Map<String, Checkin> checkins,
  required DateTime now,
}) {
  final decisionDate = DateTime.tryParse(date);
  if (decisionDate == null) return null;
  final today = DateTime(now.year, now.month, now.day);
  final nextDate = decisionDate.add(const Duration(days: 1));
  final nextCheckin = checkins[dateKey(nextDate)];
  final nextCheckinAvailable = nextCheckin != null && !nextCheckin.isEmpty;

  if (session == null) {
    if (decisionDate.isBefore(today)) {
      return const DecisionOutcome(
        followed: false,
        finalReward: true,
        reward: 0.0,
        parts: {'not_followed': 1.0},
      );
    }
    return null;
  }

  final completed = session['completed'] == true;
  final rpe = (session['rpe'] as num?)?.toDouble() ?? 0.0;
  final completedExercises = (session['completed_exercises'] as num?)?.toInt() ?? 0;
  final totalExercises = (session['total_exercises'] as num?)?.toInt() ?? 0;
  final ratio = totalExercises > 0 ? completedExercises / totalExercises : 0.0;
  final completionPart = 0.20 * (completed ? 1.0 : 0.0) + 0.25 * ratio;

  final target = kTargetRpe[chosenArm] ?? 5;
  final rpeFit = math.max(0.0, 1.0 - (rpe - target).abs() / 9.0);
  final rpePart = 0.20 * rpeFit;

  double? wellbeingPart;
  Map<String, dynamic>? nextDay;
  if (nextCheckinAvailable) {
    final dayCheckin = checkins[date];
    final wellbeing = _wellbeingScore(dayCheckin, nextCheckin);
    wellbeingPart = 0.35 * wellbeing.score;
    nextDay = wellbeing.deltas;
  } else if (nextDate.isBefore(today)) {
    // Следующий день прошёл, чек-ина нет — финализируем без wellbeing.
    nextDay = {'checkin': false};
  } else {
    return null;
  }

  final parts = <String, dynamic>{
    'completion': _round6(completionPart),
    'rpe': _round6(rpePart),
    'wellbeing': wellbeingPart == null ? null : _round6(wellbeingPart),
  };
  final double reward;
  if (wellbeingPart != null) {
    reward = (completionPart + rpePart + wellbeingPart).clamp(0.0, 1.0);
  } else {
    // Нормируем две доступные части на их суммарный вес 0.65.
    reward = ((completionPart + rpePart) / 0.65).clamp(0.0, 1.0);
  }

  return DecisionOutcome(
    followed: true,
    finalReward: true,
    reward: _round6(reward),
    parts: parts,
    nextDay: nextDay,
  );
}
