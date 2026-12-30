import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:gymtrainee/Model/nutritionmodel.dart';
import 'package:gymtrainee/controller/nutritioncontroller.dart';
import 'package:gymtrainee/controller/todayworkoutcontroller.dart';
import 'package:gymtrainee/view/nutrition.dart';
import 'package:gymtrainee/view/viewtodayworkout.dart';
import 'package:gymtrainee/widgets/api_client.dart';

import 'helpers.dart';

final monday = DateTime(2026, 12, 28);

Map<String, dynamic> exercise(String day, String name) =>
    {'day': day, 'activity_name': name, 'weight': 20, 'sets': 3, 'reps': '12', 'rest': 60};

void main() {
  setUp(setUpApp);
  tearDown(Get.reset);

  test('day matching', () {
    for (final d in ['Monday', 'mon', 'Mon, Wed', 'Daily', 'Every day', '', null]) {
      expect(dayIncludes(d, monday), isTrue, reason: '$d');
    }
    for (final d in ['Tuesday', 'Wed, Fri', 'Day 2']) {
      expect(dayIncludes(d, monday), isFalse, reason: d);
    }
  });

  test('today\'s exercises from every likely answer', () {
    final week = [exercise('Monday', 'Squat'), exercise('Tuesday', 'Row')];
    for (final data in [
      {'workouts': [{'id': 1, 'activities': week}]},
      {'workout': {'id': 1, 'activities': week}},
      {'activities': week},
      [{'id': 1, 'activities': week}],
    ]) {
      final list = TodayWorkoutController.parse({'success': true, 'data': data}, monday);
      expect(list.map((a) => a.activityName), ['Squat'], reason: '$data');
    }
    expect(TodayWorkoutController.parse({'success': true, 'data': []}, monday), isEmpty);
    expect(TodayWorkoutController.parse({'success': true, 'data': null}, monday), isEmpty);
  });

  test('meals from every likely layout', () {
    final layouts = <dynamic>[
      [
        {'day': 'Monday', 'meal': 'Breakfast', 'food': 'Oats'},
        {'day': 'Tuesday', 'meal': 'Breakfast', 'food': 'Eggs'},
      ],
      [
        {'day': 'Monday', 'meals': [{'name': 'Breakfast', 'items': ['Oats']}]},
      ],
      {'Monday': {'Breakfast': 'Oats'}, 'Tuesday': {'Breakfast': 'Eggs'}},
      {'Monday': {'breakfast': [{'name': 'Oats'}]}},
    ];
    for (final meals in layouts) {
      for (final value in [meals, json.encode(meals)]) {
        final today = NutritionPlan.fromJson({'id': 1, 'meals': value}).mealsOn(monday);
        expect(today.map((m) => '${m.name}: ${m.details}'), ['Breakfast: Oats'], reason: '$value');
      }
    }
    final text = NutritionPlan.fromJson({
      'schedule': [{'meal_type': 'Lunch', 'items': [{'name': 'Rice', 'quantity': 100, 'unit': 'g'}, 'Dal']}]
    });
    expect(text.meals.single.details, 'Rice 100 g, Dal');
    expect(NutritionPlan.fromJson({'id': 1, 'meals': []}).meals, isEmpty);
  });

  test('a switched-off module is not an error message from the server', () async {
    onRequest((_) => jsonResponse({'message': 'Module disabled'}, 403));
    final c = NutritionController();
    await c.fetchPlans();
    expect(c.error.value, Api.notAvailable);
  });

  test('weight labels', () {
    expect(['20', '22.5', '0', '', 'Bodyweight'].map(weightLabel),
        ['20 kg', '22.5 kg', '-', '-', 'Bodyweight']);
  });

  testWidgets('diet screen: not available, then the plan after a retry', (tester) async {
    onRequest((_) => jsonResponse({}, 403));
    await tester.pumpWidget(GetMaterialApp(home: NutritionView()));
    await settleFonts(tester);
    expect(find.text('Not available at your gym'), findsOneWidget);

    onRequest((_) => jsonResponse({
          'success': true,
          'data': {
            'nutrition_schedules': [
              {'id': 1, 'title': 'Lean plan', 'notes': 'Drink water',
               'meals': [{'meal': 'Breakfast', 'food': 'Oats', 'calories': '350'}]}
            ]
          }
        }));
    await tester.runAsync(Get.find<NutritionController>().fetchPlans);
    await settleFonts(tester);
    for (final t in ['Lean plan', 'Drink water', 'Breakfast', 'Oats', '350 kcal']) {
      expect(find.text(t), findsOneWidget, reason: t);
    }
  });
}
