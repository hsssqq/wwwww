import 'package:flutter/material.dart';

import '../store.dart';
import 'workout.dart';

const _dow = ['Понедельник', 'Вторник', 'Среда', 'Четверг', 'Пятница', 'Суббота', 'Воскресенье'];
const _ds = ['ПН', 'ВТ', 'СР', 'ЧТ', 'ПТ', 'СБ', 'ВС'];

class HomeScreen extends StatelessWidget {
  final Store store;
  const HomeScreen({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final s = store.state;
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final wd = today.weekday - 1; // пн = 0
        final monday = today.subtract(Duration(days: wd));
        final todayDay = store.scheduledDay(wd);
        final weekDone = s.history.where((h) {
          final t = DateTime.fromMillisecondsSinceEpoch((h['t'] as num).toInt());
          return !t.isBefore(monday);
        }).length;

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Блин блинский', style: Theme.of(context).textTheme.headlineMedium),
            Text(_dow[wd].toLowerCase(), style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 12),
            _WeekRow(monday: monday, today: today, store: store),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      store.session != null
                          ? 'Тренировка идёт'
                          : (todayDay != null ? 'Сегодня' : 'День отдыха'),
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      todayDay?.name ?? 'Восстановление тоже часть плана',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton(
                            onPressed: () => _start(context, wd),
                            child: Text(store.session != null
                                ? 'Продолжить'
                                : (todayDay != null ? 'Старт' : 'Свободная тренировка')),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'На этой неделе: $weekDone из ${s.goal} · всего тренировок: ${s.history.length}',
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _start(BuildContext context, int wd) {
    // -1 в расписании означает свободную тренировку
    if (store.session == null) store.startWorkout(store.state.sched[wd]);
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => WorkoutScreen(store: store),
    ));
  }
}

class _WeekRow extends StatelessWidget {
  final DateTime monday;
  final DateTime today;
  final Store store;
  const _WeekRow({required this.monday, required this.today, required this.store});

  @override
  Widget build(BuildContext context) {
    final done = <DateTime>{};
    for (final h in store.state.history) {
      final t = DateTime.fromMillisecondsSinceEpoch((h['t'] as num).toInt());
      done.add(DateTime(t.year, t.month, t.day));
    }
    return Row(
      children: List.generate(7, (i) {
        final d = monday.add(Duration(days: i));
        final planned = store.state.sched[i] >= 0;
        final isToday = d == today;
        final isDone = done.contains(d);
        final scheme = Theme.of(context).colorScheme;
        return Expanded(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 2),
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: isToday ? scheme.primary : Colors.transparent, width: 2),
              color: scheme.surfaceContainerHighest,
            ),
            child: Column(
              children: [
                Text(_ds[i], style: const TextStyle(fontSize: 11)),
                Text('${d.day}', style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isDone
                        ? Colors.green
                        : planned
                            ? scheme.primary
                            : Colors.transparent,
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }
}
