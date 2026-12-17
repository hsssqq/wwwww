import 'dart:async';

import 'package:flutter/material.dart';

import '../catalog.dart';
import '../store.dart';

String _kg(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

class WorkoutScreen extends StatefulWidget {
  final Store store;
  const WorkoutScreen({super.key, required this.store});

  @override
  State<WorkoutScreen> createState() => _WorkoutScreenState();
}

class _WorkoutScreenState extends State<WorkoutScreen> {
  int _index = 0;
  final _weight = TextEditingController();
  final _reps = TextEditingController();
  Timer? _tick;

  Store get store => widget.store;
  Session? get session => store.session;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    _fillFields();
  }

  @override
  void dispose() {
    _tick?.cancel();
    _weight.dispose();
    _reps.dispose();
    super.dispose();
  }

  void _fillFields() {
    final s = session;
    if (s == null || s.items.isEmpty) return;
    final x = s.items[_index];
    _weight.text = _kg(x.weight);
    _reps.text = '${x.reps}';
  }

  void _go(int delta) {
    final s = session;
    if (s == null) return;
    final next = _index + delta;
    if (next < 0 || next >= s.items.length) return;
    setState(() {
      _index = next;
      _fillFields();
    });
  }

  void _completeSet() {
    final s = session;
    if (s == null || s.items.isEmpty) return;
    final x = s.items[_index];
    final w = double.tryParse(_weight.text.replaceAll(',', '.')) ?? x.weight;
    final r = int.tryParse(_reps.text) ?? x.reps;
    store.completeSet(x, weight: w, reps: r);
    setState(() {});
  }

  Future<void> _finish() async {
    final s = session;
    if (s == null) {
      Navigator.of(context).pop();
      return;
    }
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Завершить тренировку?'),
        content: Text(s.doneSets > 0
            ? 'Выполнено подходов: ${s.doneSets}.'
            : 'Ни одного подхода не отмечено.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'discard'),
            child: const Text('Выйти без записи'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, 'save'),
            child: const Text('Сохранить'),
          ),
        ],
      ),
    );
    if (choice == null || !mounted) return;
    store.finishWorkout(save: choice == 'save');
    Navigator.of(context).pop();
  }

  Future<void> _addExercise() async {
    final id = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ExercisePicker(store: store),
    );
    if (id == null) return;
    store.addExerciseToSession(id);
    setState(() {
      _index = session!.items.length - 1;
      _fillFields();
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final s = session;
        if (s == null) {
          return const Scaffold(body: Center(child: Text('Тренировка завершена')));
        }
        final simple = store.state.simple;
        final title = s.free ? 'Свободная тренировка' : (store.dayAt(s.day)?.name ?? 'Тренировка');

        return Scaffold(
          appBar: AppBar(
            title: Text(title),
            leading: IconButton(icon: const Icon(Icons.close), onPressed: _finish),
            actions: [
              IconButton(
                tooltip: 'Добавить упражнение',
                icon: const Icon(Icons.add),
                onPressed: _addExercise,
              ),
            ],
          ),
          body: s.items.isEmpty
              ? _emptyState()
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (s.restEnd != null) _restBanner(s),
                    _exerciseCard(s, simple),
                    const SizedBox(height: 12),
                    _setsList(s),
                    const SizedBox(height: 12),
                    _navRow(s),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _completeSet,
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                      child: const Text('Подход сделан'),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: s.items[_index].done.isEmpty
                                ? null
                                : () => setState(() => store.undoSet(s.items[_index])),
                            child: const Text('Отменить подход'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _finish,
                            child: const Text('Завершить'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
        );
      },
    );
  }

  Widget _emptyState() => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('В этой тренировке пока нет упражнений.'),
              const SizedBox(height: 12),
              FilledButton(onPressed: _addExercise, child: const Text('Добавить упражнение')),
            ],
          ),
        ),
      );

  Widget _restBanner(Session s) {
    final left = s.restEnd!.difference(DateTime.now());
    final secs = left.isNegative ? 0 : left.inSeconds;
    return Card(
      color: Theme.of(context).colorScheme.tertiaryContainer,
      child: ListTile(
        leading: const Icon(Icons.timer_outlined),
        title: Text('Отдых: ${secs ~/ 60}:${(secs % 60).toString().padLeft(2, '0')}'),
        trailing: TextButton(
          onPressed: () => setState(() => store.skipRest()),
          child: const Text('Пропустить'),
        ),
      ),
    );
  }

  Widget _exerciseCard(Session s, bool simple) {
    final x = s.items[_index];
    final info = store.info(x.id);
    final group = info?.groupStyle;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Упражнение ${_index + 1} из ${s.items.length}',
                style: Theme.of(context).textTheme.labelMedium),
            const SizedBox(height: 4),
            Row(
              children: [
                if (group != null)
                  Container(
                    width: 10,
                    height: 10,
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Color(group.$2),
                    ),
                  ),
                Expanded(
                  child: Text(store.nameOf(x.id),
                      style: Theme.of(context).textTheme.titleLarge),
                ),
              ],
            ),
            if (!simple && info != null && info.steps.isNotEmpty) ...[
              const SizedBox(height: 8),
              for (var i = 0; i < info.steps.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text('${i + 1}. ${info.steps[i]}'),
                ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _weight,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Вес, кг'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _reps,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Повторы'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _setsList(Session s) {
    final x = s.items[_index];
    return Card(
      child: Column(
        children: [
          for (var i = 0; i < x.sets; i++)
            ListTile(
              dense: true,
              leading: CircleAvatar(
                radius: 14,
                child: Text('${i + 1}', style: const TextStyle(fontSize: 12)),
              ),
              title: Text(i < x.done.length
                  ? '${_kg(x.done[i].w)} кг × ${x.done[i].r}'
                  : 'Не выполнен'),
              trailing: i < x.done.length
                  ? const Icon(Icons.check_circle, color: Colors.green)
                  : null,
            ),
        ],
      ),
    );
  }

  Widget _navRow(Session s) => Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: _index > 0 ? () => _go(-1) : null,
              child: const Text('‹ Назад'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton(
              onPressed: _index < s.items.length - 1 ? () => _go(1) : null,
              child: const Text('Далее ›'),
            ),
          ),
        ],
      );
}

/// Выбор упражнения из библиотеки (поиск + список).
class _ExercisePicker extends StatefulWidget {
  final Store store;
  const _ExercisePicker({required this.store});

  @override
  State<_ExercisePicker> createState() => _ExercisePickerState();
}

class _ExercisePickerState extends State<_ExercisePicker> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final rows = widget.store.catalog.search(_q).take(60).toList();
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.9,
      builder: (ctx, scroll) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'Поиск упражнения',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (v) => setState(() => _q = v),
            ),
          ),
          Expanded(
            child: ListView.builder(
              controller: scroll,
              itemCount: rows.length,
              itemBuilder: (_, i) {
                final r = rows[i];
                return ListTile(
                  title: Text(r.nameRu),
                  subtitle: Text(r.nameEn, maxLines: 1, overflow: TextOverflow.ellipsis),
                  onTap: () => Navigator.pop(ctx, 'x${r.id}'),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
