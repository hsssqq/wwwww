/// Состояние приложения. Формат JSON совпадает с HTML-версией,
/// поэтому резервную копию можно переносить между ними.
class Custom {
  String name;
  String group;
  double weight;
  int reps;
  bool bodyweight;

  Custom({
    required this.name,
    required this.group,
    required this.weight,
    required this.reps,
    required this.bodyweight,
  });

  factory Custom.fromJson(Map<String, dynamic> j) => Custom(
        name: j['n'] as String? ?? 'Упражнение',
        group: j['g'] as String? ?? 'core',
        weight: (j['w'] as num?)?.toDouble() ?? 0,
        reps: (j['r'] as num?)?.toInt() ?? 10,
        bodyweight: j['bw'] == true,
      );

  Map<String, dynamic> toJson() => {
        'n': name,
        'g': group,
        'w': weight,
        'r': reps,
        'bw': bodyweight,
      };
}

class PlanItem {
  String id;
  int sets;
  PlanItem({required this.id, required this.sets});

  factory PlanItem.fromJson(Map<String, dynamic> j) => PlanItem(
        id: j['id'] as String,
        sets: (j['sets'] as num?)?.toInt() ?? 3,
      );

  Map<String, dynamic> toJson() => {'id': id, 'sets': sets};
}

class Day {
  String name;
  List<PlanItem> items;
  List<String> warm;

  Day({required this.name, List<PlanItem>? items, List<String>? warm})
      : items = items ?? [],
        warm = warm ?? [];

  factory Day.fromJson(Map<String, dynamic> j) => Day(
        name: j['name'] as String? ?? '',
        items: ((j['items'] ?? []) as List)
            .map((e) => PlanItem.fromJson(e as Map<String, dynamic>))
            .toList(),
        warm: ((j['warm'] ?? []) as List).cast<String>().toList(),
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'items': items.map((e) => e.toJson()).toList(),
        'warm': warm,
      };
}

class SetDone {
  double w;
  int r;
  SetDone(this.w, this.r);
}

class Weighing {
  int t; // миллисекунды
  double kg;
  Weighing(this.t, this.kg);

  factory Weighing.fromJson(Map<String, dynamic> j) =>
      Weighing((j['t'] as num).toInt(), (j['kg'] as num).toDouble());

  Map<String, dynamic> toJson() => {'t': t, 'kg': kg};
}

class LastResult {
  double w;
  int r;
  bool full;
  LastResult(this.w, this.r, this.full);

  factory LastResult.fromJson(Map<String, dynamic> j) => LastResult(
        (j['w'] as num?)?.toDouble() ?? 0,
        (j['r'] as num?)?.toInt() ?? 10,
        j['full'] == true,
      );

  Map<String, dynamic> toJson() => {'w': w, 'r': r, 'full': full};
}

class AppState {
  int goal;
  List<Day> days;
  List<int> sched; // 7 элементов, пн = 0; индекс программы или -1
  List<Weighing> weights;
  double goalKg;
  int rest; // секунды
  Map<String, Custom> custom;
  Map<String, LastResult> last;
  List<Map<String, dynamic>> history;
  bool timer;
  String sig; // both | vib | none
  String? remind; // 'HH:MM' или null
  bool simple;
  String theme; // system | light | dark

  AppState({
    this.goal = 3,
    List<Day>? days,
    List<int>? sched,
    List<Weighing>? weights,
    this.goalKg = 0,
    this.rest = 90,
    Map<String, Custom>? custom,
    Map<String, LastResult>? last,
    List<Map<String, dynamic>>? history,
    this.timer = true,
    this.sig = 'both',
    this.remind,
    this.simple = true,
    this.theme = 'system',
  })  : days = days ?? [],
        sched = sched ?? List.filled(7, -1),
        weights = weights ?? [],
        custom = custom ?? {},
        last = last ?? {},
        history = history ?? [];

  factory AppState.fromJson(Map<String, dynamic> j) {
    final s = AppState(
      goal: (j['goal'] as num?)?.toInt() ?? 3,
      days: ((j['days'] ?? []) as List)
          .map((e) => Day.fromJson(e as Map<String, dynamic>))
          .toList(),
      sched: ((j['sched'] ?? []) as List).map((e) => (e as num).toInt()).toList(),
      weights: ((j['weights'] ?? []) as List)
          .map((e) => Weighing.fromJson(e as Map<String, dynamic>))
          .toList(),
      goalKg: (j['goalKg'] as num?)?.toDouble() ?? 0,
      rest: (j['rest'] as num?)?.toInt() ?? 90,
      custom: ((j['custom'] ?? {}) as Map).map((k, v) =>
          MapEntry(k as String, Custom.fromJson(v as Map<String, dynamic>))),
      last: ((j['last'] ?? {}) as Map).map((k, v) =>
          MapEntry(k as String, LastResult.fromJson(v as Map<String, dynamic>))),
      history: ((j['history'] ?? []) as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList(),
      timer: j['timer'] != false,
      sig: j['sig'] as String? ?? 'both',
      remind: j['remind'] as String?,
      simple: j['simple'] != false,
      theme: j['theme'] as String? ?? 'system',
    );
    s.normalize();
    return s;
  }

  /// Выравнивает данные после загрузки (как norm() в HTML).
  void normalize() {
    for (var i = 0; i < days.length; i++) {
      if (days[i].name.isEmpty) days[i].name = 'День ${i + 1}';
    }
    if (sched.length != 7) {
      final n = days.length;
      final pat = {
            2: [0, 3],
            3: [0, 2, 4],
            4: [0, 1, 3, 4],
            5: [0, 1, 2, 3, 4],
          }[goal] ??
          [0, 2, 4];
      sched = List.filled(7, -1);
      for (var j = 0; j < pat.length; j++) {
        if (n > 0) sched[pat[j]] = j % n;
      }
    }
  }

  Map<String, dynamic> toJson() => {
        'goal': goal,
        'days': days.map((d) => d.toJson()).toList(),
        'sched': sched,
        'weights': weights.map((w) => w.toJson()).toList(),
        'goalKg': goalKg,
        'rest': rest,
        'custom': custom.map((k, v) => MapEntry(k, v.toJson())),
        'last': last.map((k, v) => MapEntry(k, v.toJson())),
        'history': history,
        'timer': timer,
        'sig': sig,
        'remind': remind,
        'simple': simple,
        'theme': theme,
      };
}
