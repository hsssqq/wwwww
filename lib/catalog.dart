import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import 'model.dart';

/// Группы мышц: ключ → (название, цвет в ARGB).
const Map<String, (String, int)> groupInfo = {
  'legs': ('Ноги', 0xFFD6402F),
  'chest': ('Грудь', 0xFF2F6BFF),
  'back': ('Спина', 0xFF1FA05A),
  'shoulders': ('Плечи', 0xFFE0A800),
  'core': ('Пресс', 0xFF8A97A8),
  'arms': ('Руки', 0xFF8E5BD9),
  'cardio': ('Кардио', 0xFFE07A2F),
};

/// Упражнение, приведённое к одному виду независимо от источника.
class ExInfo {
  final String id;
  final String name;
  final String group;
  final double defaultWeight;
  final int defaultReps;
  final bool bodyweight;
  final List<String> steps;
  final String target;
  final String equipment;

  const ExInfo({
    required this.id,
    required this.name,
    required this.group,
    required this.defaultWeight,
    required this.defaultReps,
    required this.bodyweight,
    required this.steps,
    required this.target,
    required this.equipment,
  });

  (String, int) get groupStyle => groupInfo[group] ?? groupInfo['core']!;
}

/// Строка из exercises.json:
/// [id, name_en, bodypart, equipment, target, steps_ru[], pk, name_ru]
class LibRow {
  final String id;
  final String nameEn;
  final String bodypart;
  final String equipment;
  final String target;
  final List<String> steps;
  final String nameRu;
  const LibRow(this.id, this.nameEn, this.bodypart, this.equipment, this.target,
      this.steps, this.nameRu);
}

class Catalog {
  final Map<String, List<dynamic>> lib; // встроенные упражнения (LIB из HTML)
  final Map<String, String> bodypartGroup; // BP
  final Map<String, String> equipmentRu; // RU_EQ
  final Map<String, String> targetRu; // RU_TG
  final List<String> bodyweightEquipment; // NOKG
  final Map<String, double> defaultWeights; // DEFW
  final List<LibRow> rows; // полная библиотека

  Catalog._(this.lib, this.bodypartGroup, this.equipmentRu, this.targetRu,
      this.bodyweightEquipment, this.defaultWeights, this.rows);

  static Future<Catalog> load() async {
    final data =
        jsonDecode(await rootBundle.loadString('assets/data.json')) as Map;
    final rowsRaw =
        jsonDecode(await rootBundle.loadString('assets/exercises.json'))
            as List;

    Map<String, T> map<T>(String k, T Function(dynamic) f) =>
        ((data[k] ?? {}) as Map).map((key, v) => MapEntry(key as String, f(v)));

    final rows = rowsRaw.map((r) {
      final a = r as List;
      return LibRow(
        a[0] as String,
        a[1] as String,
        a[2] as String,
        a[3] as String,
        a[4] as String,
        (a[5] as List).cast<String>(),
        (a.length > 7 && a[7] != null) ? a[7] as String : a[1] as String,
      );
    }).toList();

    return Catalog._(
      map<List<dynamic>>('LIB', (v) => v as List),
      map<String>('BP', (v) => v as String),
      map<String>('RU_EQ', (v) => v as String),
      map<String>('RU_TG', (v) => v as String),
      ((data['NOKG'] ?? []) as List).cast<String>(),
      map<double>('DEFW', (v) => (v as num).toDouble()),
      rows,
    );
  }

  LibRow? rowById(String id) {
    final n = id.startsWith('x') ? id.substring(1) : id;
    for (final r in rows) {
      if (r.id == n) return r;
    }
    return null;
  }

  /// Информация по id: встроенное, из библиотеки (префикс x) или своё.
  ExInfo? info(String id, AppState s) {
    final l = lib[id];
    if (l != null) {
      // [name, group, w, r, target, steps, url?, bw?]
      return ExInfo(
        id: id,
        name: l[0] as String,
        group: l[1] as String,
        defaultWeight: (l[2] as num).toDouble(),
        defaultReps: (l[3] as num).toInt(),
        bodyweight: l.length > 7 && l[7] == true,
        steps: ((l.length > 5 ? l[5] : null) as List?)?.cast<String>() ??
            const [],
        target: (l.length > 4 ? l[4] : '') as String,
        equipment: '',
      );
    }
    if (id.startsWith('x')) {
      final r = rowById(id);
      if (r == null) return null;
      final eq = r.equipment;
      return ExInfo(
        id: id,
        name: r.nameRu,
        group: bodypartGroup[r.bodypart] ?? 'core',
        defaultWeight: defaultWeights[eq] ?? 0,
        defaultReps: 10,
        bodyweight: bodyweightEquipment.contains(eq),
        steps: r.steps,
        target: targetRu[r.target] ?? r.target,
        equipment: equipmentRu[eq] ?? eq,
      );
    }
    final c = s.custom[id];
    if (c != null) {
      return ExInfo(
        id: id,
        name: c.name,
        group: c.group,
        defaultWeight: c.weight,
        defaultReps: c.reps,
        bodyweight: c.bodyweight,
        steps: const [],
        target: '',
        equipment: '',
      );
    }
    return null;
  }

  /// Поиск по библиотеке (русское и английское название).
  List<LibRow> search(String q, {String group = '', String equipment = ''}) {
    final needle = q.trim().toLowerCase().replaceAll('ё', 'е');
    return rows.where((r) {
      if (equipment.isNotEmpty && r.equipment != equipment) return false;
      if (group.isNotEmpty &&
          (bodypartGroup[r.bodypart] ?? 'core') != group) {
        return false;
      }
      if (needle.isEmpty) return true;
      return r.nameRu.toLowerCase().contains(needle) ||
          r.nameEn.toLowerCase().contains(needle);
    }).toList();
  }
}
