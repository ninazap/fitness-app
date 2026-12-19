import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'consent.dart';
import 'models.dart';
import 'decision_log.dart';
import 'persistence.dart';
import 'policy.dart';
import 'recommendation.dart';
import 'reward.dart';
import 'session_planner.dart';

class AppState extends ChangeNotifier {
  List<Workout> catalog = [];
  bool ready = false;
  bool onboarded = false;

  String name = '';
  String level = 'beginner';
  String ageBand = '25-34';
  String goal = 'tone';
  Set<String> equipment = {'none'};

  /// Согласие на обработку данных о здоровье (версия текста и дата).
  int consentVersion = 0;
  String? consentedAt;

  /// Режим рекомендателя: rules | shadow | policy (ТЗ FR-REC-05).
  /// Пилотная сборка 1.3.0: по умолчанию активная политика, обученная на демо-данных пилота.
  String recMode = 'policy';

  int cycleLength = 28;
  int periodLength = 5;
  List<PeriodEntry> periods = [];
  Map<String, Checkin> checkins = {};
  List<SessionData> sessions = [];
  Set<String> favorites = {};
  List<String> recentExerciseIds = [];

  /// Политика из assets/policy.json. null — работаем на правилах (fallback).
  PolicyArtifact? policy;
  List<DecisionEntry> decisions = [];
  String? _lastDecisionKey;

  final Map<String, List<Exercise>> _plans = {};
  String? _plansDay;
  int _planNonce = 0;

  Timer? _saveTimer;

  Future<void> init() async {
    try {
      final raw = await rootBundle.loadString('assets/catalog.json');
      final data = jsonDecode(raw) as Map<String, dynamic>;
      catalog = (data['workouts'] as List)
          .map((w) => Workout.fromJson(w as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('catalog load failed: $e');
      catalog = [];
    }

    final saved = await Store.load();
    if (saved != null) {
      final data = decodeState(saved);
      if (data != null) _apply(data);
    }
    policy = await PolicyArtifact.load();
    if (policy == null) {
      recMode = 'rules';
    } else if (recMode == 'shadow') {
      // Пилотная сборка 1.3.0: старое сохранённое «тень» переводим в активную политику.
      recMode = 'policy';
    } else if (!const ['rules', 'shadow', 'policy'].contains(recMode)) {
      recMode = 'policy';
    }
    refreshDecisionOutcomes();
    ready = true;
    notifyListeners();
  }

  void _apply(Map<String, dynamic> data) {
    onboarded = data['onboarded'] as bool? ?? false;
    final profile = data['profile'] as Map<String, dynamic>? ?? {};
    name = profile['name'] as String? ?? '';
    level = profile['level'] as String? ?? 'beginner';
    ageBand = profile['ageBand'] as String? ?? '25-34';
    goal = profile['goal'] as String? ?? 'tone';
    final eq = profile['equipment'] as List?;
    equipment = eq == null ? {'none'} : eq.cast<String>().toSet();

    final consent = data['consent'] as Map<String, dynamic>? ?? {};
    consentVersion = (consent['version'] as num?)?.toInt() ?? 0;
    consentedAt = consent['at'] as String?;
    final savedMode = data['recMode'] as String?;
    if (savedMode != null) recMode = savedMode;

    final cycle = data['cycle'] as Map<String, dynamic>? ?? {};
    cycleLength = cycle['length'] as int? ?? 28;
    periodLength = cycle['periodLength'] as int? ?? 5;

    final ps = data['periods'] as List? ?? [];
    periods = ps.map((p) => PeriodEntry.fromJson(p as Map<String, dynamic>)).toList();
    periods.sort((a, b) => a.start.compareTo(b.start));

    final cs = data['checkins'] as Map<String, dynamic>? ?? {};
    checkins = cs.map((k, v) => MapEntry(k, Checkin.fromJson(v as Map<String, dynamic>)));

    final ss = data['sessions'] as List? ?? [];
    sessions = ss.map((s) => SessionData.fromJson(s as Map<String, dynamic>)).toList();
    sessions.sort((a, b) => b.finishedAt.compareTo(a.finishedAt));

    favorites = (data['favorites'] as List? ?? []).cast<String>().toSet();
    recentExerciseIds = (data['recentExercises'] as List? ?? []).cast<String>();
    decisions = (data['decisions'] as List? ?? [])
        .map((entry) => DecisionEntry.fromJson(entry as Map<String, dynamic>))
        .toList();
  }

  Map<String, dynamic> toJson() => {
        'onboarded': onboarded,
        'profile': {
          'name': name,
          'level': level,
          'ageBand': ageBand,
          'goal': goal,
          'equipment': equipment.toList(),
        },
        'consent': {'version': consentVersion, 'at': consentedAt},
        'recMode': recMode,
        'cycle': {'length': cycleLength, 'periodLength': periodLength},
        'periods': periods.map((p) => p.toJson()).toList(),
        'checkins': checkins.map((k, v) => MapEntry(k, v.toJson())),
        'sessions': sessions.map((s) => s.toJson()).toList(),
        'favorites': favorites.toList(),
        'recentExercises': recentExerciseIds,
        'decisions': decisions.map((entry) => entry.toJson()).toList(),
      };

  void _persist() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 250), () {
      Store.save(jsonEncode(toJson()));
    });
  }

  Future<void> flush() async {
    _saveTimer?.cancel();
    await Store.save(jsonEncode(toJson()));
  }

  // ---------- профиль и настройки ----------
  void completeOnboarding({
    required String userName,
    required DateTime lastPeriodStart,
    required int length,
    required int periodLen,
    required String trainingLevel,
    required Set<String> userEquipment,
    String? trainingGoal,
    bool consented = false,
  }) {
    name = userName.trim().isEmpty ? 'Пользователь' : userName.trim();
    cycleLength = length;
    periodLength = periodLen;
    level = trainingLevel;
    goal = trainingGoal ?? goal;
    equipment = userEquipment.isEmpty ? {'none'} : userEquipment;
    if (consented) {
      consentVersion = kConsentVersion;
      consentedAt = DateTime.now().toUtc().toIso8601String();
    }
    periods = [PeriodEntry(start: dateKey(lastPeriodStart), end: dateKey(lastPeriodStart.add(Duration(days: periodLen - 1))))];
    onboarded = true;
    notifyListeners();
    _persist();
  }

  void updateProfile({
    String? newName,
    String? newLevel,
    Set<String>? newEquipment,
    String? newAgeBand,
    String? newGoal,
  }) {
    if (newName != null && newName.trim().isNotEmpty) name = newName.trim();
    if (newLevel != null) level = newLevel;
    if (newEquipment != null) equipment = newEquipment.isEmpty ? {'none'} : newEquipment;
    if (newAgeBand != null) ageBand = newAgeBand;
    if (newGoal != null) goal = newGoal;
    notifyListeners();
    _persist();
  }

  bool get consentGiven => consentedAt != null && consentVersion >= kConsentVersion;

  /// Смена режима рекомендателя. Политику нельзя включить без артефакта.
  String? setRecMode(String mode) {
    if (!const ['rules', 'shadow', 'policy'].contains(mode)) {
      return 'Неизвестный режим';
    }
    if (mode == 'policy' && policy == null) return 'Политика не загружена';
    recMode = mode;
    notifyListeners();
    _persist();
    return null;
  }

  String get recModeLabel => switch (recMode) {
        'policy' => 'политика',
        'shadow' => 'тень',
        _ => 'правила',
      };

  void setCycleSettings({int? length, int? newPeriodLength}) {
    if (length != null) cycleLength = length.clamp(21, 45);
    if (newPeriodLength != null) periodLength = newPeriodLength.clamp(2, 10);
    notifyListeners();
    _persist();
  }

  // ---------- цикл ----------
  DateTime? get lastPeriodStart =>
      periods.isEmpty ? null : periods.map((p) => p.startDate).reduce((a, b) => a.isAfter(b) ? a : b);

  bool get hasCycleData => periods.isNotEmpty;

  int? get currentDay {
    final start = lastPeriodStart;
    if (start == null) return null;
    final today = DateTime.now();
    final base = DateTime(today.year, today.month, today.day);
    final s = DateTime(start.year, start.month, start.day);
    return base.difference(s).inDays + 1;
  }

  int get delayedDays {
    final day = currentDay;
    if (day == null) return 0;
    return day > cycleLength ? day - cycleLength : 0;
  }

  String get phase {
    final day = currentDay;
    if (day == null) return 'unknown';
    if (delayedDays > 0) return 'luteal';
    final ovulation = (cycleLength - 13).clamp(1, cycleLength);
    if (day <= periodLength) return 'menstrual';
    if (day < ovulation) return 'follicular';
    if (day <= ovulation + 2) return 'ovulatory';
    return 'luteal';
  }

  int get effectiveCycleLength => avgCycleLength ?? cycleLength;

  /// Регулярность по истории: разброс последних длин циклов ≤ 3 дней.
  String get cycleRegularity {
    final starts = periods.map((p) => p.startDate).toList()..sort();
    if (starts.length < 3) return 'unknown';
    final gaps = <int>[];
    for (var i = 1; i < starts.length; i++) {
      final diff = DateTime(starts[i].year, starts[i].month, starts[i].day)
          .difference(DateTime(starts[i - 1].year, starts[i - 1].month, starts[i - 1].day))
          .inDays;
      if (diff >= 15 && diff <= 60) gaps.add(diff);
    }
    if (gaps.length < 2) return 'unknown';
    var smallest = gaps.first;
    var largest = gaps.first;
    for (final gap in gaps) {
      smallest = math.min(smallest, gap);
      largest = math.max(largest, gap);
    }
    return largest - smallest <= 3 ? 'regular' : 'irregular';
  }

  int? get avgCycleLength {
    if (periods.length < 3) return null;
    final starts = periods.map((p) => p.startDate).toList()..sort();
    final gaps = <int>[];
    for (var i = 1; i < starts.length; i++) {
      final diff = DateTime(starts[i].year, starts[i].month, starts[i].day)
          .difference(DateTime(starts[i - 1].year, starts[i - 1].month, starts[i - 1].day))
          .inDays;
      if (diff >= 15 && diff <= 60) gaps.add(diff);
    }
    if (gaps.length < 2) return null;
    gaps.sort();
    return gaps[gaps.length ~/ 2];
  }

  DateTime? get forecastDate {
    final start = lastPeriodStart;
    if (start == null) return null;
    return DateTime(start.year, start.month, start.day).add(Duration(days: effectiveCycleLength));
  }

  /// Ожидаемое окно менструации: первый день + длительность.
  DateTime? get forecastStart => forecastDate;

  DateTime? get forecastEnd {
    final start = forecastStart;
    if (start == null) return null;
    return start.add(Duration(days: periodLength - 1));
  }

  /// Дни прогнозируемого окна (для календаря).
  Set<String> get forecastDays {
    final start = forecastStart;
    final end = forecastEnd;
    if (start == null || end == null) return {};
    final days = <String>{};
    var d = start;
    while (!d.isAfter(end)) {
      days.add(dateKey(d));
      d = d.add(const Duration(days: 1));
    }
    return days;
  }

  int? get daysUntilForecast {
    final start = forecastStart;
    if (start == null) return null;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return start.difference(today).inDays;
  }

  bool isPeriodDay(DateTime day) {
    final d = DateTime(day.year, day.month, day.day);
    for (final p in periods) {
      final s = DateTime(p.startDate.year, p.startDate.month, p.startDate.day);
      final e = DateTime(p.endDate.year, p.endDate.month, p.endDate.day);
      if (!d.isBefore(s) && !d.isAfter(e)) return true;
    }
    return false;
  }

  bool overlaps(DateTime start, DateTime end) {
    for (final p in periods) {
      final s = p.startDate;
      final e = p.endDate;
      if (!end.isBefore(s) && !start.isAfter(e)) return true;
    }
    return false;
  }

  String? addPeriod(DateTime start, DateTime end) {
    final s = DateTime(start.year, start.month, start.day);
    final e = DateTime(end.year, end.month, end.day);
    final today = DateTime.now();
    final limit = DateTime(today.year, today.month, today.day);
    if (s.isAfter(limit)) return 'Дата не может быть в будущем';
    if (e.isBefore(s)) return 'Конец периода раньше начала';
    if (e.difference(s).inDays > 13) return 'Слишком длинный период — максимум 14 дней';
    if (overlaps(s, e)) return 'Период пересекается с существующей записью';
    periods.add(PeriodEntry(start: dateKey(s), end: dateKey(e)));
    periods.sort((a, b) => a.start.compareTo(b.start));
    notifyListeners();
    _persist();
    return null;
  }

  void removePeriod(PeriodEntry entry) {
    periods.remove(entry);
    notifyListeners();
    _persist();
  }

  // ---------- чек-ины ----------
  Checkin checkinFor(DateTime date) => checkins[dateKey(date)] ?? Checkin();

  Checkin get todayCheckin => checkinFor(DateTime.now());

  void updateCheckin(DateTime date, Checkin value) {
    checkins[dateKey(date)] = value;
    // Чек-ин следующего дня финализирует награду вчерашнего решения.
    refreshDecisionOutcomes();
    notifyListeners();
    _persist();
  }

  // ---------- ML-стенд: политика, shadow-режим, лог решений ----------

  int? get daysSinceLastSession {
    final completed = sessions.where((s) => s.status == 'completed').toList();
    if (completed.isEmpty) return null;
    final last = completed.map((s) => s.finished).reduce((a, b) => a.isAfter(b) ? a : b);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(last.year, last.month, last.day);
    final days = today.difference(day).inDays;
    return days < 0 ? 0 : days;
  }

  /// Контекст для признаков политики (null, пока нет данных цикла).
  PolicyContext? get currentPolicyContext {
    if (!hasCycleData) return null;
    final checkin = todayCheckin;
    return PolicyContext(
      phase: phase,
      cycleDay: currentDay ?? 1,
      cycleLength: cycleLength,
      pain: checkin.pain,
      mood: checkin.mood,
      energy: checkin.energy,
      stress: checkin.stress,
      sleep: checkin.sleep,
      delayed: delayedDays,
      sessionToday: hadSessionToday,
      daysSinceSession: daysSinceLastSession,
      checkinPresent: !checkin.isEmpty,
    );
  }

  /// Скоры политики для того же контекста: shadow-режим, ТЗ FR-REC-03.
  ShadowDecision? shadowFor(Recommendation rec) {
    final artifact = policy;
    final context = currentPolicyContext;
    if (artifact == null || context == null) return null;
    final features = policyFeatures(context);
    return ShadowDecision(
      chosenArm: artifact.choose(features, rec.allowedArms),
      scores: artifact.scores(features),
      policyVersion: artifact.version,
    );
  }

  /// Записать решение рекомендателя в локальный лог (один раз на контекст).
  void logRecommendation(Recommendation rec) {
    final context = currentPolicyContext;
    if (context == null) return;
    final shadow = shadowFor(rec);
    final contextJson = <String, dynamic>{
      'phase': context.phase,
      'cycle_day': context.cycleDay,
      'cycle_length': context.cycleLength,
      'pain': context.pain,
      'mood': context.mood,
      'energy': context.energy,
      'stress': context.stress,
      'sleep': context.sleep,
      'delayed': context.delayed,
      'session_today': context.sessionToday,
      'days_since_session': context.daysSinceSession,
      'checkin_present': context.checkinPresent,
      'level': level,
      'age_band': ageBand,
      'goal': goal,
      'cycle_regularity': cycleRegularity,
      'equipment': equipment.toList(),
    };
    final key =
        '${dateKey(DateTime.now())}|${jsonEncode(contextJson)}|${policy?.version}|${recMode}|${rec.arm}';
    if (key == _lastDecisionKey) return;
    _lastDecisionKey = key;

    decisions.insert(
      0,
      DecisionEntry(
        id: '${DateTime.now().microsecondsSinceEpoch}-${decisions.length}',
        date: dateKey(DateTime.now()),
        mode: recMode,
        context: contextJson,
        allowedArms: rec.allowedArms,
        chosenArm: rec.arm,
        policyChosenArm: shadow?.chosenArm,
        scores: shadow?.scores ?? rec.scores,
        source: recMode == 'policy' ? 'policy' : 'rules',
        policyVersion: policy?.version,
        filtersVersion: policy?.filtersVersion ?? 1,
        propensity: 1.0,
      ),
    );
    if (decisions.length > 2000) decisions.removeLast();
    notifyListeners();
    _persist();
  }

  /// Экспорт лога для офлайн-обучения (JSON совместим с ingest_app_logs.py).
  String exportDecisionsJson() => const JsonEncoder.withIndent('  ').convert({
        'schema': 1,
        'exported_at': DateTime.now().toUtc().toIso8601String(),
        'policy_version': policy?.version,
        'filters_version': policy?.filtersVersion ?? 1,
        'rec_mode': recMode,
        'consent_version': consentVersion,
        'cycle_regularity': cycleRegularity,
        'decisions': decisions.map((entry) => entry.toJson()).toList(),
      });

  /// Полная копия данных для пользователя (включая здоровье — только по
  /// его явному действию, файл остаётся на устройстве).
  String exportAllDataJson() => const JsonEncoder.withIndent('  ').convert({
        'schema': 1,
        'exported_at': DateTime.now().toUtc().toIso8601String(),
        'consent': {'version': consentVersion, 'at': consentedAt},
        'state': toJson(),
      });

  Future<String?> exportDecisionsToDownloads() => Store.export(
        exportDecisionsJson(),
        fileName: 'tvoytrener-decisions-${dateKey(DateTime.now())}.json',
      );

  Future<String?> exportAllDataToDownloads() => Store.export(
        exportAllDataJson(),
        fileName: 'tvoytrener-data-${dateKey(DateTime.now())}.json',
      );

  /// Пересчитать исходы решений: сессия + чек-ин следующего дня.
  /// Вызывается при старте, после чек-ина и вручную из профиля.
  bool refreshDecisionOutcomes({DateTime? now}) {
    final at = now ?? DateTime.now();
    var changed = false;
    for (var i = 0; i < decisions.length; i++) {
      final entry = decisions[i];
      if (entry.outcome != null && entry.outcome!['final'] == true) continue;
      final outcome = outcomeFor(
        date: entry.date,
        chosenArm: entry.chosenArm,
        session: entry.session,
        checkins: checkins,
        now: at,
      );
      if (outcome == null) continue;
      decisions[i] = entry.withOutcome(outcome.toJson());
      changed = true;
    }
    if (changed) {
      notifyListeners();
      _persist();
    }
    return changed;
  }

  void _attachSessionOutcome({
    required bool completed,
    required int rpe,
    required int completedExercises,
    required int totalExercises,
  }) {
    final today = dateKey(DateTime.now());
    for (var i = 0; i < decisions.length; i++) {
      final entry = decisions[i];
      if (entry.date != today || entry.session != null) continue;
      decisions[i] = entry.withSession({
        'completed': completed,
        'rpe': rpe,
        'completed_exercises': completedExercises,
        'total_exercises': totalExercises,
      });
      _persist();
      return;
    }
  }

  // ---------- тренировки ----------
  bool get hadSessionToday => sessions.any((s) =>
      s.status == 'completed' && sameDay(s.finished, DateTime.now()));

  List<SessionData> get todaySessions => sessions
      .where((s) => s.status == 'completed' && sameDay(s.finished, DateTime.now()))
      .toList();

  Recommendation? get recommendation {
    if (!hasCycleData || catalog.isEmpty) return null;
    final base = recommend(
      catalog: catalog,
      phase: phase,
      cycleDay: currentDay ?? 1,
      cycleLength: cycleLength,
      checkin: checkins[dateKey(DateTime.now())],
      hadSessionToday: hadSessionToday,
      level: level,
      equipment: equipment,
      delayedDays: delayedDays,
      today: DateTime.now(),
    );
    if (recMode != 'policy') return base;

    // Эксплуатация политики: arm выбирает артефакт, тренировка — из каталога.
    final shadow = shadowFor(base);
    final arm = shadow?.chosenArm;
    if (shadow == null || arm == null) return base;
    final candidates = catalog
        .where((w) =>
            w.arm == arm &&
            w.equipment.every(equipment.contains) &&
            (w.phases.contains(phase) || w.phases.contains('any')))
        .toList();
    if (candidates.isEmpty) return base;
    final now = DateTime.now();
    final rnd = math.Random(now.year * 10000 + now.month * 100 + now.day);
    final workout = candidates[rnd.nextInt(candidates.length)];
    return Recommendation(
      arm: arm,
      workout: workout,
      allowedArms: base.allowedArms,
      scores: shadow.scores,
      reasons: [
        ...base.reasons,
        'Источник: политика v${policy!.version} (пилотная сборка 1.3.0)',
      ],
      filters: base.filters,
      hadSessionToday: base.hadSessionToday,
      confidenceLow: base.confidenceLow,
    );
  }

  List<Workout> get filteredCatalog => catalog;

  /// План на сегодня: состав собирается персонально и меняется день ото дня.
  List<Exercise> planFor(Workout workout) {
    final today = dateKey(DateTime.now());
    if (_plansDay != today) {
      _plans.clear();
      _plansDay = today;
    }
    return _plans.putIfAbsent(
      workout.id,
      () => planExercises(
        catalog: catalog,
        workout: workout,
        userName: name,
        level: level,
        equipment: equipment,
        day: DateTime.now(),
        recentIds: recentExerciseIds,
        salt: _planNonce,
      ),
    );
  }

  /// Пересобрать состав (кнопка «Обновить подбор»).
  void reshufflePlan(Workout workout) {
    _plans.remove(workout.id);
    _planNonce++;
    notifyListeners();
  }

  /// Варианты замены для упражнения под индексом.
  List<Exercise> swapOptionsFor(Workout workout, int index) {
    final plan = planFor(workout);
    if (plan.isEmpty || index < 0 || index >= plan.length) return const [];
    return alternativesFor(
      catalog: catalog,
      workout: workout,
      currentPlan: plan,
      current: plan[index],
      level: level,
      equipment: equipment,
      userName: name,
      day: DateTime.now(),
    );
  }

  void swapExercise(Workout workout, int index, Exercise replacement) {
    final plan = _plans[workout.id];
    if (plan == null || index < 0 || index >= plan.length) return;
    plan[index] = replacement;
    notifyListeners();
  }

  void addSession({
    required Workout workout,
    required DateTime startedAt,
    required int rpe,
    required int completedExercises,
    required bool completed,
  }) {
    final plan = _plans[workout.id];
    final ids = plan?.map((e) => e.id).toList() ?? workout.exercises.map((e) => e.id).toList();
    sessions.insert(
      0,
      SessionData(
        id: '${DateTime.now().microsecondsSinceEpoch}',
        workoutId: workout.id,
        workoutTitle: workout.title,
        startedAt: startedAt.toIso8601String(),
        finishedAt: DateTime.now().toIso8601String(),
        status: completed ? 'completed' : 'abandoned',
        rpe: rpe,
        completedExercises: completedExercises,
        totalExercises: plan?.length ?? workout.exercises.length,
      ),
    );
    recentExerciseIds = [...ids, ...recentExerciseIds].take(30).toList();
    _attachSessionOutcome(
      completed: completed,
      rpe: rpe,
      completedExercises: completedExercises,
      totalExercises: plan?.length ?? workout.exercises.length,
    );
    notifyListeners();
    _persist();
  }

  void toggleFavorite(Workout workout) {
    if (favorites.contains(workout.id)) {
      favorites.remove(workout.id);
    } else {
      favorites.add(workout.id);
    }
    notifyListeners();
    _persist();
  }

  // ---------- статистика ----------
  List<SessionData> sessionsSince(Duration window) {
    final from = DateTime.now().subtract(window);
    return sessions.where((s) => s.finished.isAfter(from)).toList();
  }

  int get streakDays {
    var streak = 0;
    var cursor = DateTime.now();
    for (var i = 0; i < 365; i++) {
      final key = dateKey(cursor);
      final hasCheckin = checkins.containsKey(key) && !checkins[key]!.isEmpty;
      final hasWorkout = sessions.any((s) => s.status == 'completed' && sameDay(s.finished, cursor));
      if (!hasCheckin && !hasWorkout) {
        if (i == 0) {
          cursor = cursor.subtract(const Duration(days: 1));
          continue;
        }
        break;
      }
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  Future<void> resetAll() async {
    await Store.clear();
    onboarded = false;
    name = '';
    level = 'beginner';
    goal = 'tone';
    equipment = {'none'};
    consentVersion = 0;
    consentedAt = null;
    recMode = policy == null ? 'rules' : 'policy';
    cycleLength = 28;
    periodLength = 5;
    periods = [];
    checkins = {};
    sessions = [];
    favorites = {};
    decisions = [];
    _lastDecisionKey = null;
    notifyListeners();
  }
}

bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String energyText({required Checkin? checkin, required String phase, required int delayedDays}) {
  final pain = checkin?.pain;
  final mood = checkin?.mood;
  if ((pain != null && pain >= 5) || (mood != null && mood <= 3)) {
    return 'Энергия снижена — нужен отдых и лёгкая активность.';
  }
  if (delayedDays > 7) {
    return 'Цикл сдвинулся — ориентируйтесь на самочувствие, нагрузку лучше снизить.';
  }
  if (phase == 'ovulatory') {
    return 'Энергия на максимуме — время для силовых рекордов!';
  }
  return 'Энергия в норме — отличная база для прогресса.';
}
