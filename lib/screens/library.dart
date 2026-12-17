import 'package:flutter/material.dart';

import '../catalog.dart';
import '../model.dart';
import '../store.dart';
import 'workout.dart';

const _muscles = [
  ('chest', 'Грудь'),
  ('back', 'Спина'),
  ('shoulders', 'Плечи'),
  ('arms', 'Руки'),
  ('legs', 'Ноги'),
  ('core', 'Пресс'),
  ('cardio', 'Кардио'),
];

const _equipment = [
  ('', 'Любой'),
  ('body weight', 'Свой вес'),
  ('dumbbell', 'Гантели'),
  ('barbell', 'Штанга'),
  ('cable', 'Блок'),
  ('leverage machine', 'Тренажёр'),
];

class LibraryScreen extends StatefulWidget {
  final Store store;
  const LibraryScreen({super.key, required this.store});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  String _q = '';
  String _group = '';
  String _eq = '';
  int _shown = 40;

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final rows = store.catalog.search(_q, group: _group, equipment: _eq);
    final visible = rows.take(_shown).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Упражнения'),
        actions: [
          IconButton(
            tooltip: 'Случайная тренировка',
            icon: const Icon(Icons.shuffle),
            onPressed: () => _openRandom(context),
          ),
          IconButton(
            tooltip: 'Новое упражнение',
            icon: const Icon(Icons.add),
            onPressed: () => _openCustom(context),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Поиск по названию',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (v) => setState(() {
                _q = v;
                _shown = 40;
              }),
            ),
          ),
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              children: [
                for (final m in [('', 'Все'), ..._muscles])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(m.$2),
                      selected: _group == m.$1,
                      onSelected: (_) => setState(() {
                        _group = m.$1;
                        _shown = 40;
                      }),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: visible.length + 1,
              itemBuilder: (ctx, i) {
                if (i == visible.length) {
                  if (rows.length <= _shown) return const SizedBox(height: 24);
                  return Padding(
                    padding: const EdgeInsets.all(12),
                    child: OutlinedButton(
                      onPressed: () => setState(() => _shown += 40),
                      child: Text('Показать ещё (${rows.length - _shown})'),
                    ),
                  );
                }
                final r = visible[i];
                final group = store.catalog.bodypartGroup[r.bodypart] ?? 'core';
                final style = groupInfo[group] ?? groupInfo['core']!;
                return ListTile(
                  leading: CircleAvatar(
                    radius: 6,
                    backgroundColor: Color(style.$2),
                  ),
                  title: Text(r.nameRu),
                  subtitle: Text(
                    '${store.catalog.targetRu[r.target] ?? r.target} · '
                    '${store.catalog.equipmentRu[r.equipment] ?? r.equipment}',
                  ),
                  onTap: () => _showDetail(context, 'x${r.id}'),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _showDetail(BuildContext context, String id) {
    final info = widget.store.info(id);
    if (info == null) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        builder: (_, scroll) => ListView(
          controller: scroll,
          padding: const EdgeInsets.all(16),
          children: [
            Text(info.name, style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 8),
            if (info.steps.isEmpty)
              const Text('Описания для этого упражнения пока нет.')
            else
              for (var i = 0; i < info.steps.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text('${i + 1}. ${info.steps[i]}'),
                ),
          ],
        ),
      ),
    );
  }

  Future<void> _openCustom(BuildContext context) async {
    final nameCtrl = TextEditingController();
    final wCtrl = TextEditingController(text: '0');
    final rCtrl = TextEditingController(text: '10');
    var group = 'chest';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Своё упражнение'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Название'),
                ),
                DropdownButtonFormField<String>(
                  initialValue: group,
                  decoration: const InputDecoration(labelText: 'Группа'),
                  items: [
                    for (final m in _muscles)
                      DropdownMenuItem(value: m.$1, child: Text(m.$2)),
                  ],
                  onChanged: (v) => set(() => group = v ?? group),
                ),
                TextField(
                  controller: wCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Вес по умолчанию, кг (0 — свой вес)'),
                ),
                TextField(
                  controller: rCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Повторы по умолчанию'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Отмена')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Сохранить')),
          ],
        ),
      ),
    );
    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      widget.store.createCustom(
        name: nameCtrl.text.trim(),
        group: group,
        weight: double.tryParse(wCtrl.text.replaceAll(',', '.')) ?? 0,
        reps: int.tryParse(rCtrl.text) ?? 10,
      );
    }
    nameCtrl.dispose();
    wCtrl.dispose();
    rCtrl.dispose();
  }

  Future<void> _openRandom(BuildContext context) async {
    final store = widget.store;
    final picked = await showModalBottomSheet<List<LibRow>>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _RandomSheet(store: store),
    );
    if (picked == null || picked.isEmpty || !context.mounted) return;

    // Превращаем результат в свободную тренировку.
    if (store.session == null) store.startWorkout(-1);
    for (final r in picked) {
      store.addExerciseToSession('x${r.id}');
    }
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => WorkoutScreen(store: store),
    ));
  }
}

class _RandomSheet extends StatefulWidget {
  final Store store;
  const _RandomSheet({required this.store});

  @override
  State<_RandomSheet> createState() => _RandomSheetState();
}

class _RandomSheetState extends State<_RandomSheet> {
  final Set<String> _groups = {};
  int _count = 5;
  String _eq = '';
  List<LibRow> _result = [];

  void _roll() {
    _result = widget.store.pickRandom(
      groups: _groups.toList(),
      count: _count,
      equipment: _eq,
    );
    setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _roll();
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.9,
      builder: (ctx, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.all(16),
        children: [
          Text('Случайная тренировка', style: Theme.of(ctx).textTheme.titleLarge),
          const SizedBox(height: 8),
          const Text('Что тренируем? Ничего не выбрано — соберу на всё тело.'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            children: [
              for (final m in _muscles)
                FilterChip(
                  label: Text(m.$2),
                  selected: _groups.contains(m.$1),
                  onSelected: (v) {
                    setState(() => v ? _groups.add(m.$1) : _groups.remove(m.$1));
                    _roll();
                  },
                ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            children: [
              for (final e in _equipment)
                ChoiceChip(
                  label: Text(e.$2),
                  selected: _eq == e.$1,
                  onSelected: (_) {
                    _eq = e.$1;
                    _roll();
                  },
                ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            children: [
              for (final n in [3, 4, 5, 6, 8])
                ChoiceChip(
                  label: Text('$n'),
                  selected: _count == n,
                  onSelected: (_) {
                    _count = n;
                    _roll();
                  },
                ),
            ],
          ),
          const Divider(height: 24),
          for (final r in _result)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(r.nameRu),
              subtitle: Text(store.catalog.targetRu[r.target] ?? r.target),
              trailing: IconButton(
                tooltip: 'Заменить',
                icon: const Icon(Icons.refresh),
                onPressed: () {
                  final next = store.pickRandom(
                    groups: _groups.toList(),
                    count: 1,
                    equipment: _eq,
                  );
                  if (next.isEmpty) return;
                  setState(() {
                    final i = _result.indexOf(r);
                    _result[i] = next.first;
                  });
                },
              ),
            ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(onPressed: _roll, child: const Text('Заново')),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  onPressed: _result.isEmpty
                      ? null
                      : () => Navigator.pop(context, _result),
                  child: const Text('Начать'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
