import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../recommendation.dart';
import 'theme.dart';
import 'widgets.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Профиль')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Center(
            child: CircleAvatar(
              radius: 38,
              backgroundColor: AppColors.chip,
              child: const Icon(Icons.person, size: 38, color: AppColors.primary),
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: Text(app.name.isEmpty ? 'Пользователь' : app.name, style: h2),
          ),
          const SizedBox(height: 4),
          Center(child: Text('${_level(app.level)} · ${app.ageBand}', style: secondary)),
          const SizedBox(height: 22),
          const SectionTitle('Настройки цикла'),
          CardBox(
            child: Column(
              children: [
                _stepper(
                  context,
                  label: 'Длина цикла',
                  value: '${app.cycleLength} дней',
                  onMinus: () => app.setCycleSettings(length: app.cycleLength - 1),
                  onPlus: () => app.setCycleSettings(length: app.cycleLength + 1),
                ),
                const Divider(height: 18),
                _stepper(
                  context,
                  label: 'Длительность менструации',
                  value: '${app.periodLength} дней',
                  onMinus: () => app.setCycleSettings(newPeriodLength: app.periodLength - 1),
                  onPlus: () => app.setCycleSettings(newPeriodLength: app.periodLength + 1),
                ),
                const Divider(height: 18),
                Row(
                  children: [
                    Expanded(child: Text('Средняя по истории', style: secondary)),
                    Text(app.avgCycleLength == null ? 'мало данных' : '${app.avgCycleLength} дней',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const SectionTitle('Уровень подготовки'),
          Wrap(
            children: [
              ChipTag(label: 'Новичок', selected: app.level == 'beginner', onTap: () => app.updateProfile(newLevel: 'beginner')),
              ChipTag(label: 'Средний', selected: app.level == 'intermediate', onTap: () => app.updateProfile(newLevel: 'intermediate')),
              ChipTag(label: 'Продвинутый', selected: app.level == 'advanced', onTap: () => app.updateProfile(newLevel: 'advanced')),
            ],
          ),
          const SizedBox(height: 18),
          const SectionTitle('Инвентарь'),
          Wrap(
            children: [
              _eq(app, 'Без инвентаря', 'none'),
              _eq(app, 'Гантели', 'dumbbells'),
              _eq(app, 'Резинка', 'resistance_band'),
              _eq(app, 'Коврик', 'mat'),
            ],
          ),
          const SizedBox(height: 18),
          const SectionTitle('Профиль'),
          CardBox(
            child: Column(
              children: [
                InkWell(
                  onTap: () => _editName(context, app),
                  child: Row(
                    children: [
                      Expanded(child: Text('Имя', style: secondary)),
                      Text(app.name.isEmpty ? 'Пользователь' : app.name,
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(width: 6),
                      const Icon(Icons.edit, size: 16, color: AppColors.textSecondary),
                    ],
                  ),
                ),
                const Divider(height: 18),
                Row(
                  children: [
                    Expanded(child: Text('Избранные тренировки', style: secondary)),
                    Text('${app.favorites.length}', style: const TextStyle(fontWeight: FontWeight.bold)),
                  ],
                ),
                const Divider(height: 18),
                Row(
                  children: [
                    Expanded(child: Text('Тренировок в истории', style: secondary)),
                    Text('${app.sessions.length}', style: const TextStyle(fontWeight: FontWeight.bold)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const SectionTitle('ML-стенд (синтетика)'),
          _mlCard(context, app),
          const SizedBox(height: 18),
          const SectionTitle('Данные'),
          CardBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Всё хранится только на этом устройстве: без аккаунта и без интернета. '
                  'Удаление приложения удаляет данные.',
                  style: secondary,
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () => _confirmReset(context, app),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                      side: const BorderSide(color: Colors.red),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.delete_outline, size: 18),
                        SizedBox(width: 8),
                        Text('Удалить все данные'),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          const DisclaimerBox(),
          const SizedBox(height: 12),
          const Center(
            child: Text(
              'Твой тренер · MVP 1.0.0\n'
              'Фото: Wikimedia Commons (CC BY / CC BY-SA), StockSnap (CC0)\n'
              'Лицензии и авторы — docs/IMAGE-LICENSES.md',
              style: caption,
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }

  Widget _mlCard(BuildContext context, AppState app) {
    final policy = app.policy;
    final last = app.decisions.isEmpty ? null : app.decisions.first;
    String armLabel(String arm) => armInfo[arm]?.title ?? arm;
    return CardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Политика', style: secondary)),
              Text(
                policy == null
                    ? 'не загружена — работают правила'
                    : 'v${policy.version} · ${policy.checksum.substring(0, 19)}…',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Shadow-режим: пользователю показываются решения правил, скоры политики '
            'только пишутся в лог. Артефакт обучен на синтетических данных стенда.',
            style: secondary,
          ),
          if (last != null) ...[
            const Divider(height: 18),
            Text('Последнее решение (${last.date})',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            const SizedBox(height: 4),
            Text(
              'Правила: ${armLabel(last.chosenArm)}'
              '${last.policyChosenArm == null ? '' : ' · тень: ${armLabel(last.policyChosenArm!)}'}',
              style: secondary,
            ),
          ],
          const Divider(height: 18),
          Row(
            children: [
              Expanded(child: Text('Решений в логе: ${app.decisions.length}', style: secondary)),
              TextButton.icon(
                onPressed: () => _copyDecisions(context, app),
                icon: const Icon(Icons.copy, size: 16),
                label: const Text('Скопировать JSON'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _copyDecisions(BuildContext context, AppState app) async {
    await Clipboard.setData(ClipboardData(text: app.exportDecisionsJson()));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Лог решений скопирован в буфер обмена')),
    );
  }

  Widget _stepper(BuildContext context, {required String label, required String value, required VoidCallback onMinus, required VoidCallback onPlus}) {
    return Row(
      children: [
        Expanded(child: Text(label, style: secondary)),
        IconButton(onPressed: onMinus, icon: const Icon(Icons.remove_circle_outline, size: 22)),
        SizedBox(width: 74, child: Center(child: Text(value, style: const TextStyle(fontWeight: FontWeight.bold)))),
        IconButton(onPressed: onPlus, icon: const Icon(Icons.add_circle_outline, size: 22)),
      ],
    );
  }

  Widget _eq(AppState app, String label, String value) {
    return ChipTag(
      label: label,
      selected: app.equipment.contains(value),
      onTap: () {
        final next = {...app.equipment};
        if (value == 'none') {
          next
            ..clear()
            ..add('none');
        } else {
          next.remove('none');
          if (next.contains(value)) {
            next.remove(value);
          } else {
            next.add(value);
          }
          if (next.isEmpty) next.add('none');
        }
        app.updateProfile(newEquipment: next);
      },
    );
  }

  String _level(String level) => switch (level) {
        'beginner' => 'новичок',
        'intermediate' => 'средний',
        _ => 'продвинутый',
      };

  Future<void> _editName(BuildContext context, AppState app) async {
    final controller = TextEditingController(text: app.name);
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Как вас зовут'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Имя'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Отмена')),
          TextButton(onPressed: () => Navigator.pop(context, controller.text), child: const Text('Сохранить')),
        ],
      ),
    );
    if (result != null) app.updateProfile(newName: result);
  }

  Future<void> _confirmReset(BuildContext context, AppState app) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить все данные?'),
        content: const Text('Пропадут цикл, чек-ины, история и избранное. Отменить это нельзя.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Отмена')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Удалить', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (ok == true) {
      await app.resetAll();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Данные удалены')));
      }
    }
  }
}
