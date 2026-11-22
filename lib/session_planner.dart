import 'models.dart';

/// Планировщик состава тренировки: каждый раз собирает набор под пользователя,
/// день и историю, а не берёт фиксированный список из каталога.

const warmupIds = {
  'Arm_Circles',
  'Standing_Hip_Circles',
  'Ankle_Circles',
  'Cat_Stretch',
  'Walking_Treadmill',
  'Pelvic_Tilt_Into_Bridge',
  'Carioca_Quick_Step',
};

const cooldownIds = {
  'Childs_Pose',
  'Lying_Hamstring',
  'Quad_Stretch',
  'Seated_Glute',
  'Lying_Glute',
  'IT_Band_and_Glute_Stretch',
  'Behind_Head_Chest_Stretch',
  'Side_Neck_Stretch',
};

const _armFallback = <String, List<String>>{
  'recovery': ['recovery', 'mobility'],
  'mobility': ['mobility', 'recovery'],
  'light_strength_lower': ['light_strength_lower', 'mobility', 'strength'],
  'strength': ['strength', 'light_strength_lower', 'full_body_intense'],
  'full_body_intense': ['full_body_intense', 'strength', 'cardio_moderate'],
  'cardio_moderate': ['cardio_moderate', 'full_body_intense', 'mobility'],
};

const _levelRank = {'beginner': 0, 'intermediate': 1, 'advanced': 2};

/// Инвентарь, который нельзя вывести из каталога: упражнения с резинкой
/// встречаются и в комплексах без инвентаря, поэтому задаём явно.
const _equipmentOverride = <String, Set<String>>{
  'Band_Pull_Apart': {'resistance_band'},
  'Squats_-_With_Bands': {'resistance_band'},
  'Band_Hip_Adductions': {'resistance_band'},
};

class ExerciseMeta {
  final Set<String> equipment;
  final Set<String> arms;
  final String level;
  final bool isWarmup;
  final bool isCooldown;

  ExerciseMeta({
    required this.equipment,
    required this.arms,
    required this.level,
    required this.isWarmup,
    required this.isCooldown,
  });
}

/// Собирает метаданные упражнений из каталога: инвентарь, типы тренировок, уровень.
Map<String, ExerciseMeta> buildMeta(List<Workout> catalog) {
  final byId = <String, List<Workout>>{};
  for (final w in catalog) {
    for (final e in w.exercises) {
      byId.putIfAbsent(e.id, () => []).add(w);
    }
  }
  final meta = <String, ExerciseMeta>{};
  byId.forEach((id, workouts) {
    Set<String> equipment = workouts.first.equipment.toSet();
    var level = workouts.first.level;
    final arms = <String>{};
    for (final w in workouts) {
      equipment = equipment.intersection(w.equipment.toSet());
      arms.add(w.arm);
      if ((_levelRank[w.level] ?? 0) < (_levelRank[level] ?? 0)) level = w.level;
    }
    meta[id] = ExerciseMeta(
      equipment: _equipmentOverride[id] ?? equipment,
      arms: arms,
      level: level,
      isWarmup: warmupIds.contains(id),
      isCooldown: cooldownIds.contains(id),
    );
  });
  return meta;
}

Map<String, Exercise> uniqueExercises(List<Workout> catalog) {
  final map = <String, Exercise>{};
  for (final w in catalog) {
    for (final e in w.exercises) {
      map.putIfAbsent(e.id, () => e);
    }
  }
  return map;
}

int _hash(String s) {
  var h = 2166136261;
  for (final code in s.codeUnits) {
    h ^= code;
    h = (h * 16777619) & 0xFFFFFFFF;
  }
  return h;
}

List<Exercise> _shuffled(List<Exercise> items, String seed) {
  final list = [...items];
  list.sort((a, b) {
    final ha = _hash('$seed|${a.id}');
    final hb = _hash('$seed|${b.id}');
    return ha.compareTo(hb);
  });
  return list;
}

int targetCount(int minutes) {
  if (minutes <= 12) return 4;
  if (minutes <= 20) return 5;
  if (minutes <= 30) return 6;
  return 7;
}

/// Основной план на день для конкретной тренировки.
List<Exercise> planExercises({
  required List<Workout> catalog,
  required Workout workout,
  required String userName,
  required String level,
  required Set<String> equipment,
  required DateTime day,
  List<String> recentIds = const [],
  int? overrideCount,
  int salt = 0,
}) {
  final exercises = uniqueExercises(catalog);
  final meta = buildMeta(catalog);
  final seed = '$userName|${workout.id}|${day.year}-${day.month}-${day.day}|${recentIds.length}|$salt';
  final target = overrideCount ?? targetCount(workout.minutes);
  final expandedArms = _armFallback[workout.arm] ?? [workout.arm];

  bool equipmentOk(String id) {
    final eq = meta[id]?.equipment ?? const <String>{};
    return eq.every(equipment.contains);
  }

  bool levelOk(String id) {
    final rank = _levelRank[meta[id]?.level] ?? 0;
    return rank <= (_levelRank[level] ?? 0);
  }

  bool armOk(String id) {
    final arms = meta[id]?.arms ?? const <String>{};
    return arms.any(expandedArms.contains);
  }

  final recent = recentIds.toSet();

  List<Exercise> pool({required bool warmup, required bool cooldown}) {
    return exercises.values.where((e) {
      final m = meta[e.id];
      if (m == null) return false;
      if (warmup != m.isWarmup) return false;
      if (cooldown != m.isCooldown) return false;
      if (warmup || cooldown) return true; // разминочные/заминка подходят любой тренировке
      return armOk(e.id);
    }).toList();
  }

  List<Exercise> pick(List<Exercise> candidates, int n, {bool skipRecent = true, bool skipLevel = false}) {
    var filtered = candidates.where((e) {
      if (skipLevel ? false : !levelOk(e.id)) return false;
      if (!equipmentOk(e.id)) return false;
      return true;
    }).toList();
    if (skipRecent) {
      final notRecent = filtered.where((e) => !recent.contains(e.id)).toList();
      if (notRecent.length >= n) filtered = notRecent;
    }
    return _shuffled(filtered, seed).take(n).toList();
  }

  final warm = pick(pool(warmup: true, cooldown: false), target >= 5 ? 1 : 0, skipLevel: true);
  final cool = pick(pool(warmup: false, cooldown: true), 1, skipLevel: true);
  final mainCount = (target - warm.length - cool.length).clamp(2, 6);
  var main = pick(pool(warmup: false, cooldown: false), mainCount);

  // Если пул узкий — ослабляем ограничения, но не инвентарь.
  if (main.length < mainCount) {
    final leftovers = exercises.values
        .where((e) =>
            !warm.any((w) => w.id == e.id) &&
            !cool.any((c) => c.id == e.id) &&
            equipmentOk(e.id) &&
            !meta[e.id]!.isWarmup &&
            !meta[e.id]!.isCooldown &&
            !main.any((m) => m.id == e.id))
        .toList();
    main = [...main, ..._shuffled(leftovers, '$seed|extra').take(mainCount - main.length)];
  }

  final plan = [...warm, ...main, ...cool];
  final seen = <String>{};
  return [
    for (final e in plan)
      if (seen.add(e.id)) e,
  ];
}

/// Варианты замены упражнения: тот же тип нагрузки, без повторов из плана.
List<Exercise> alternativesFor({
  required List<Workout> catalog,
  required Workout workout,
  required List<Exercise> currentPlan,
  required Exercise current,
  required String level,
  required Set<String> equipment,
  required String userName,
  required DateTime day,
  int limit = 5,
}) {
  final exercises = uniqueExercises(catalog);
  final meta = buildMeta(catalog);
  final inPlan = currentPlan.map((e) => e.id).toSet();
  final seed = '$userName|${workout.id}|${day.day}|alt|${current.id}';

  final candidates = exercises.values.where((e) {
    if (e.id == current.id || inPlan.contains(e.id)) return false;
    final m = meta[e.id];
    if (m == null) return false;
    if (!m.equipment.every(equipment.contains)) return false;
    if ((_levelRank[m.level] ?? 0) > (_levelRank[level] ?? 0)) return false;
    return true;
  }).toList();

  bool sameRole(Exercise e) {
    final m = meta[e.id]!;
    final cm = meta[current.id];
    if (cm == null) return true;
    if (cm.isWarmup) return m.isWarmup;
    if (cm.isCooldown) return m.isCooldown;
    return !m.isWarmup && !m.isCooldown;
  }

  final sameRoleCandidates = candidates.where(sameRole).toList();
  final list = _shuffled(sameRoleCandidates.length >= limit ? sameRoleCandidates : candidates, seed);
  return list.take(limit).toList();
}
