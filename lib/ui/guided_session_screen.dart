import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../models.dart';
import 'theme.dart';

class GuidedSessionScreen extends StatefulWidget {
  final Workout workout;
  final List<Exercise>? exercises;

  const GuidedSessionScreen({super.key, required this.workout, this.exercises});

  @override
  State<GuidedSessionScreen> createState() => _GuidedSessionScreenState();
}

class _GuidedSessionScreenState extends State<GuidedSessionScreen> {
  static const _prepareSeconds = 5;

  late final DateTime startedAt = DateTime.now();
  late final List<Exercise> _exercises;
  Timer? _timer;
  int index = 0;
  String phase = 'prepare';
  int remaining = _prepareSeconds;
  bool paused = false;
  bool finished = false;
  final Set<int> completed = {};

  List<Exercise> get exercises => _exercises;
  Exercise get current => exercises[index];

  @override
  void initState() {
    super.initState();
    _exercises = List.of(widget.exercises ?? widget.workout.exercises);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _tick() {
    if (paused || finished) return;
    if (remaining > 1) {
      setState(() => remaining--);
      return;
    }
    setState(() => remaining = 0);
    _onPhaseEnd();
  }

  void _onPhaseEnd() {
    if (phase == 'prepare') {
      _startWork();
      return;
    }
    if (phase == 'work') {
      completed.add(index);
      if (index >= exercises.length - 1) {
        _completeSession();
        return;
      }
      if (current.rest > 0) {
        setState(() {
          phase = 'rest';
          remaining = current.rest;
        });
      } else {
        _nextWork();
      }
      return;
    }
    if (phase == 'rest') {
      _nextWork();
    }
  }

  void _startWork() {
    setState(() {
      phase = 'work';
      remaining = current.work;
    });
  }

  void _nextWork() {
    setState(() {
      index++;
      phase = 'work';
      remaining = exercises[index].work;
    });
  }

  void _next() {
    if (finished) return;
    if (index >= exercises.length - 1) {
      _completeSession();
      return;
    }
    _nextWork();
  }

  void _prev() {
    if (finished) return;
    if (index == 0) {
      setState(() {
        phase = 'work';
        remaining = current.work;
      });
      return;
    }
    setState(() {
      index--;
      phase = 'work';
      remaining = exercises[index].work;
    });
  }

  void _togglePause() => setState(() => paused = !paused);

  String get _phaseTitle {
    if (phase == 'prepare') return 'Приготовьтесь';
    if (phase == 'rest') return 'Отдых';
    return 'Упражнение ${index + 1} из ${exercises.length}';
  }

  String get _timeLabel {
    final m = remaining ~/ 60;
    final s = remaining % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  double get _phaseProgress {
    if (phase == 'prepare') return 1 - remaining / _prepareSeconds;
    if (phase == 'work') return current.work == 0 ? 0 : 1 - remaining / current.work;
    if (phase == 'rest') return current.rest == 0 ? 1 : 1 - remaining / current.rest;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final workout = widget.workout;
    final total = exercises.length;
    final progress = completed.length / total;
    final next = index + 1 < total ? exercises[index + 1] : null;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmExit();
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          leading: IconButton(icon: const Icon(Icons.close), onPressed: _confirmExit),
          title: Text(workout.title, overflow: TextOverflow.ellipsis),
        ),
        body: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(_phaseTitle, style: h3)),
                      Text('${completed.length} из $total', style: caption),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 6,
                      backgroundColor: AppColors.chip,
                      valueColor: const AlwaysStoppedAnimation(AppColors.primary),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Center(
                    child: SizedBox(
                      width: 210,
                      height: 210,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox(
                            width: 210,
                            height: 210,
                            child: CircularProgressIndicator(
                              value: phase == 'rest' ? _phaseProgress : _phaseProgress,
                              strokeWidth: 10,
                              backgroundColor: AppColors.chip,
                              valueColor: AlwaysStoppedAnimation(
                                phase == 'rest' ? AppColors.primaryLight : AppColors.primary,
                              ),
                            ),
                          ),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                paused ? 'Пауза' : _timeLabel,
                                style: const TextStyle(
                                  fontSize: 44,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                phase == 'rest' ? 'до следующего' : (phase == 'prepare' ? 'старт' : 'работа'),
                                style: caption,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _exerciseCard(current, phase == 'rest'),
                  if (phase == 'rest' && next != null) ...[
                    const SizedBox(height: 12),
                    Text('Далее: ${next.name}', style: secondary),
                  ],
                ],
              ),
            ),
            _controls(context),
          ],
        ),
      ),
    );
  }

  Widget _exerciseCard(Exercise e, bool resting) {
    return Opacity(
      opacity: resting ? 0.55 : 1,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: cardDecoration(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (e.hasImage)
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  height: 200,
                  width: double.infinity,
                  color: Colors.white,
                  child: Image.asset(
                    e.imagePath,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Center(
                      child: Icon(Icons.fitness_center, size: 48, color: AppColors.primary),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(child: Text(e.name, style: h2)),
                TextButton.icon(
                  onPressed: _swapCurrent,
                  icon: const Icon(Icons.swap_horiz, size: 18),
                  label: const Text('Заменить'),
                  style: TextButton.styleFrom(foregroundColor: AppColors.primary),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(e.prescription, style: secondary),
            if (e.technique.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(e.technique, style: body.copyWith(fontSize: 14)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _controls(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
        decoration: const BoxDecoration(
          color: Colors.white,
          boxShadow: [BoxShadow(color: Color(0x0D000000), blurRadius: 10, offset: Offset(0, -4))],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton.filledTonal(
                  onPressed: _prev,
                  icon: const Icon(Icons.skip_previous),
                  iconSize: 30,
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.chip,
                    foregroundColor: AppColors.primary,
                    minimumSize: const Size(56, 56),
                  ),
                ),
                const SizedBox(width: 18),
                IconButton.filled(
                  onPressed: _togglePause,
                  icon: Icon(paused ? Icons.play_arrow : Icons.pause),
                  iconSize: 38,
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(76, 76),
                  ),
                ),
                const SizedBox(width: 18),
                IconButton.filledTonal(
                  onPressed: _next,
                  icon: const Icon(Icons.skip_next),
                  iconSize: 30,
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.chip,
                    foregroundColor: AppColors.primary,
                    minimumSize: const Size(56, 56),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                if (phase == 'rest')
                  TextButton(
                    onPressed: _nextWork,
                    child: const Text('Пропустить отдых'),
                  )
                else
                  const SizedBox.shrink(),
                const Spacer(),
                TextButton(
                  onPressed: _completeSession,
                  child: const Text('Завершить тренировку'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _swapCurrent() async {
    final app = context.read<AppState>();
    final options = app.swapOptionsFor(widget.workout, index);
    if (options.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Подходящих вариантов нет')),
      );
      return;
    }
    final chosen = await showModalBottomSheet<Exercise>(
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
                              errorBuilder: (_, __, ___) => const Icon(Icons.fitness_center, color: AppColors.primary))
                          : const Icon(Icons.fitness_center, color: AppColors.primary),
                    ),
                  ),
                  title: Text(o.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  subtitle: Text(o.prescription, style: caption),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.pop(context, o),
                )),
          ],
        ),
      ),
    );
    if (chosen == null) return;
    app.swapExercise(widget.workout, index, chosen);
    if (!mounted) return;
    setState(() {
      _exercises[index] = chosen;
      phase = 'work';
      remaining = chosen.work;
      paused = false;
      completed.remove(index);
    });
  }

  Future<void> _completeSession() async {
    if (finished) return;
    finished = true;
    _timer?.cancel();
    var rpe = 6.0;
    final app = context.read<AppState>();
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Как тяжело было?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${rpe.round()}/10', style: h2.copyWith(color: AppColors.primary)),
              Slider(
                value: rpe,
                min: 1,
                max: 10,
                divisions: 9,
                label: '${rpe.round()}',
                onChanged: (v) => setDialogState(() => rpe = v),
              ),
              const Text('1 — очень легко, 10 — на пределе', style: caption, textAlign: TextAlign.center),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Сохранить')),
          ],
        ),
      ),
    );

    if (ok != true) {
      finished = false;
      _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
      return;
    }

    app.addSession(
      workout: widget.workout,
      startedAt: startedAt,
      rpe: rpe.round(),
      completedExercises: completed.length,
      completed: true,
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Тренировка сохранена · ${completed.length} '
          '${plural(completed.length, ['упражнение', 'упражнения', 'упражнений'])}',
        ),
      ),
    );
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Future<void> _confirmExit() async {
    if (finished) return;
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Прервать тренировку?'),
        content: Text('Пройдено ${completed.length} из ${exercises.length} упражнений. '
            'Прогресс сохранится как прерванная тренировка.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Продолжить')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Прервать', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (leave != true) return;
    _timer?.cancel();
    finished = true;
    context.read<AppState>().addSession(
          workout: widget.workout,
          startedAt: startedAt,
          rpe: 0,
          completedExercises: completed.length,
          completed: false,
        );
    if (!mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
  }
}
