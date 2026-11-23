/// Лог решений рекомендателя — ТЗ §7.9 / FR-REC-02.
///
/// Формат совпадает с тем, что принимает ml-stand/ingest_app_logs.py:
/// контекст, допустимые arm, показанный arm, скоры политики, источник,
/// версии, propensity и исход сессии (после завершения тренировки).
class DecisionEntry {
  final String id;
  final String date;
  final String mode; // rules | shadow
  final Map<String, dynamic> context;
  final List<String> allowedArms;
  final String chosenArm;
  final String? policyChosenArm;
  final Map<String, double> scores;
  final String source;
  final int? policyVersion;
  final int filtersVersion;
  final double propensity;
  final Map<String, dynamic>? session;
  final Map<String, dynamic>? outcome;

  const DecisionEntry({
    required this.id,
    required this.date,
    required this.mode,
    required this.context,
    required this.allowedArms,
    required this.chosenArm,
    required this.policyChosenArm,
    required this.scores,
    required this.source,
    required this.policyVersion,
    required this.filtersVersion,
    required this.propensity,
    this.session,
    this.outcome,
  });

  DecisionEntry withSession(Map<String, dynamic> outcomeSession) => DecisionEntry(
        id: id,
        date: date,
        mode: mode,
        context: context,
        allowedArms: allowedArms,
        chosenArm: chosenArm,
        policyChosenArm: policyChosenArm,
        scores: scores,
        source: source,
        policyVersion: policyVersion,
        filtersVersion: filtersVersion,
        propensity: propensity,
        session: outcomeSession,
        outcome: outcome,
      );

  DecisionEntry withOutcome(Map<String, dynamic> newOutcome) => DecisionEntry(
        id: id,
        date: date,
        mode: mode,
        context: context,
        allowedArms: allowedArms,
        chosenArm: chosenArm,
        policyChosenArm: policyChosenArm,
        scores: scores,
        source: source,
        policyVersion: policyVersion,
        filtersVersion: filtersVersion,
        propensity: propensity,
        session: session,
        outcome: newOutcome,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date,
        'mode': mode,
        'context': context,
        'allowed_arms': allowedArms,
        'chosen_arm': chosenArm,
        'policy_chosen_arm': policyChosenArm,
        'scores': scores,
        'source': source,
        'policy_version': policyVersion,
        'filters_version': filtersVersion,
        'propensity': propensity,
        'session': session,
        'outcome': outcome,
      };

  factory DecisionEntry.fromJson(Map<String, dynamic> json) => DecisionEntry(
        id: json['id'] as String,
        date: json['date'] as String,
        mode: json['mode'] as String? ?? 'rules',
        context: (json['context'] as Map?)?.cast<String, dynamic>() ?? const {},
        allowedArms: (json['allowed_arms'] as List?)?.cast<String>() ?? const [],
        chosenArm: json['chosen_arm'] as String,
        policyChosenArm: json['policy_chosen_arm'] as String?,
        scores: ((json['scores'] as Map?) ?? const {})
            .map((key, value) => MapEntry(key.toString(), (value as num).toDouble())),
        source: json['source'] as String? ?? 'rules',
        policyVersion: (json['policy_version'] as num?)?.toInt(),
        filtersVersion: (json['filters_version'] as num?)?.toInt() ?? 1,
        propensity: (json['propensity'] as num?)?.toDouble() ?? 1.0,
        session: (json['session'] as Map?)?.cast<String, dynamic>(),
        outcome: (json['outcome'] as Map?)?.cast<String, dynamic>(),
      );
}
