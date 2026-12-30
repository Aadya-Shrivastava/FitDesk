import 'dart:convert';

import 'parse_utils.dart';

const mealNames = {
  'break_fast': 'Breakfast',
  'mid_morning_snacks': 'Mid-morning snack',
  'lunch': 'Lunch',
  'afternoon_snacks': 'Afternoon snack',
  'dinner': 'Dinner',
};

/// An AI workout or diet plan. [plan] stays the raw JSON, so an edited plan
/// goes back complete, with fields this app does not know about.
class AiPlan {
  final int id;
  final int? memberId;
  final String memberName, type, status;
  final Map<String, dynamic> plan;

  AiPlan.fromJson(Map<String, dynamic> j)
      : id = asInt(j['id']) ?? 0,
        memberId = asInt(j['trainee_id']),
        memberName = asText(j['member_name']) ?? 'Member',
        type = (asText(j['type']) ?? 'workout').toLowerCase(),
        status = (asText(j['status']) ?? 'draft').toLowerCase(),
        plan = _plan(j['plan']);

  static Map<String, dynamic> _plan(dynamic v) {
    if (v is String) {
      try {
        v = json.decode(v);
      } on FormatException {
        return {};
      }
    }
    return asMap(v) ?? {};
  }

  bool get isWorkout => type != 'diet';
  bool get isDraft => status == 'draft';
  String get title => isWorkout ? 'Workout plan' : 'Diet plan';
  String get summary => asText(plan['summary']) ?? '';
  List<String> get precautions =>
      asList(plan['precautions']).map(asText).nonNulls.toList();

  /// A copy that can be edited without touching this plan.
  Map<String, dynamic> copyPlan() => asMap(json.decode(json.encode(plan)))!;
}

/// Keeps numbers as numbers and text such as "8-12" as text.
dynamic numberOrText(String text) => int.tryParse(text) ?? double.tryParse(text) ?? text;

/// "3 sets x 12 • 20 kg • rest 60 s"
String exerciseLine(Map<String, dynamic> e) {
  final kg = asDouble(e['weight_kg']) ?? 0;
  return [
    if (asText(e['sets']) != null || asText(e['reps']) != null)
      '${asText(e['sets']) ?? '-'} × ${asText(e['reps']) ?? '-'}',
    if (kg > 0) '${kg % 1 == 0 ? kg.toInt() : kg} kg',
    if ((asInt(e['rest_seconds']) ?? 0) > 0) 'rest ${asInt(e['rest_seconds'])} s',
  ].join('  •  ');
}
