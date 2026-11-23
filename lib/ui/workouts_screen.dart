import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../models.dart';
import '../recommendation.dart';
import 'history_screen.dart';
import 'theme.dart';
import 'widgets.dart';
import 'workout_detail_screen.dart';

class WorkoutsScreen extends StatefulWidget {
  const WorkoutsScreen({super.key});

  @override
  State<WorkoutsScreen> createState() => _WorkoutsScreenState();
}

class _WorkoutsScreenState extends State<WorkoutsScreen> {
  String equipmentFilter = 'none';
  bool favoritesOnly = false;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final rec = app.recommendation;
    if (rec != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => app.logRecommendation(rec));
    }

    var workouts = app.catalog.where((w) {
      if (equipmentFilter == 'none') return w.equipment.isEmpty;
      if (equipmentFilter != 'all') return w.equipment.contains(equipmentFilter);
      return true;
    }).toList();
    if (favoritesOnly) workouts = workouts.where((w) => app.favorites.contains(w.id)).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Тренировки'),
        actions: [
          IconButton(
            tooltip: 'История',
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HistoryScreen())),
            icon: const Icon(Icons.history),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          if (rec != null) ...[
            _recommendationBanner(context, rec),
            const SizedBox(height: 20),
          ],
          const Text('Каталог', style: h2),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChipTag(label: 'Все', selected: equipmentFilter == 'all', onTap: () => setState(() => equipmentFilter = 'all')),
                ChipTag(label: 'Без инвентаря', selected: equipmentFilter == 'none', onTap: () => setState(() => equipmentFilter = 'none')),
                ChipTag(label: 'Гантели', selected: equipmentFilter == 'dumbbells', onTap: () => setState(() => equipmentFilter = 'dumbbells')),
                ChipTag(label: 'Резинка', selected: equipmentFilter == 'resistance_band', onTap: () => setState(() => equipmentFilter = 'resistance_band')),
                ChipTag(
                  label: 'Избранное',
                  selected: favoritesOnly,
                  onTap: () => setState(() => favoritesOnly = !favoritesOnly),
                ),
                const SizedBox(width: 16),
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (workouts.isEmpty)
            const EmptyState(title: 'Ничего не нашлось', message: 'Сбросьте фильтры или добавьте тренировки в избранное.')
          else
            ...workouts.map((w) => _workoutCard(context, app, w)),
        ],
      ),
    );
  }

  Widget _recommendationBanner(BuildContext context, Recommendation rec) {
    final info = armInfo[rec.arm]!;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(18)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('РЕКОМЕНДАЦИЯ НА СЕГОДНЯ · ${info.badge}',
              style: TextStyle(fontSize: 10, letterSpacing: 1, fontWeight: FontWeight.bold, color: Colors.white.withValues(alpha: 0.8))),
          const SizedBox(height: 10),
          Text(rec.workout.title, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold, color: Colors.white)),
          const SizedBox(height: 4),
          Text('${rec.workout.minutes} мин · ${rec.workout.exercises.length} упражнений',
              style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.85))),
          const SizedBox(height: 14),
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
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Открыть тренировку', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _workoutCard(BuildContext context, AppState app, Workout w) {
    final favorite = app.favorites.contains(w.id);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: cardDecoration(radius: 14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => WorkoutDetailScreen(workout: w))),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: softDecoration(radius: 12),
                child: Icon(_iconForArm(w.arm), color: AppColors.primary, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(w.title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text(
                      '${w.minutes} мин · ${_level(w.level)} · ${_equipment(w.equipment)}',
                      style: caption,
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => app.toggleFavorite(w),
                icon: Icon(
                  favorite ? Icons.favorite : Icons.favorite_border,
                  color: favorite ? AppColors.primary : AppColors.textSecondary,
                  size: 22,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _iconForArm(String arm) => switch (arm) {
        'recovery' => Icons.self_improvement,
        'mobility' => Icons.accessibility_new,
        'light_strength_lower' => Icons.directions_walk,
        'strength' => Icons.fitness_center,
        'full_body_intense' => Icons.local_fire_department,
        _ => Icons.directions_run,
      };

  String _level(String level) => switch (level) {
        'beginner' => 'новичок',
        'intermediate' => 'средний',
        _ => 'продвинутый',
      };

  String _equipment(List<String> equipment) {
    if (equipment.isEmpty) return 'без инвентаря';
    return equipment
        .map((e) => switch (e) {
              'dumbbells' => 'гантели',
              'resistance_band' => 'резинка',
              'mat' => 'коврик',
              _ => e,
            })
        .join(', ');
  }
}
