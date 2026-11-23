import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'sha256.dart';

/// Контракт артефакта политики — ТЗ §7.8.
///
/// Скор: score = theta^T x + alpha * ||L^T x||, где L — нижний
/// треугольный множитель Холецкого матрицы A^{-1} (обратной к матрице
/// Грама). Формула посчитана так же, как в ml-stand/policy_io.py;
/// совпадение проверяется фикстурами (см. test/policy_test.dart).
class ArmParams {
  final List<double> theta;
  final List<List<double>> l;

  const ArmParams({required this.theta, required this.l});

  factory ArmParams.fromJson(Map<String, dynamic> json) => ArmParams(
        theta: (json['theta'] as List).map((value) => (value as num).toDouble()).toList(),
        l: (json['l'] as List)
            .map((row) => (row as List).map((value) => (value as num).toDouble()).toList())
            .toList(),
      );
}

class PolicyContext {
  final String phase;
  final int cycleDay;
  final int cycleLength;
  final int? pain;
  final int? mood;
  final int? energy;
  final int? stress;
  final double? sleep;
  final int delayed;
  final bool sessionToday;
  final int? daysSinceSession;
  final bool checkinPresent;

  const PolicyContext({
    required this.phase,
    required this.cycleDay,
    required this.cycleLength,
    required this.pain,
    required this.mood,
    required this.energy,
    required this.stress,
    required this.sleep,
    required this.delayed,
    required this.sessionToday,
    required this.daysSinceSession,
    required this.checkinPresent,
  });

  factory PolicyContext.fromJson(Map<String, dynamic> json) {
    int? asInt(String key) => json[key] == null ? null : (json[key] as num).toInt();
    return PolicyContext(
      phase: json['phase'] as String,
      cycleDay: asInt('cycle_day') ?? 1,
      cycleLength: asInt('cycle_length') ?? 28,
      pain: asInt('pain'),
      mood: asInt('mood'),
      energy: asInt('energy'),
      stress: asInt('stress'),
      sleep: json['sleep'] == null ? null : (json['sleep'] as num).toDouble(),
      delayed: asInt('delayed') ?? 0,
      sessionToday: json['session_today'] == true,
      daysSinceSession: asInt('days_since_session'),
      checkinPresent: json['checkin_present'] == true,
    );
  }
}

/// Признаки политики, feature_schema_version = 1.
///
/// Порядок и нормировки совпадают с policy_io.py::features. Нейтральные
/// значения отсутствующего чек-ина — те же, что в Python-стенде.
List<double> policyFeatures(PolicyContext context) {
  double clip(double value, double lo, double hi) => value < lo ? lo : (value > hi ? hi : value);
  double normalized(double? value, double fallback, double scale) =>
      clip((value ?? fallback) / scale, 0.0, 1.0);

  final phase = context.phase;
  final daysSince = context.daysSinceSession;
  return [
    1.0,
    clip((context.cycleDay - 1.0) / (context.cycleLength <= 0 ? 1.0 : context.cycleLength), 0.0, 1.0),
    phase == 'menstrual' ? 1.0 : 0.0,
    phase == 'follicular' ? 1.0 : 0.0,
    phase == 'ovulatory' ? 1.0 : 0.0,
    phase == 'luteal' ? 1.0 : 0.0,
    normalized(context.pain?.toDouble(), 2.5, 10.0),
    normalized(context.mood?.toDouble(), 5.0, 10.0),
    clip(((context.energy ?? 3.0) - 1.0) / 4.0, 0.0, 1.0),
    clip(((context.stress ?? 3.0) - 1.0) / 4.0, 0.0, 1.0),
    normalized(context.sleep, 7.0, 12.0),
    clip(context.delayed / 14.0, 0.0, 1.0),
    context.sessionToday ? 1.0 : 0.0,
    daysSince == null ? 1.0 : clip(daysSince / 14.0, 0.0, 1.0),
  ];
}

class PolicyArtifact {
  static const assetPath = 'assets/policy.json';

  final int schema;
  final int version;
  final int featureSchemaVersion;
  final int filtersVersion;
  final double alpha;
  final List<String> arms;
  final List<String> features;
  final Map<String, ArmParams> params;
  final String checksum;
  final Map<String, dynamic> meta;

  const PolicyArtifact({
    required this.schema,
    required this.version,
    required this.featureSchemaVersion,
    required this.filtersVersion,
    required this.alpha,
    required this.arms,
    required this.features,
    required this.params,
    required this.checksum,
    required this.meta,
  });

  static const expectedFeatures = [
    'bias',
    'cycle_day_norm',
    'phase_menstrual',
    'phase_follicular',
    'phase_ovulatory',
    'phase_luteal',
    'pain_norm',
    'mood_norm',
    'energy_norm',
    'stress_norm',
    'sleep_norm',
    'delayed_norm',
    'session_today',
    'days_since_session_norm',
  ];

  static const expectedArms = [
    'recovery',
    'mobility',
    'light_strength_lower',
    'cardio_moderate',
    'strength',
    'full_body_intense',
  ];

  /// Загружает артефакт из assets; при любой ошибке возвращает null —
  /// приложение продолжает работать на правилах (fallback ТЗ §7.9/FR-REC-04).
  static Future<PolicyArtifact?> load({AssetBundle? bundle}) async {
    try {
      final raw = await (bundle ?? rootBundle).loadString(assetPath);
      return PolicyArtifact.parse(raw);
    } catch (error) {
      debugPrint('policy load failed: $error');
      return null;
    }
  }

  factory PolicyArtifact.parse(String raw) {
    const suffix = ',"checksum":"';
    final index = raw.lastIndexOf(suffix);
    if (index < 0) {
      throw const FormatException('policy.json: нет поля checksum');
    }
    // Файл записан как canonical JSON + последнее поле checksum,
    // поэтому payload без checksum — это префикс + закрывающая скобка.
    final payloadText = raw.substring(0, index) + '}';
    final checksumRest = raw.substring(index + suffix.length);
    final checksumEnd = checksumRest.indexOf('"');
    if (checksumEnd < 0) {
      throw const FormatException('policy.json: битый checksum');
    }
    final checksum = checksumRest.substring(0, checksumEnd);
    final actual = 'sha256:${Sha256.hex(payloadText)}';
    if (actual != checksum) {
      throw FormatException('policy.json: checksum не совпадает ($actual != $checksum)');
    }

    final json = jsonDecode(payloadText) as Map<String, dynamic>;
    final schema = (json['schema'] as num).toInt();
    if (schema != 1) {
      throw FormatException('policy.json: неподдерживаемая schema $schema');
    }
    final featureSchemaVersion = (json['feature_schema_version'] as num).toInt();
    if (featureSchemaVersion != 1) {
      throw FormatException('policy.json: feature_schema_version $featureSchemaVersion не поддерживается');
    }
    final filtersVersion = (json['filters_version'] as num).toInt();
    final arms = (json['arms'] as List).cast<String>();
    final features = (json['features'] as List).cast<String>();
    if (!listEquals(arms, expectedArms) || !listEquals(features, expectedFeatures)) {
      throw const FormatException('policy.json: другой порядок arm/признаков');
    }
    final rawParams = json['params'] as Map<String, dynamic>;
    final params = <String, ArmParams>{
      for (final arm in arms) arm: ArmParams.fromJson(rawParams[arm] as Map<String, dynamic>),
    };
    return PolicyArtifact(
      schema: schema,
      version: (json['version'] as num).toInt(),
      featureSchemaVersion: featureSchemaVersion,
      filtersVersion: filtersVersion,
      alpha: (json['alpha'] as num).toDouble(),
      arms: arms,
      features: features,
      params: params,
      checksum: checksum,
      meta: (json['meta'] as Map?)?.cast<String, dynamic>() ?? const {},
    );
  }

  double score(String arm, List<double> x) {
    final params = this.params[arm];
    if (params == null) {
      throw ArgumentError('policy.json: нет arm $arm');
    }
    var base = 0.0;
    for (var i = 0; i < x.length; i++) {
      base += params.theta[i] * x[i];
    }
    var variance = 0.0;
    for (var i = 0; i < x.length; i++) {
      var row = 0.0;
      for (var j = 0; j <= i; j++) {
        row += params.l[i][j] * x[j];
      }
      variance += row * row;
    }
    return base + alpha * math.sqrt(math.max(variance, 0.0));
  }

  Map<String, double> scores(List<double> x) => {
        for (final arm in arms) arm: score(arm, x),
      };

  /// argmax по разрешённым arm; при равенстве берёт первый по порядку arms.
  String? choose(List<double> x, Iterable<String> allowed) {
    final allowedSet = allowed.toSet();
    final scores = this.scores(x);
    String? bestArm;
    var bestScore = double.negativeInfinity;
    for (final arm in arms) {
      if (!allowedSet.contains(arm)) continue;
      final value = scores[arm]!;
      if (bestArm == null || value > bestScore) {
        bestArm = arm;
        bestScore = value;
      }
    }
    return bestArm;
  }
}

class ShadowDecision {
  final String? chosenArm;
  final Map<String, double> scores;
  final int policyVersion;

  const ShadowDecision({required this.chosenArm, required this.scores, required this.policyVersion});
}
