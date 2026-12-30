import 'dart:convert';

import 'package:gymtrainee/Model/json_utils.dart';
import 'package:gymtrainee/widgets/date_calc.dart';

const _weekdays = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];

/// True when [day] ("Monday", "mon, wed", "Daily", empty) includes [date].
bool dayIncludes(String? day, DateTime date) {
  final v = (day ?? '').trim().toLowerCase();
  if (v.isEmpty || v == 'all' || v.startsWith('all ') || v.startsWith('every') || v == 'daily') {
    return true;
  }
  final today = _weekdays[date.weekday - 1];
  return v.split(RegExp(r'[^a-z]+')).any((w) => w.startsWith(today));
}

class Meal {
  final String? day;
  final String name; // "Breakfast"
  final String? time;
  final String details;
  final String? calories;
  const Meal({this.day, required this.name, this.time, this.details = '', this.calories});
}

/// One plan from GET /trainee/nutrition-schedules.
///
/// The meals are read from any of the usual layouts: a flat list with a "day"
/// on each row, days holding lists of meals, or a map such as
/// {"Monday": {"Breakfast": "Oats"}}.
class NutritionPlan {
  final int? id;
  final String? title;
  final String? startDate;
  final String? endDate;
  final String? notes;
  final List<Meal> meals;

  NutritionPlan.fromJson(Map<String, dynamic> j)
      : id = asInt(j['id']),
        title = _text(j, ['title', 'name', 'plan_name']),
        startDate = _text(j, ['start_date', 'date']),
        endDate = _text(j, ['end_date']),
        notes = _text(j, ['notes', 'description']),
        meals = _read(_firstOf(j, [
          'meals',
          'schedule',
          'schedules',
          'nutrition',
          'nutrition_schedule',
          'diet',
          'days',
          'items',
          'activities'
        ]));

  bool isCurrent(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final s = DateCalc.parse(startDate), e = DateCalc.parse(endDate);
    return (s == null || !s.isAfter(today)) && (e == null || !e.isBefore(today));
  }

  List<Meal> mealsOn(DateTime date) => meals.where((m) => dayIncludes(m.day, date)).toList();

  /// Meals grouped by day, in the order the server sent them.
  Map<String, List<Meal>> get byDay {
    final map = <String, List<Meal>>{};
    for (final m in meals) {
      map.putIfAbsent(m.day ?? 'Every day', () => []).add(m);
    }
    return map;
  }

  // ---------------- parsing ----------------

  static const _dayKeys = ['day', 'days', 'day_name', 'weekday'];
  static const _nameKeys = ['meal', 'meal_type', 'meal_name', 'type', 'name', 'title'];
  static const _foodKeys = [
    'details', 'items', 'foods', 'food', 'food_items', 'menu', 'description', 'text', 'notes'
  ];
  static const _listKeys = ['meals', 'schedule', 'items', 'foods'];

  static dynamic _firstOf(Map<String, dynamic> j, List<String> keys) {
    for (final k in keys) {
      final v = j[k];
      if (v == null || v == '' || (v is List && v.isEmpty) || (v is Map && v.isEmpty)) continue;
      return v;
    }
    return null;
  }

  static String? _text(Map<String, dynamic> j, List<String> keys) {
    final v = _firstOf(j, keys);
    if (v == null) return null;
    final s = _food(v).trim();
    return s.isEmpty ? null : s;
  }

  static bool _isDay(String key) {
    final k = key.trim().toLowerCase();
    return _weekdays.any((d) => k.startsWith(d) && k.endsWith('day') || k == d) ||
        RegExp(r'^day\s*\d+$').hasMatch(k) ||
        k == 'daily' ||
        k.replaceAll(' ', '') == 'everyday';
  }

  static List<Meal> _read(dynamic node, {String? day}) {
    if (node is String) {
      final s = node.trim();
      if (s.startsWith('[') || s.startsWith('{')) {
        try {
          return _read(json.decode(s), day: day);
        } on FormatException {
          // plain text that happens to start with a bracket
        }
      }
      return s.isEmpty ? [] : [Meal(day: day, name: 'Meal', details: s)];
    }
    if (node is List) return [for (final e in node) ..._read(e, day: day)];
    final m = asMap(node);
    if (m == null || m.isEmpty) return [];

    final ownDay = _text(m, _dayKeys) ?? day;
    final name = _firstOf(m, _nameKeys);
    if (name is String) {
      final kcal = _text(m, ['calories', 'kcal']);
      return [
        Meal(
          day: ownDay,
          name: name.trim(),
          time: _text(m, ['time', 'meal_time']),
          details: _text(m, _foodKeys) ?? '',
          calories: kcal,
        )
      ];
    }
    // {"day": "Monday", "meals": [...]}
    if (_dayKeys.any(m.containsKey)) {
      final inner = _firstOf(m, _listKeys);
      if (inner != null) return _read(inner, day: ownDay);
      m.removeWhere((k, _) => _dayKeys.contains(k));
    }
    // {"Monday": ...} or {"Breakfast": ...}
    return [
      for (final e in m.entries)
        if (_isDay(e.key))
          ..._read(e.value, day: e.key)
        else if (e.value != null && _food(e.value).isNotEmpty && e.key != 'id')
          Meal(day: ownDay, name: _title(e.key), details: _food(e.value)),
    ];
  }

  static String _title(String key) {
    final s = key.replaceAll('_', ' ').trim();
    return s.isEmpty ? 'Meal' : s[0].toUpperCase() + s.substring(1);
  }

  /// "Oats", ["Oats", "Milk"] or [{"name": "Oats", "quantity": "50 g"}] as text.
  static String _food(dynamic v) {
    if (v == null) return '';
    if (v is List) return v.map(_food).where((s) => s.isNotEmpty).join(', ');
    if (v is Map) {
      final m = asMap(v)!;
      final name = _firstOf(m, ['name', 'food', 'item', 'title', 'description']);
      if (name == null) {
        return m.entries
            .where((e) => e.value != null && e.key != 'id')
            .map((e) => '${_title(e.key)}: ${_food(e.value)}')
            .join(', ');
      }
      final amount = _firstOf(m, ['quantity', 'qty', 'amount', 'portion']);
      final unit = _firstOf(m, ['unit']);
      return [_food(name), if (amount != null) _food(amount), if (unit != null) _food(unit)]
          .join(' ');
    }
    return v.toString().trim();
  }
}
