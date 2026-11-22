import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../models.dart';
import 'guided_session_screen.dart';
import 'theme.dart';
import 'widgets.dart';

class WorkoutDetailScreen extends StatelessWidget {
  final Workout workout;

  const WorkoutDetailScreen({super.key, required this.workout});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final favorite = app.favorites.contains(workout.id);
    final plan = app.planFor(workout);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(workout.title, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: 'Обновить подбор',
            onPressed: () {
              app.reshufflePlan(workout);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Подобрали другой состав упражнений')),
              );
            },
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            onPressed: () => app.toggleFavorite(workout),
            icon: Icon(favorite ? Icons.favorite : Icons.favorite_border,
                color: favorite ? AppColors.primary : AppColors.textSecondary),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
        children: [
          Text(workout.title, style: h1),
          const SizedBox(height: 6),
          Text(
            '${workout.minutes} мин · ${_level(workout.level)} · ${plan.length} упражнений',
            style: secondary,
          ),
          const SizedBox(height: 10),
          Text(workout.description, style: body),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: softDecoration(),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.auto_awesome, size: 18, color: AppColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Состав на сегодня подобран под ваш уровень, инвентарь и прошлые тренировки. '
                    'Завтра набор будет другим — любое упражнение можно заменить.',
                    style: caption.copyWith(color: AppColors.textPrimary),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const SectionTitle('Упражнения на сегодня'),
          ...List.generate(plan.length, (i) => _exerciseCard(context, app, plan[i], i)),
          const SizedBox(height: 6),
          const Text(
            'Тренировка идёт по таймеру: приложение подскажет, когда работать и когда отдыхать, '
            'и само отметит выполненные упражнения.',
            style: caption,
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: const BoxDecoration(
            color: Colors.white,
            boxShadow: [BoxShadow(color: Color(0x0D000000), blurRadius: 10, offset: Offset(0, -4))],
          ),
          child: PrimaryButton(
            label: 'Начать тренировку',
            icon: Icons.play_arrow,
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => GuidedSessionScreen(workout: workout, exercises: plan),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _exerciseCard(BuildContext context, AppState app, Exercise e, int index) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: cardDecoration(radius: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: 84,
              height: 84,
              color: Colors.white,
              child: e.hasImage
                  ? Image.asset(e.imagePath, fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const Icon(Icons.fitness_center, color: AppColors.primary))
                  : const Icon(Icons.fitness_center, color: AppColors.primary),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(e.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Заменить упражнение',
                      onPressed: () => _showSwap(context, app, index),
                      icon: const Icon(Icons.swap_horiz, size: 20, color: AppColors.primary),
                    ),
                  ],
                ),
                Text(e.prescription, style: caption),
                if (e.technique.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(e.technique, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.35)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showSwap(BuildContext context, AppState app, int index) {
    final options = app.swapOptionsFor(workout, index);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Чем заменить', style: h2),
            const SizedBox(height: 4),
            Text('Подобрано под ваш уровень и инвентарь', style: secondary),
            const SizedBox(height: 12),
            if (options.isEmpty)
              const Text('Подходящих вариантов нет', style: secondary)
            else
              ...options.map((o) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        width: 52,
                        height: 52,
                        color: Colors.white,
                        child: o.hasImage
                            ? Image.asset(o.imagePath, fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) =>
                                    const Icon(Icons.fitness_center, color: AppColors.primary))
                            : const Icon(Icons.fitness_center, color: AppColors.primary),
                      ),
                    ),
                    title: Text(o.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    subtitle: Text(o.prescription, style: caption),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      app.swapExercise(workout, index, o);
                      Navigator.pop(context);
                    },
                  )),
          ],
        ),
      ),
    );
  }

  String _level(String level) => switch (level) {
        'beginner' => 'новичок',
        'intermediate' => 'средний',
        _ => 'продвинутый',
      };
}
