import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../model.dart';
import '../notify.dart';
import '../store.dart';

const _restOptions = [60, 90, 120, 180];
const _tm = [
  ('system', 'Как в системе'),
  ('light', 'Светлая'),
  ('dark', 'Тёмная'),
];

class SettingsScreen extends StatefulWidget {
  final Store store;
  const SettingsScreen({super.key, required this.store});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _backup = TextEditingController();
  String? _msg;

  Store get store => widget.store;
  AppState get s => store.state;

  @override
  void dispose() {
    _backup.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final parts = s.remind?.split(':');
    final initial = parts == null
        ? const TimeOfDay(hour: 18, minute: 0)
        : TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
    final t = await showTimePicker(context: context, initialTime: initial);
    if (t == null) return;
    s.remind = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    store.commit();
    await scheduleReminders(s);
  }

  Future<void> _turnOffReminder() async {
    s.remind = null;
    store.commit();
    await scheduleReminders(s);
  }

  /// Копия всего приложения или только упражнений и программ.
  String _export({required bool libOnly}) {
    if (libOnly) {
      return jsonEncode({
        'kind': 'lib',
        'custom': s.custom.map((k, v) => MapEntry(k, v.toJson())),
        'last': s.last.map((k, v) => MapEntry(k, v.toJson())),
        'days': s.days.map((d) => d.toJson()).toList(),
      });
    }
    return jsonEncode(s.toJson());
  }

  void _copy({required bool libOnly}) {
    Clipboard.setData(ClipboardData(text: _export(libOnly: libOnly)));
    setState(() => _msg = 'Скопировано в буфер обмена.');
  }

  void _restore() {
    try {
      final j = jsonDecode(_backup.text) as Map<String, dynamic>;
      if (j['kind'] == 'lib') {
        // Упражнения и программы добавляются к существующим, ничего не стирается.
        final incoming = AppState.fromJson({
          'custom': j['custom'],
          'last': j['last'],
          'days': j['days'],
        });
        final existing = s.custom.keys.toSet();
        for (final e in incoming.custom.entries) {
          var id = e.key;
          if (existing.contains(id)) id = '${id}_${DateTime.now().millisecondsSinceEpoch}';
          s.custom[id] = e.value;
        }
        s.last.addAll(incoming.last);
        s.days.addAll(incoming.days);
        store.commit();
        setState(() => _msg = 'Добавлено программ: ${incoming.days.length}.');
      } else {
        // Полная копия заменяет данные.
        final restored = AppState.fromJson(j);
        store.state = restored;
        store.commit();
        setState(() => _msg = 'Данные восстановлены.');
      }
      _backup.clear();
    } catch (_) {
      setState(() => _msg = 'Не удалось прочитать текст. Проверьте, что вставлена вся копия.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Настройки', style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 12),
            _section('Оформление'),
            SegmentedButton<String>(
              segments: [for (final t in _tm) ButtonSegment(value: t.$1, label: Text(t.$2))],
              selected: {s.theme},
              onSelectionChanged: (v) {
                s.theme = v.first;
                store.commit();
              },
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Простой режим'),
              subtitle: const Text('Во время тренировки только вес, повторы и кнопка подхода'),
              value: s.simple,
              onChanged: (v) {
                s.simple = v;
                store.commit();
              },
            ),
            _section('Таймер отдыха'),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Таймер включён'),
              value: s.timer,
              onChanged: (v) {
                s.timer = v;
                store.commit();
              },
            ),
            if (s.timer) ...[
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'both', label: Text('Вибрация и звук')),
                  ButtonSegment(value: 'vib', label: Text('Вибрация')),
                  ButtonSegment(value: 'none', label: Text('Тихо')),
                ],
                selected: {s.sig},
                onSelectionChanged: (v) {
                  s.sig = v.first;
                  store.commit();
                },
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                children: [
                  for (final r in _restOptions)
                    ChoiceChip(
                      label: Text('${r ~/ 60}:${(r % 60).toString().padLeft(2, '0')}'),
                      selected: s.rest == r,
                      onSelected: (_) {
                        s.rest = r;
                        store.commit();
                      },
                    ),
                ],
              ),
            ],
            _section('Напоминание'),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Напоминать в день тренировки'),
              subtitle: Text(s.remind == null ? 'выключено' : 'в ${s.remind}'),
              trailing: const Icon(Icons.chevron_right),
              onTap: _pickTime,
            ),
            if (s.remind != null)
              TextButton(onPressed: _turnOffReminder, child: const Text('Выключить напоминание')),
            _section('Копии и перенос'),
            const Text('Скопируйте текст и вставьте его на другом устройстве.'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonal(
                  onPressed: () => _copy(libOnly: false),
                  child: const Text('Скопировать всё'),
                ),
                FilledButton.tonal(
                  onPressed: () => _copy(libOnly: true),
                  child: const Text('Только упражнения и программы'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _backup,
              minLines: 2,
              maxLines: 6,
              decoration: const InputDecoration(
                hintText: 'Вставьте копию сюда',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton(onPressed: _restore, child: const Text('Восстановить')),
            if (_msg != null) Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_msg!),
            ),
            const SizedBox(height: 24),
          ],
        );
      },
    );
  }

  Widget _section(String t) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 8),
        child: Text(t, style: Theme.of(context).textTheme.titleMedium),
      );
}
