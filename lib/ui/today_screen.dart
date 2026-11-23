import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../models.dart';
import '../recommendation.dart';
import 'theme.dart';
import 'widgets.dart';
import 'workout_detail_screen.dart';

class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key});

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Доброе утро';
    if (h < 18) return 'Добрый день';
    return 'Добрый вечер';
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final rec = app.recommendation;
    final checkin = app.todayCheckin;

    if (rec != null) {
      // Shadow-лог: одно решение на контекст (ТЗ FR-REC-02/03).
      WidgetsBinding.instance.addPostFrameCallback((_) => app.logRecommendation(rec));
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Твой тренер')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Text('${_greeting()}, ${app.name.isEmpty ? 'Пользователь' : app.name}', style: h1),
          const SizedBox(height: 4),
          if (app.hasCycleData)
            Text(
              '${app.currentDay}-й день цикла · ${shortPhase(app.phase).toLowerCase()}'
              '${app.delayedDays > 0 ? ' · задержка ${app.delayedDays} дн.' : ''}'
              '${app.delayedDays == 0 && (app.daysUntilForecast ?? 0) > 0 ? ' · до менструации ${app.daysUntilForecast} дн.' : ''}',
              style: secondary,
            )
          else
            const Text('Данные цикла не заполнены', style: secondary),
          const SizedBox(height: 18),
          if (!app.hasCycleData)
            EmptyState(
              title: 'Начнём с цикла',
              message: 'Откройте вкладку «Цикл» и отметьте первый день последней менструации — '
                  'от этой даты зависит подбор тренировок.',
            ),
          if (app.hasCycleData) ...[
            _phaseCard(app, checkin),
            const SizedBox(height: 22),
            const SectionTitle('Как вы себя чувствуете?'),
            CardBox(child: _checkinBlock(context, app, checkin)),
            const SizedBox(height: 22),
            SectionTitle(
              'Тренировка на сегодня',
              trailing: rec == null
                  ? null
                  : TextButton(
                      onPressed: () => _showWhy(context, rec),
                      child: const Text('Почему?'),
                    ),
            ),
            if (app.todaySessions.isNotEmpty) _doneCard(context, app) else if (rec != null) _recommendationCard(context, app, rec),
          ],
          const SizedBox(height: 24),
          const DisclaimerBox(),
        ],
      ),
    );
  }

  Widget _phaseCard(AppState app, Checkin checkin) {
    final energy = energyText(checkin: checkin, phase: app.phase, delayedDays: app.delayedDays);
    final progress = ((app.currentDay ?? 1) / app.cycleLength).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(18)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('ТЕКУЩАЯ ФАЗА', style: TextStyle(fontSize: 11, letterSpacing: 1.2, color: Colors.white.withValues(alpha: 0.75))),
          const SizedBox(height: 8),
          Text(
            phaseLabel(app.phase),
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white),
          ),
          const SizedBox(height: 10),
          Text(energy, style: TextStyle(fontSize: 14, color: Colors.white.withValues(alpha: 0.92), height: 1.3)),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: Colors.white24,
              valueColor: const AlwaysStoppedAnimation(Colors.white),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'День ${app.currentDay ?? 1} из ${app.cycleLength}'
            '${app.avgCycleLength != null ? ' · средняя ${app.avgCycleLength} дн.' : ''}',
            style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.85)),
          ),
        ],
      ),
    );
  }

  Widget _checkinBlock(BuildContext context, AppState app, Checkin checkin) {
    void update(Checkin next) => app.updateCheckin(DateTime.now(), next);

    // Показываем нейтральные значения, пока пользователь не двинул шкалу:
    // в правилах незаполненный чек-ин всё равно считается отсутствующим.
    final sleep = checkin.sleep ?? 7.0;
    final stress = checkin.stress ?? 3;
    final energy = checkin.energy ?? 3;
    final pain = checkin.pain ?? 0;
    final mood = checkin.mood ?? 5;

    return Column(
      children: [
        ScaleSlider(
          title: 'Сон',
          icon: Icons.bedtime_outlined,
          valueLabel: '${sleep.toStringAsFixed(1)} ч',
          value: sleep,
          min: 0,
          max: 12,
          divisions: 24,
          onChanged: (v) => update(checkin.copy()..sleep = v),
        ),
        ScaleSlider(
          title: 'Стресс',
          icon: Icons.bolt_outlined,
          valueLabel: '$stress',
          value: stress.toDouble(),
          min: 1,
          max: 5,
          divisions: 4,
          onChanged: (v) => update(checkin.copy()..stress = v.round()),
        ),
        ScaleSlider(
          title: 'Энергия',
          icon: Icons.battery_charging_full,
          valueLabel: '$energy',
          value: energy.toDouble(),
          min: 1,
          max: 5,
          divisions: 4,
          onChanged: (v) => update(checkin.copy()..energy = v.round()),
        ),
        ScaleSlider(
          title: 'Боль',
          icon: Icons.healing_outlined,
          valueLabel: '$pain',
          value: pain.toDouble(),
          min: 0,
          max: 10,
          divisions: 10,
          onChanged: (v) => update(checkin.copy()..pain = v.round()),
        ),
        ScaleSlider(
          title: 'Настроение',
          icon: Icons.mood_outlined,
          valueLabel: '$mood',
          value: mood.toDouble(),
          min: 0,
          max: 10,
          divisions: 10,
          onChanged: (v) => update(checkin.copy()..mood = v.round()),
        ),
        const Text(
          'Оценки сохраняются автоматически и влияют на рекомендацию.',
          style: caption,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _recommendationCard(BuildContext context, AppState app, Recommendation rec) {
    final info = armInfo[rec.arm]!;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(18)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(6)),
            child: Text(info.badge,
                style: const TextStyle(fontSize: 10, letterSpacing: 1, fontWeight: FontWeight.bold, color: Colors.white)),
          ),
          const SizedBox(height: 12),
          Text(rec.workout.title,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white)),
          const SizedBox(height: 6),
          Text(
            '${rec.workout.minutes} мин · ${_levelLabel(rec.workout.level)} · ${rec.workout.exercises.length} упражнений',
            style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.85)),
          ),
          const SizedBox(height: 12),
          Text(info.description,
              style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.9), height: 1.3)),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => WorkoutDetailScreen(workout: rec.workout)),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: AppColors.primary,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Начать тренировку', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _doneCard(BuildContext context, AppState app) {
    final session = app.todaySessions.first;
    return CardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.check_circle, color: AppColors.success),
              const SizedBox(width: 8),
              const Expanded(child: Text('Тренировка выполнена', style: h3)),
            ],
          ),
          const SizedBox(height: 8),
          Text('${session.workoutTitle} · ${formatDuration(session.duration)} · RPE ${session.rpe}/10', style: secondary),
          const SizedBox(height: 12),
          if (app.recommendation != null)
            Text('На сегодня достаточно. Если хочется двигаться — выберите восстановление.',
                style: secondary.copyWith(color: AppColors.textPrimary)),
        ],
      ),
    );
  }

  void _showWhy(BuildContext context, Recommendation rec) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) {
        final sorted = rec.scores.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Почему эта тренировка', style: h2),
              const SizedBox(height: 12),
              ...rec.reasons.map((r) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.circle, size: 6, color: AppColors.primary),
                        const SizedBox(width: 8),
                        Expanded(child: Text(r, style: body)),
                      ],
                    ),
                  )),
              if (rec.filters.isNotEmpty) ...[
                const SizedBox(height: 10),
                const Text('Ограничения безопасности', style: h3),
                const SizedBox(height: 6),
                ...rec.filters.map((f) => Text('• $f', style: secondary)),
              ],
              const SizedBox(height: 16),
              const Text('Оценка соответствия', style: h3),
              const SizedBox(height: 8),
              ...sorted.take(4).map((e) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        SizedBox(width: 132, child: Text(armInfo[e.key]?.title ?? e.key, style: caption)),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: e.value,
                              minHeight: 8,
                              backgroundColor: AppColors.chip,
                              valueColor: AlwaysStoppedAnimation(
                                e.key == rec.arm ? AppColors.primary : AppColors.primaryLight,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text('${(e.value * 100).round()}%', style: caption),
                      ],
                    ),
                  )),
              const SizedBox(height: 10),
              const Text(
                'Рекомендация учитывает фазу цикла, сон, стресс и самочувствие. '
                'Чем больше отметок вы заполняете, тем точнее подбор.',
                style: caption,
              ),
            ],
          ),
        );
      },
    );
  }

  String _levelLabel(String level) => switch (level) {
        'beginner' => 'новичок',
        'intermediate' => 'средний',
        _ => 'продвинутый',
      };
}
