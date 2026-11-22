import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../models.dart';
import '../recommendation.dart';
import 'theme.dart';
import 'widgets.dart';

class CycleScreen extends StatefulWidget {
  const CycleScreen({super.key});

  @override
  State<CycleScreen> createState() => _CycleScreenState();
}

class _CycleScreenState extends State<CycleScreen> {
  DateTime month = DateTime.now();
  DateTime? rangeStart;
  bool adding = false;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final periodDays = <String>{};
    for (final p in app.periods) {
      var d = p.startDate;
      while (!d.isAfter(p.endDate)) {
        periodDays.add(dateKey(d));
        d = d.add(const Duration(days: 1));
      }
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Мой цикл')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: softDecoration(),
            child: Row(
              children: [
                const Icon(Icons.info_outline, size: 18, color: AppColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    adding
                        ? (rangeStart == null
                            ? 'Отметьте первый день менструации'
                            : 'Теперь отметьте последний день (или тот же день)')
                        : 'Нажмите «Отметить», затем выберите дни в календаре.',
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          CardBox(
            padding: const EdgeInsets.all(8),
            child: MonthCalendar(
              month: month,
              selected: rangeStart,
              periodDays: periodDays,
              forecastDays: app.forecastDays,
              onDayTap: (d) => _onDayTap(app, d),
              onMonthChange: (delta) => setState(() => month = DateTime(month.year, month.month + delta, 1)),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => setState(() {
                    adding = !adding;
                    rangeStart = null;
                  }),
                  icon: Icon(adding ? Icons.close : Icons.edit_calendar, size: 18),
                  label: Text(adding ? 'Отменить' : 'Отметить'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: adding ? AppColors.chip : AppColors.primary,
                    foregroundColor: adding ? AppColors.textPrimary : Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _openHistory(context, app),
                  icon: const Icon(Icons.list_alt, size: 18),
                  label: const Text('Записи'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: const BorderSide(color: AppColors.primary),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const SectionTitle('Информация о цикле'),
          CardBox(
            child: Column(
              children: [
                _row('Текущая фаза', app.hasCycleData ? phaseLabel(app.phase) : 'Нет данных'),
                const Divider(height: 20),
                _row('День цикла', app.hasCycleData ? '${app.currentDay} из ${app.cycleLength}' : '—'),
                const Divider(height: 20),
                _row('Последняя менструация', app.lastPeriodStart == null ? '—' : humanDate(app.lastPeriodStart!)),
                const Divider(height: 20),
                _row('Средняя длина цикла', '${app.avgCycleLength ?? app.cycleLength} дней'),
                const Divider(height: 20),
                _row(
                  'Ожидаемая менструация',
                  app.forecastStart == null
                      ? '—'
                      : '${humanDate(app.forecastStart!)} — ${humanDate(app.forecastEnd!)}',
                ),
                const Divider(height: 20),
                _row(
                  'До начала',
                  app.daysUntilForecast == null
                      ? '—'
                      : app.daysUntilForecast! > 0
                          ? '${app.daysUntilForecast} дн.'
                          : 'ожидается сегодня',
                ),
                if (app.delayedDays > 0) ...[
                  const Divider(height: 20),
                  _row('Задержка', '${app.delayedDays} дн.'),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Прогноз — расчётное окно с учётом средней длины цикла и длительности менструации, '
            'возможен сдвиг на ±2 дня. Если менструация началась в другой день, отметьте её — прогноз пересчитается.',
            style: caption,
          ),
        ],
      ),
    );
  }

  void _onDayTap(AppState app, DateTime day) {
    if (!adding) {
      if (app.isPeriodDay(day)) {
        _confirmDelete(context, app, day);
      }
      return;
    }
    if (rangeStart == null) {
      setState(() => rangeStart = day);
      return;
    }
    final start = rangeStart!;
    final end = day.isBefore(start) ? start : day;
    final first = day.isBefore(start) ? day : start;
    final error = app.addPeriod(first, end);
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
      setState(() {
        rangeStart = null;
      });
      return;
    }
    setState(() {
      rangeStart = null;
      adding = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Менструация отмечена, прогноз обновлён')),
    );
  }

  void _confirmDelete(BuildContext context, AppState app, DateTime day) {
    final entry = app.periods.firstWhere(
      (p) => !day.isBefore(p.startDate) && !day.isAfter(p.endDate),
      orElse: () => PeriodEntry(start: dateKey(day)),
    );
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить запись?'),
        content: Text('Период с ${humanDate(entry.startDate)} по ${humanDate(entry.endDate)} будет удалён.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Отмена')),
          TextButton(
            onPressed: () {
              app.removePeriod(entry);
              Navigator.pop(context);
            },
            child: const Text('Удалить', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _openHistory(BuildContext context, AppState app) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Записи цикла', style: h2),
            const SizedBox(height: 12),
            if (app.periods.isEmpty)
              const Text('Пока нет записей', style: secondary)
            else
              ...app.periods.reversed.map((p) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.water_drop, color: AppColors.primary),
                    title: Text('${humanDate(p.startDate)} — ${humanDate(p.endDate)}'),
                    subtitle: Text('${p.endDate.difference(p.startDate).inDays + 1} дн.', style: caption),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline, size: 20),
                      onPressed: () {
                        app.removePeriod(p);
                        Navigator.pop(context);
                      },
                    ),
                  )),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(child: Text(label, style: secondary)),
        Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
      ],
    );
  }
}
