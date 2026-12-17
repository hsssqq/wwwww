/// Разбор программы, вставленной текстом (порт impParse / impMatch из HTML).
class Candidate {
  final String id;
  final String name; // для сопоставления, в нижнем регистре не нужен
  final int own; // 1 — встроенное или своё, 0 — из библиотеки
  const Candidate(this.id, this.name, this.own);
}

class ImpItem {
  final String raw;
  final int sets;
  final int reps;
  final double weight;
  final List<String> cands;
  String? id;
  ImpItem({
    required this.raw,
    required this.sets,
    required this.reps,
    required this.weight,
    required this.cands,
  }) : id = cands.isEmpty ? null : cands.first;
}

class ImpProgram {
  String name;
  final List<ImpItem> items;
  final List<String> warm;
  ImpProgram(this.name, {List<ImpItem>? items, List<String>? warm})
      : items = items ?? [],
        warm = warm ?? [];
}

const _stop = {'для', 'на', 'из', 'со'};

String _norm(String s) => s.toLowerCase().replaceAll('ё', 'е');

String _stem(String w) {
  final cleaned = _norm(w).replaceAll(RegExp(r'[^a-zа-я0-9]'), '');
  return cleaned.length > 5 ? cleaned.substring(0, 5) : cleaned;
}

/// Подбирает до шести подходящих упражнений по названию.
List<String> impMatch(String name, List<Candidate> pool) {
  final tk = _norm(name)
      .split(RegExp(r'[^a-zа-я0-9]+'))
      .where((w) => w.length > 2 && !_stop.contains(w))
      .map(_stem)
      .toList();
  if (tk.isEmpty) return [];

  final scored = <MapEntry<String, double>>[];
  for (final c in pool) {
    final h = _norm(c.name);
    var pos = -1;
    var ord = 1;
    var ok = true;
    for (final t in tk) {
      final i = h.indexOf(t);
      if (i < 0) {
        ok = false;
        break;
      }
      if (i < pos) ord = 0;
      pos = i;
    }
    if (!ok) continue;
    final words = h.split(RegExp(r'[^a-zа-я0-9]+')).where((w) => w.isNotEmpty).length;
    final score = (h.startsWith(tk.first) ? 25 : 0) +
        ord * 40 +
        c.own * 15 -
        words * 10 -
        h.length * 0.05 -
        (RegExp(r'вариант|вид |pov').hasMatch(h) ? 15 : 0);
    scored.add(MapEntry(c.id, score.toDouble()));
  }
  scored.sort((a, b) => b.value.compareTo(a.value));
  return scored.take(6).map((e) => e.key).toList();
}

final _sets = RegExp(r'(\d+)\s*[x×х*]\s*(\d+)', caseSensitive: false);
final _kg = RegExp(r'(\d+(?:[.,]\d+)?)\s*(?:кг|kg)', caseSensitive: false);
final _head = RegExp(r'^((\d+|[ivx]+)[-\s]*(й|-й)?\s*)?(день|тренировка)\b', caseSensitive: false);

List<ImpProgram> impParse(String txt, List<Candidate> pool) {
  final progs = <ImpProgram>[];
  ImpProgram? cur;
  var inWarm = false;

  ImpProgram ensure() {
    if (cur == null) {
      cur = ImpProgram('Новая программа');
      progs.add(cur!);
    }
    return cur!;
  }

  for (var raw in txt.split('\n')) {
    final l = raw.trim();
    if (l.isEmpty) continue;
    final low = _norm(l);

    if (low.startsWith('разминка')) {
      final c = ensure();
      final rest = l.replaceFirst(RegExp(r'^разминка\s*[:—–-]?\s*', caseSensitive: false), '');
      if (rest.isNotEmpty) c.warm.add(rest);
      inWarm = true;
      continue;
    }
    if (inWarm && RegExp(r'^[-•*]\s+').hasMatch(l)) {
      cur!.warm.add(l.replaceFirst(RegExp(r'^[-•*]\s+'), ''));
      continue;
    }
    inWarm = false;

    final isHead = l.startsWith('#') ||
        l.endsWith(':') ||
        (_head.hasMatch(l) && !_sets.hasMatch(l));
    if (isHead) {
      final name = l.replaceAll(RegExp(r'^#+\s*|:$'), '').trim();
      cur = ImpProgram(name.isEmpty ? 'Программа' : name);
      progs.add(cur!);
      continue;
    }

    final c = ensure();
    final m = _sets.firstMatch(l);
    final wm = _kg.firstMatch(_norm(l));
    final name = l
        .replaceFirst(RegExp(r'[—–-]?\s*\d.*$'), '')
        .replaceFirst(RegExp(r'[—–:,-]+\s*$'), '')
        .trim();
    if (name.isEmpty) continue;
    final cands = impMatch(name, pool);
    c.items.add(ImpItem(
      raw: name,
      sets: m != null ? int.parse(m.group(1)!).clamp(1, 10).toInt() : 3,
      reps: m != null ? int.parse(m.group(2)!) : 10,
      weight: wm != null ? double.parse(wm.group(1)!.replaceAll(',', '.')) : 0,
      cands: cands,
    ));
  }
  return progs;
}
