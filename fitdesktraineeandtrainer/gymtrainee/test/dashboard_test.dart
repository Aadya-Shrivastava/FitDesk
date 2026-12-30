import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:gymtrainee/main.dart';
import 'package:gymtrainee/widgets/routes/page_constants.dart';
import 'package:gymtrainee/widgets/routes/page_routes.dart';
import 'package:gymtrainee/widgets/session.dart';

import 'helpers.dart';

void main() {
  setUp(() async {
    await setUpApp();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('razorpay_flutter'), (_) async => null);
    onRequest((r) => switch (r.url.path.split('/v1').last) {
          '/trainee/membership' => jsonResponse({
              'success': true,
              'data': {
                'status': 'active',
                'plan': {'id': 17, 'title': 'Gold', 'package': 'quarterly'},
                'start_date': '2026-10-18',
                'expiry_date': null,
                'freezes': [],
                'history': [],
              }
            }),
          '/trainee/workouts/today' => jsonResponse({
              'success': true,
              'data': {
                'activities': [
                  {'day': 'Daily', 'activity_name': 'Squat', 'sets': 3, 'reps': 12}
                ]
              }
            }),
          '/trainee/nutrition-schedules' => jsonResponse({
              'success': true,
              'data': {
                'nutrition_schedules': [
                  {'id': 1, 'meals': {'Breakfast': 'Oats with milk'}}
                ]
              }
            }),
          '/trainee/notifications' => jsonResponse({
              'success': true,
              'data': {'notifications': [], 'unread_count': 4}
            }),
          '/trainee/events' => jsonResponse({'message': 'off'}, 403),
          _ => jsonResponse({'success': true, 'data': []}),
        });
  });
  tearDown(Get.reset);

  testWidgets('home shows the new cards and the menu opens every new screen',
      (tester) async {
    tester.view.physicalSize = const Size(360, 3200); // narrow phone, tall to show all
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MyApp());
    await tester.pump(const Duration(seconds: 4));
    await settleFonts(tester);
    await tester.pump(const Duration(seconds: 1));
    await settleFonts(tester);
    expect(Get.currentRoute, RouteName.dashboard);

    for (final t in [
      'Scan to check in',
      'Lifetime',
      'Today\'s workout',
      'Squat  •  3 × 12',
      'Today\'s meals',
      'Breakfast: Oats with milk',
      '4', // unread badge
      'Progress',
      'Diet',
      'Membership',
      'Fees',
    ]) {
      expect(find.text(t), findsWidgets, reason: t);
    }

    await tester.tap(find.byIcon(Icons.menu_rounded));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await settleFonts(tester);
    final drawer = find.byType(Drawer);
    for (final t in [
      'Scan to check in',
      'Membership',
      'Fees',
      'My progress',
      'Diet plan',
      'Notifications',
      'Settings',
    ]) {
      expect(find.descendant(of: drawer, matching: find.text(t)), findsOneWidget, reason: t);
    }

    await tester.tap(find.text('Settings'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await settleFonts(tester);
    expect(Get.currentRoute, RouteName.settings);
    expect(find.text('Get reminders on WhatsApp'), findsOneWidget);
    expect(Session.isLoggedIn, isTrue);
  });

  test('every new route is registered', () {
    final names = [for (final GetPage p in AppRoutes.appRoutes()) p.name];
    expect(
        names,
        containsAll([
          RouteName.addAttendance,
          RouteName.checkinResult,
          RouteName.membership,
          RouteName.viewfees,
          RouteName.upiPayment,
          RouteName.progress,
          RouteName.progressCompare,
          RouteName.nutrition,
          RouteName.settings,
        ]));
  });
}
