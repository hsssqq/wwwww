import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'catalog.dart';
import 'import_text.dart';
import 'model.dart';
import 'notify.dart';

const _storageKey = 'podhod2';

/// Один подход в активной тренировке.
class SessionItem {
  final String id;
  final int sets;
  double weight;
  int reps;
  final List<SetDone> done = [];
  SessionItem(this.id, this.sets, this.weight, this.reps);
}

class Session {
  final int day; // -1 — свободная тренировка
  final List<SessionItem> items;
  final DateTime started;
  int current = 0;
  DateTime? restEnd;
  int restTotal = 0;
  Session(this.day, this.items) : started = DateTime.now();

  bool get free => day < 0;
  int get doneSets => items.fold(0, (a, x) => a + x.done.length);
  double get volume =>
      items.fold(0.0, (a, x) => a + x.done.fold(0.0, (b, z) => b + z.w * z.r));
}

/// Единственное место, где живёт состояние. Экраны слушают его через ListenableBuilder.
class Store extends ChangeNotifier {
  final Catalog catalog;
  final SharedPreferences prefs;
  AppState state;
  Session? session;
  Timer? _ticker;

  Store._(this.catalog, this.prefs, this.state);

  static Future<Store> open(Catalog catalog) async {
    final prefs = await SharedPreferences.getInstance();
    AppState st;
    try {
      final raw = prefs.getString(_storageKey);
      st = raw == null
          ? AppState()
          : AppState.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      st = AppState();
    }
    return Store._(catalog, prefs, st);
  }

  void _persist() {
    try {
      prefs.setString(_storageKey, jsonEncode(state.toJson()));
    } catch (_) {}
  }

  void commit() {
    _persist();
    notifyListeners();
  }

  // ───────── Информация об упражнениях ─────────

  ExInfo? info(String id) => catalog.info(id, state);

  String nameOf(String id) => info(id)?.name ?? 'Упражнение';

  // ───────── Программы и расписание ─────────

  Day? dayAt(int i) => (i >= 0 && i < state.days.length) ? state.days[i] : null;

  Day? scheduledDay(int weekdayIndex) => dayAt(state.sched[weekdayIndex]);

  void setSchedule(int weekdayIndex, int dayIndex) {
    state.sched[weekdayIndex] = dayIndex;
    commit();
    scheduleReminders(state);
  }

  Day addDay() {
    final d = Day(name: 'День ${state.days.length + 1}');
    state.days.add(d);
    commit();
    return d;
  }

  void deleteDay(int i) {
    state.days.removeAt(i);
    for (var k = 0; k < state.sched.length; k++) {
      if (state.sched[k] == i) {
        state.sched[k] = -1;
      } else if (state.sched[k] > i) {
        state.sched[k]--;
      }
    }
    commit();
    scheduleReminders(state);
  }

  /// Добавляет упражнение в программу. Вес и повторы берутся из прошлого раза.
  void addToDay(int dayIndex, String id, {int sets = 3}) {
    state.days[dayIndex].items.add(PlanItem(id: id, sets: sets));
    commit();
  }

  /// Программа из текста: добавляет к существующим, ничего не стирает.
  int importPrograms(List<ImpProgram> progs) {
    var added = 0;
    for (final p in progs) {
      final items = <PlanItem>[];
      for (final it in p.items) {
        var id = it.id;
        if (id == null) {
          id = _makeCustom(it.raw, it.weight, it.reps);
        }
        items.add(PlanItem(id: id, sets: it.sets));
        if (it.weight > 0 && !state.last.containsKey(id)) {
          state.last[id] = LastResult(it.weight, it.reps, false);
        }
      }
      state.days.add(Day(name: p.name, items: items, warm: List.of(p.warm)));
      added++;
    }
    commit();
    return added;
  }

  String _makeCustom(String name, double weight, int reps) {
    final id = 'c${DateTime.now().microsecondsSinceEpoch}';
    state.custom[id] = Custom(
      name: name,
      group: 'core',
      weight: weight,
      reps: reps,
      bodyweight: weight == 0,
    );
    return id;
  }

  String createCustom({
    required String name,
    required String group,
    required double weight,
    required int reps,
  }) {
    final id = _makeCustom(name, weight, reps);
    state.custom[id] = Custom(
      name: name,
      group: group,
      weight: weight,
      reps: reps,
      bodyweight: weight == 0,
    );
    commit();
    return id;
  }

  // ───────── Тренировка ─────────

  void startWorkout(int dayIndex) {
    final d = dayAt(dayIndex);
    final items = (d?.items ?? const <PlanItem>[]).map((x) {
      final e = info(x.id);
      final l = state.last[x.id];
      return SessionItem(
        x.id,
        x.sets,
        l?.w ?? e?.defaultWeight ?? 0,
        l?.r ?? e?.defaultReps ?? 10,
      );
    }).toList();
    session = Session(dayIndex, items);
    _startTicker();
    commit();
  }

  /// Отмечает подход выполненным и запускает отдых.
  void completeSet(SessionItem x, {double? weight, int? reps}) {
    final s = session;
    if (s == null) return;
    x.done.add(SetDone(weight ?? x.weight, reps ?? x.reps));
    if (x.done.length < x.sets && state.rest > 0 && state.timer) {
      s.restTotal = state.rest;
      s.restEnd = DateTime.now().add(Duration(seconds: state.rest));
    }
    commit();
  }

  void undoSet(SessionItem x) {
    if (x.done.isEmpty) return;
    x.done.removeLast();
    commit();
  }

  void skipRest() {
    session?.restEnd = null;
    commit();
  }

  void addExerciseToSession(String id) {
    final e = info(id);
    final l = state.last[id];
    session?.items.add(SessionItem(
      id,
      3,
      l?.w ?? e?.defaultWeight ?? 0,
      l?.r ?? e?.defaultReps ?? 10,
    ));
    commit();
  }

  /// Завершает тренировку: пишет историю и обновляет последние результаты.
  void finishWorkout({bool save = true}) {
    final s = session;
    if (s == null) return;
    if (save && s.doneSets > 0) {
      final d = dayAt(s.day);
      state.history.add({
        't': DateTime.now().millisecondsSinceEpoch,
        'sets': s.doneSets,
        'vol': s.volume,
        'min': max(1, DateTime.now().difference(s.started).inMinutes),
        'prog': d?.name ?? 'Свободная',
        'ex': s.items
            .where((x) => x.done.isNotEmpty)
            .map((x) => {
                  'id': x.id,
                  'g': info(x.id)?.group ?? 'core',
                  'n': nameOf(x.id),
                  'sets': x.done
                      .map((z) => {'w': z.w, 'r': z.r})
                      .toList(),
                })
            .toList(),
      });
      for (final x in s.items.where((x) => x.done.isNotEmpty)) {
        final last = x.done.last;
        final planned = x.done.length >= x.sets;
        final prev = state.last[x.id];
        final full = planned && (prev == null || last.w >= prev.w);
        state.last[x.id] = LastResult(last.w, last.r, full);
      }
    }
    session = null;
    _ticker?.cancel();
    _ticker = null;
    commit();
  }

  /// Пересчитывает отдых каждую секунду, чтобы экран обновлялся.
  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      final s = session;
      if (s == null) return;
      final end = s.restEnd;
      if (end != null && !DateTime.now().isBefore(end)) {
        s.restEnd = null;
        signalRest(state.sig);
      }
      notifyListeners();
    });
  }

  // ───────── Случайная тренировка ─────────

  /// Подбирает упражнения по группам мышц (порт genPick).
  List<LibRow> pickRandom({
    required List<String> groups,
    required int count,
    String equipment = '',
  }) {
    final rnd = Random();
    final use = groups.isEmpty ? ['chest', 'back', 'legs', 'shoulders', 'core'] : groups;
    final pools = use.map((g) {
      final a = catalog.rows.where((r) {
        final grp = catalog.bodypartGroup[r.bodypart] ?? 'core';
        if (grp != g) return false;
        if (equipment.isNotEmpty && r.equipment != equipment) return false;
        if (_noGen.hasMatch(r.nameEn)) return false;
        if (RegExp(r'\bv\. ?\d|\(.*pov\)', caseSensitive: false).hasMatch(r.nameEn)) {
          return false;
        }
        return g == 'cardio' || r.bodypart != 'cardio';
      }).toList();
      a.shuffle(rnd);
      return a;
    }).toList();

    final used = <String>{};
    final out = <LibRow>[];
    var guard = 0;
    while (out.length < count && guard++ < 200) {
      final pool = pools[out.length % pools.length];
      final LibRow? x = pool.cast<LibRow?>().firstWhere(
            (z) => !used.contains(z!.id),
            orElse: () => null,
          );
      if (x == null) {
        if (pools.every((p) => p.every((z) => used.contains(z.id)))) break;
        pools.add(pools.removeAt(0));
        continue;
      }
      used.add(x.id);
      out.add(x);
    }
    return out;
  }

  static final _noGen = RegExp(
    r'stretch|yoga|pose|circles|massage|roller\b|rollerout|wheel|battling|handstand|planche|lever\b.*(back|front)|maltese|flag|muscle up|iron cross|human|impossible|skin the cat|swing 360|stalder|elevator|korean|one hand|one arm chin|one arm dip',
    caseSensitive: false,
  );

  // ───────── Вес тела ─────────

  void addWeighing(double kg, {int? t}) {
    state.weights.add(Weighing(t ?? DateTime.now().millisecondsSinceEpoch, kg));
    commit();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }
}

/// Сигнал окончания отдыха: вибрация и, если выбран «both», звук.
Future<void> signalRest(String mode) async {
  if (mode == 'none') return;
  try {
    await HapticFeedback.heavyImpact();
    await Future.delayed(const Duration(milliseconds: 250));
    await HapticFeedback.heavyImpact();
    if (mode == 'both') {
      await SystemSound.play(SystemSoundType.alert);
    }
  } catch (_) {}
}
