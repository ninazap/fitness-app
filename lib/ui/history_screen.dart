import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../models.dart';
import 'theme.dart';
import 'widgets.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final week = app.sessionsSince(const Duration(days: 7));
    final month = app.sessionsSince(const Duration(days: 30));
    final weekMinutes = week.fold<int>(0, (sum, s) => sum + s.duration.inMinutes);
    final monthMinutes = month.fold<int>(0, (sum, s) => sum + s.duration.inMinutes);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('История')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Row(
            children: [
              StatTile(value: '${week.length}', label: 'тренировок\nза 7 дней'),
              const SizedBox(width: 10),
              StatTile(value: '$weekMinutes', label: 'минут\nза 7 дней'),
              const SizedBox(width: 10),
              StatTile(value: '${app.streakDays}', label: 'дней\nподряд'),
            ],
          ),
          const SizedBox(height: 10),
          CardBox(
            child: Row(
              children: [
                Expanded(child: Text('За 30 дней: ${month.length} ${plural(month.length, ['тренировка', 'тренировки', 'тренировок'])}', style: body)),
                Text('$monthMinutes мин', style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary)),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const SectionTitle('Все тренировки'),
          if (app.sessions.isEmpty)
            const EmptyState(
              title: 'Пока нет тренировок',
              message: 'Начните с рекомендации на вкладке «Сегодня» — запись появится здесь.',
            )
          else
            ...app.sessions.map((s) => _sessionCard(s)),
          const SizedBox(height: 16),
          const Text(
            'Здесь сохраняются завершённые тренировки: длительность, число упражнений и оценка тяжести (RPE).',
            style: caption,
          ),
        ],
      ),
    );
  }

  Widget _sessionCard(SessionData s) {
    final d = s.finished;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: cardDecoration(radius: 14),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: softDecoration(radius: 12),
            child: Icon(
              s.status == 'completed' ? Icons.check_circle_outline : Icons.remove_circle_outline,
              color: s.status == 'completed' ? AppColors.success : AppColors.textSecondary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.workoutTitle, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                const SizedBox(height: 3),
                Text(
                  '${humanDate(d)} · ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')} · '
                  '${formatDuration(s.duration)} · ${s.completedExercises}/${s.totalExercises} упражнений',
                  style: caption,
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: softDecoration(radius: 8),
            child: Text('RPE ${s.rpe}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary)),
          ),
        ],
      ),
    );
  }
}
