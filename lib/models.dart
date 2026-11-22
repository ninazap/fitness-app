import 'dart:convert';

class Exercise {
  final String id;
  final String name;
  final String prescription;
  final int work;
  final int rest;
  final String technique;

  const Exercise({
    this.id = '',
    required this.name,
    required this.prescription,
    this.work = 40,
    this.rest = 20,
    this.technique = '',
  });

  bool get hasImage => id.isNotEmpty;

  String get imagePath => 'assets/exercises/${id}_0.webp';

  factory Exercise.fromJson(Map<String, dynamic> j) => Exercise(
        id: j['id'] as String? ?? '',
        name: j['name'] as String,
        prescription: j['prescription'] as String,
        work: (j['work'] as num?)?.toInt() ?? 40,
        rest: (j['rest'] as num?)?.toInt() ?? 20,
        technique: j['technique'] as String? ?? '',
      );
}

class Workout {
  final String id;
  final String title;
  final String arm;
  final int minutes;
  final String level;
  final List<String> equipment;
  final List<String> phases;
  final String description;
  final List<Exercise> exercises;

  const Workout({
    required this.id,
    required this.title,
    required this.arm,
    required this.minutes,
    required this.level,
    required this.equipment,
    required this.phases,
    required this.description,
    required this.exercises,
  });

  factory Workout.fromJson(Map<String, dynamic> j) => Workout(
        id: j['id'] as String,
        title: j['title'] as String,
        arm: j['arm'] as String,
        minutes: j['minutes'] as int,
        level: j['level'] as String,
        equipment: (j['equipment'] as List).cast<String>(),
        phases: (j['phases'] as List).cast<String>(),
        description: j['description'] as String,
        exercises: (j['exercises'] as List)
            .map((e) => Exercise.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class PeriodEntry {
  final String start; // yyyy-MM-dd
  final String? end;

  const PeriodEntry({required this.start, this.end});

  Map<String, dynamic> toJson() => {'start': start, 'end': end};

  factory PeriodEntry.fromJson(Map<String, dynamic> j) =>
      PeriodEntry(start: j['start'] as String, end: j['end'] as String?);

  DateTime get startDate => DateTime.parse(start);
  DateTime get endDate => end == null ? startDate : DateTime.parse(end!);
}

class Checkin {
  double? sleep;
  int? stress;
  int? energy;
  int? pain;
  int? mood;

  Checkin({this.sleep, this.stress, this.energy, this.pain, this.mood});

  bool get isEmpty => sleep == null && stress == null && energy == null && pain == null && mood == null;

  Map<String, dynamic> toJson() => {
        'sleep': sleep,
        'stress': stress,
        'energy': energy,
        'pain': pain,
        'mood': mood,
      };

  factory Checkin.fromJson(Map<String, dynamic> j) => Checkin(
        sleep: (j['sleep'] as num?)?.toDouble(),
        stress: j['stress'] as int?,
        energy: j['energy'] as int?,
        pain: j['pain'] as int?,
        mood: j['mood'] as int?,
      );

  Checkin copy() => Checkin(sleep: sleep, stress: stress, energy: energy, pain: pain, mood: mood);
}

class SessionData {
  final String id;
  final String workoutId;
  final String workoutTitle;
  final String startedAt;
  final String finishedAt;
  final String status; // completed | abandoned
  final int rpe;
  final int completedExercises;
  final int totalExercises;

  const SessionData({
    required this.id,
    required this.workoutId,
    required this.workoutTitle,
    required this.startedAt,
    required this.finishedAt,
    required this.status,
    required this.rpe,
    required this.completedExercises,
    required this.totalExercises,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'workoutId': workoutId,
        'workoutTitle': workoutTitle,
        'startedAt': startedAt,
        'finishedAt': finishedAt,
        'status': status,
        'rpe': rpe,
        'completedExercises': completedExercises,
        'totalExercises': totalExercises,
      };

  factory SessionData.fromJson(Map<String, dynamic> j) => SessionData(
        id: j['id'] as String,
        workoutId: j['workoutId'] as String,
        workoutTitle: j['workoutTitle'] as String,
        startedAt: j['startedAt'] as String,
        finishedAt: j['finishedAt'] as String,
        status: j['status'] as String,
        rpe: j['rpe'] as int,
        completedExercises: j['completedExercises'] as int,
        totalExercises: j['totalExercises'] as int,
      );

  DateTime get finished => DateTime.parse(finishedAt);
  Duration get duration => DateTime.parse(finishedAt).difference(DateTime.parse(startedAt));
}

String dateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime parseKey(String key) => DateTime.parse(key);

String humanDate(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

/// Длительность для интерфейса: короче минуты показываем в секундах,
/// иначе получается «0 мин» и выглядит как ошибка.
String formatDuration(Duration d) {
  if (d.inSeconds < 60) return 'меньше минуты';
  return '${d.inMinutes} мин';
}

/// Русская форма слова по числу: 1 тренировка, 2 тренировки, 5 тренировок.
String plural(int n, List<String> forms) {
  final mod10 = n % 10;
  final mod100 = n % 100;
  if (mod10 == 1 && mod100 != 11) return forms[0];
  if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) return forms[1];
  return forms[2];
}

String? encodeState(Map<String, dynamic> value) => jsonEncode(value);

Map<String, dynamic>? decodeState(String raw) {
  try {
    final decoded = jsonDecode(raw);
    return decoded is Map<String, dynamic> ? decoded : null;
  } catch (_) {
    return null;
  }
}
