import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../consent.dart';
import '../models.dart';
import 'theme.dart';
import 'widgets.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int step = 0;
  bool consent = false;
  final nameController = TextEditingController();
  DateTime lastPeriod = DateTime.now().subtract(const Duration(days: 14));
  DateTime month = DateTime.now();
  int cycleLength = 28;
  int periodLength = 5;
  String level = 'beginner';
  String goal = 'tone';
  final Set<String> equipment = {'none'};

  @override
  void dispose() {
    nameController.dispose();
    super.dispose();
  }

  void next() {
    if (step < 2) {
      setState(() => step++);
      return;
    }
    context.read<AppState>().completeOnboarding(
          userName: nameController.text,
          lastPeriodStart: lastPeriod,
          length: cycleLength,
          periodLen: periodLength,
          trainingLevel: level,
          userEquipment: equipment,
          trainingGoal: goal,
          consented: consent,
        );
  }

  void back() {
    if (step == 0) return;
    setState(() => step--);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: Column(
            children: [
              Row(
                children: [
                  if (step > 0)
                    IconButton(onPressed: back, icon: const Icon(Icons.arrow_back))
                  else
                    const SizedBox(width: 48),
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(3, (i) {
                        final active = i <= step;
                        return Container(
                          width: i == step ? 24 : 8,
                          height: 8,
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          decoration: BoxDecoration(
                            color: active ? AppColors.primary : AppColors.chip,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        );
                      }),
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(child: _buildStep()),
              PrimaryButton(
                label: step < 2 ? 'Продолжить' : 'Начать',
                onPressed: (step == 0 && !consent) ? null : next,
              ),
              const SizedBox(height: 8),
              const Text('Данные хранятся только на этом устройстве', style: caption),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStep() {
    switch (step) {
      case 0:
        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 8),
              const Icon(Icons.fitness_center, size: 56, color: AppColors.primary),
              const SizedBox(height: 16),
              const Text('Твой тренер', style: h1),
              const SizedBox(height: 8),
              const Text(
                'Подберём тренировку на сегодня с учётом фазы цикла и самочувствия. '
                'Без регистрации, без интернета.',
                style: body,
              ),
              const SizedBox(height: 20),
              TextField(
                controller: nameController,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  labelText: 'Как вас зовут',
                  hintText: 'Можно оставить пустым',
                  filled: true,
                  fillColor: AppColors.background,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 22),
              CardBox(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Что мы собираем', style: h3),
                    const SizedBox(height: 10),
                    _line('Данные цикла: даты менструации, длина цикла'),
                    _line('Чек-ины: сон, стресс, энергия, боль, настроение'),
                    _line('Тренировки: что выполняли и насколько тяжело'),
                    const SizedBox(height: 8),
                    const Text(
                      'Данные нужны, чтобы подбирать нагрузку. Они хранятся только '
                      'на этом устройстве, не передаются в интернет и удаляются вместе '
                      'с приложением или кнопкой «Удалить все данные».',
                      style: secondary,
                    ),
                    const SizedBox(height: 12),
                    const Text('18+', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary)),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              CardBox(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(kConsentTitle, style: h3),
                    const SizedBox(height: 8),
                    const Text(kConsentText, style: secondary),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              CheckboxListTile(
                value: consent,
                onChanged: (v) => setState(() => consent = v ?? false),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                activeColor: AppColors.primary,
                title: Text(
                  'Мне 18+, я прочитал(-а) и принимаю согласие на обработку '
                  'данных о здоровье (версия $kConsentVersion)',
                  style: const TextStyle(fontSize: 14),
                ),
              ),
              const DisclaimerBox(),
            ],
          ),
        );
      case 1:
        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Когда начались последние месячные?', style: h2),
              const SizedBox(height: 6),
              const Text('Нужен первый день последней менструации. Это точка отсчёта цикла.', style: secondary),
              const SizedBox(height: 16),
              CardBox(
                padding: const EdgeInsets.all(8),
                child: MonthCalendar(
                  month: month,
                  selected: lastPeriod,
                  onDayTap: (d) {
                    if (d.isAfter(DateTime.now())) return;
                    setState(() => lastPeriod = d);
                  },
                  onMonthChange: (delta) => setState(() => month = DateTime(month.year, month.month + delta, 1)),
                ),
              ),
              const SizedBox(height: 12),
              Center(
                child: Text(
                  'Выбрано: ${humanDate(lastPeriod)}',
                  style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary),
                ),
              ),
            ],
          ),
        );
      default:
        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Настроим цикл и нагрузку', style: h2),
              const SizedBox(height: 6),
              const Text('Можно изменить позже в профиле.', style: secondary),
              const SizedBox(height: 20),
              CardBox(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Длина цикла: $cycleLength дней', style: h3),
                    Slider(
                      value: cycleLength.toDouble(),
                      min: 21,
                      max: 45,
                      divisions: 24,
                      label: '$cycleLength',
                      onChanged: (v) => setState(() => cycleLength = v.round()),
                    ),
                    const SizedBox(height: 4),
                    Text('Длительность менструации: $periodLength дней', style: h3),
                    Slider(
                      value: periodLength.toDouble(),
                      min: 2,
                      max: 10,
                      divisions: 8,
                      label: '$periodLength',
                      onChanged: (v) => setState(() => periodLength = v.round()),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Text('Уровень подготовки', style: h3),
              const SizedBox(height: 8),
              Wrap(
                children: [
                  ChipTag(label: 'Новичок', selected: level == 'beginner', onTap: () => setState(() => level = 'beginner')),
                  ChipTag(label: 'Средний', selected: level == 'intermediate', onTap: () => setState(() => level = 'intermediate')),
                  ChipTag(label: 'Продвинутый', selected: level == 'advanced', onTap: () => setState(() => level = 'advanced')),
                ],
              ),
              const SizedBox(height: 16),
              const Text('Какой инвентарь есть', style: h3),
              const SizedBox(height: 8),
              Wrap(
                children: [
                  _equipmentChip('Без инвентаря', 'none'),
                  _equipmentChip('Гантели', 'dumbbells'),
                  _equipmentChip('Резинка', 'resistance_band'),
                  _equipmentChip('Коврик', 'mat'),
                ],
              ),
              const SizedBox(height: 16),
              const Text('Цель', style: h3),
              const SizedBox(height: 8),
              Wrap(
                children: [
                  _goalChip('Форма и тонус', 'tone'),
                  _goalChip('Сила', 'strength'),
                  _goalChip('Больше энергии', 'energy'),
                  _goalChip('Здоровье и настроение', 'health'),
                ],
              ),
            ],
          ),
        );
    }
  }

  Widget _goalChip(String label, String value) {
    return ChipTag(
      label: label,
      selected: goal == value,
      onTap: () => setState(() => goal = value),
    );
  }

  Widget _equipmentChip(String label, String value) {
    final selected = equipment.contains(value);
    return ChipTag(
      label: label,
      selected: selected,
      onTap: () {
        setState(() {
          if (value == 'none') {
            equipment
              ..clear()
              ..add('none');
            return;
          }
          equipment.remove('none');
          if (selected) {
            equipment.remove(value);
          } else {
            equipment.add(value);
          }
          if (equipment.isEmpty) equipment.add('none');
        });
      },
    );
  }

  Widget _line(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.check, size: 16, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13, color: AppColors.textPrimary))),
        ],
      ),
    );
  }
}
