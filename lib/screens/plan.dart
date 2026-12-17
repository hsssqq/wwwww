import 'package:flutter/material.dart';

import '../import_text.dart';
import '../model.dart';
import '../store.dart';

const _dow = ['Понедельник', 'Вторник', 'Среда', 'Четверг', 'Пятница', 'Суббота', 'Воскресенье'];

class PlanScreen extends StatelessWidget {
  final Store store;
  const PlanScreen({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final s = store.state;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('План', style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 8),
            Text('Расписание недели', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            for (var i = 0; i < 7; i++)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(_dow[i]),
                trailing: DropdownButton<int>(
                  value: s.sched[i],
                  items: [
                    const DropdownMenuItem(value: -1, child: Text('Отдых')),
                    for (var d = 0; d < s.days.length; d++)
                      DropdownMenuItem(value: d, child: Text(s.days[d].name)),
                  ],
                  onChanged: (v) => store.setSchedule(i, v ?? -1),
                ),
              ),
            const Divider(height: 32),
            Row(
              children: [
                Expanded(
                  child: Text('Программы', style: Theme.of(context).textTheme.titleMedium),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => ImportScreen(store: store),
                  )),
                  child: const Text('Из текста'),
                ),
                TextButton(
                  onPressed: () {
                    final d = store.addDay();
                    Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => ProgramEditor(
                        store: store,
                        index: s.days.indexOf(d),
                      ),
                    ));
                  },
                  child: const Text('+ Новая'),
                ),
              ],
            ),
            for (var i = 0; i < s.days.length; i++)
              Card(
                child: ListTile(
                  title: Text(s.days[i].name),
                  subtitle: Text('Упражнений: ${s.days[i].items.length}'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => ProgramEditor(store: store, index: i),
                  )),
                ),
              ),
            if (s.days.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text('Программ пока нет. Создайте новую или вставьте текстом.'),
              ),
          ],
        );
      },
    );
  }
}

/// Редактор одной программы: название, упражнения, подходы, порядок, разминка.
class ProgramEditor extends StatefulWidget {
  final Store store;
  final int index;
  const ProgramEditor({super.key, required this.store, required this.index});

  @override
  State<ProgramEditor> createState() => _ProgramEditorState();
}

class _ProgramEditorState extends State<ProgramEditor> {
  late final TextEditingController _name;
  late final TextEditingController _warm;

  Store get store => widget.store;
  Day get day => store.state.days[widget.index];

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: day.name);
    _warm = TextEditingController(text: day.warm.join('\n'));
  }

  @override
  void dispose() {
    _name.dispose();
    _warm.dispose();
    super.dispose();
  }

  void _saveName() {
    final v = _name.text.trim();
    if (v.isNotEmpty) {
      day.name = v;
      store.commit();
    }
  }

  void _saveWarm() {
    day.warm = _warm.text
        .split('\n')
        .map((l) => l.trim().replaceFirst(RegExp(r'^[-•*]\s*'), ''))
        .where((l) => l.isNotEmpty)
        .toList();
    store.commit();
  }

  void _move(int i, int delta) {
    final j = i + delta;
    if (j < 0 || j >= day.items.length) return;
    final item = day.items.removeAt(i);
    day.items.insert(j, item);
    store.commit();
  }

  Future<void> _add() async {
    final id = await Navigator.of(context).push<String>(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _PickExercise(store: store),
    ));
    if (id == null) return;
    store.addToDay(widget.index, id);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final items = day.items;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Программа'),
            actions: [
              if (store.state.days.length > 1)
                IconButton(
                  tooltip: 'Удалить программу',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () {
                    store.deleteDay(widget.index);
                    Navigator.of(context).pop();
                  },
                ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TextField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Название'),
                onSubmitted: (_) => _saveName(),
                onEditingComplete: _saveName,
              ),
              const SizedBox(height: 12),
              Text('Упражнения', style: Theme.of(context).textTheme.titleMedium),
              for (var i = 0; i < items.length; i++)
                _ItemCard(
                  store: store,
                  item: items[i],
                  position: i,
                  total: items.length,
                  onMove: (d) => _move(i, d),
                  onRemove: () {
                    items.removeAt(i);
                    store.commit();
                  },
                  onSets: (d) {
                    final n = items[i].sets + d;
                    if (n < 1 || n > 10) return;
                    items[i].sets = n;
                    store.commit();
                  },
                ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _add,
                icon: const Icon(Icons.add),
                label: const Text('Добавить упражнение'),
              ),
              const SizedBox(height: 16),
              ExpansionTile(
                title: const Text('Разминка'),
                subtitle: Text(day.warm.isEmpty ? 'стандартная' : 'своя'),
                children: [
                  TextField(
                    controller: _warm,
                    minLines: 3,
                    maxLines: 8,
                    decoration: const InputDecoration(
                      hintText: 'По строке на пункт. Пусто — стандартная.',
                    ),
                    onEditingComplete: _saveWarm,
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(onPressed: _saveWarm, child: const Text('Сохранить разминку')),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ItemCard extends StatelessWidget {
  final Store store;
  final PlanItem item;
  final int position;
  final int total;
  final void Function(int delta) onMove;
  final VoidCallback onRemove;
  final void Function(int delta) onSets;

  const _ItemCard({
    required this.store,
    required this.item,
    required this.position,
    required this.total,
    required this.onMove,
    required this.onRemove,
    required this.onSets,
  });

  @override
  Widget build(BuildContext context) {
    final info = store.info(item.id);
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${position + 1}. ${info?.name ?? 'Упражнение'}',
                style: Theme.of(context).textTheme.titleSmall),
            Row(
              children: [
                const Text('Подходов'),
                IconButton(
                  tooltip: 'Меньше',
                  onPressed: () => onSets(-1),
                  icon: const Icon(Icons.remove_circle_outline),
                ),
                Text('${item.sets}', style: const TextStyle(fontWeight: FontWeight.w600)),
                IconButton(
                  tooltip: 'Больше',
                  onPressed: () => onSets(1),
                  icon: const Icon(Icons.add_circle_outline),
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Выше',
                  onPressed: position > 0 ? () => onMove(-1) : null,
                  icon: const Icon(Icons.arrow_upward),
                ),
                IconButton(
                  tooltip: 'Ниже',
                  onPressed: position < total - 1 ? () => onMove(1) : null,
                  icon: const Icon(Icons.arrow_downward),
                ),
                IconButton(
                  tooltip: 'Убрать',
                  onPressed: onRemove,
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Выбор упражнения для программы: библиотека открывается как отдельный экран.
class _PickExercise extends StatelessWidget {
  final Store store;
  const _PickExercise({required this.store});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Выберите упражнение')),
      body: _PickList(store: store),
    );
  }
}

class _PickList extends StatefulWidget {
  final Store store;
  const _PickList({required this.store});

  @override
  State<_PickList> createState() => _PickListState();
}

class _PickListState extends State<_PickList> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final rows = widget.store.catalog.search(_q).take(80).toList();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            autofocus: true,
            decoration: const InputDecoration(
              hintText: 'Поиск',
              prefixIcon: Icon(Icons.search),
            ),
            onChanged: (v) => setState(() => _q = v),
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: rows.length,
            itemBuilder: (_, i) => ListTile(
              title: Text(rows[i].nameRu),
              subtitle: Text(rows[i].nameEn, maxLines: 1, overflow: TextOverflow.ellipsis),
              onTap: () => Navigator.pop(context, 'x${rows[i].id}'),
            ),
          ),
        ),
      ],
    );
  }
}

/// Импорт программы из текста. Добавляет к существующим программам.
class ImportScreen extends StatefulWidget {
  final Store store;
  const ImportScreen({super.key, required this.store});

  @override
  State<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends State<ImportScreen> {
  final _text = TextEditingController();
  List<ImpProgram>? _parsed;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  List<Candidate> _pool() {
    final c = <Candidate>[];
    final cat = widget.store.catalog;
    for (final id in cat.lib.keys) {
      c.add(Candidate(id, cat.lib[id]![0] as String, 1));
    }
    for (final e in widget.store.state.custom.entries) {
      c.add(Candidate(e.key, e.value.name, 1));
    }
    for (final r in cat.rows) {
      c.add(Candidate('x${r.id}', '${r.nameRu} ${r.nameEn}', 0));
    }
    return c;
  }

  @override
  Widget build(BuildContext context) {
    final parsed = _parsed;
    return Scaffold(
      appBar: AppBar(title: const Text('Программа из текста')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (parsed == null) ...[
            const Text(
              'Каждая программа начинается со строки «День 1:» или «# Название». '
              'Упражнение — с новой строки, например «Жим лёжа 4x10 60 кг». '
              'Разминка — строка «Разминка:» и пункты с «-».',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _text,
              minLines: 8,
              maxLines: 20,
              decoration: const InputDecoration(
                hintText: 'Вставьте текст программы',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => setState(() => _parsed = impParse(_text.text, _pool())),
              child: const Text('Разобрать'),
            ),
          ] else ...[
            const Text('Проверьте. Если упражнение не найдено, создам своё.'),
            for (final p in parsed) ...[
              const SizedBox(height: 12),
              Text(p.name, style: Theme.of(context).textTheme.titleMedium),
              if (p.warm.isNotEmpty) Text('Разминка: ${p.warm.join(', ')}'),
              for (final it in p.items)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(it.raw),
                  subtitle: Text('${it.sets} × ${it.reps}'
                      '${it.weight > 0 ? ' · ${it.weight} кг' : ''}'
                      '${it.id == null ? ' · будет создано' : ''}'),
                ),
            ],
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () {
                final n = widget.store.importPrograms(parsed);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Добавлено программ: $n')),
                );
                Navigator.of(context).pop();
              },
              child: const Text('Добавить программы'),
            ),
            TextButton(
              onPressed: () => setState(() => _parsed = null),
              child: const Text('Назад к тексту'),
            ),
          ],
        ],
      ),
    );
  }
}
