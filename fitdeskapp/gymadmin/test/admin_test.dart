import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:gymadmin/Model/adminmodel.dart';
import 'package:gymadmin/controller/admincontroller.dart';
import 'package:gymadmin/controller/alertscontroller.dart';
import 'package:gymadmin/controller/broadcastcontroller.dart';
import 'package:gymadmin/view/admin_home.dart';

import 'helpers.dart';

Map<String, dynamic> gym(int id, {bool waiting = false, bool on = false}) => {
      'gym_id': id, 'name': 'Gym $id', 'enabled': on, 'balance': '500.00', 'waiting': waiting
    };

void main() {
  setUp(() => setUpApp(type: 'super admin'));
  tearDown(Get.reset);

  test('gyms that paid but are off come first', () {
    final g = GymWallet.sorted([gym(1), gym(2, waiting: true)].map(GymWallet.fromJson));
    expect(g.map((g) => g.id), [2, 1]);
    expect(g.first.balance, 500);
  });

  test('alerts and broadcasts use the admin address', () async {
    onRequest((_) => jsonResponse({'data': []}));
    await AlertsController().list.load();
    await BroadcastsController().list.reload();
    await searchPeople('ra');
    expect(sent.map((r) => r.url.path), [
      '/api/v1/admin/alerts', '/api/v1/admin/broadcasts', '/api/v1/admin/broadcasts/users'
    ]);
  });

  test('the token is only sent when it was typed in', () async {
    onRequest((_) => jsonResponse({'data': {'token_saved': true}}));
    final c = WhatsappSettingsController();
    Future<String?> save(String token) => c.save(
        phoneNumberId: '1', token: token, language: 'en', price: 1.5, minRecharge: 100);
    await save('');
    expect(sentBody().containsKey('access_token'), isFalse);
    await save('new');
    expect(sent.where((r) => r.method == 'POST').last.body, contains('"access_token":"new"'));
    expect(c.settings.data.value!.tokenSaved, isTrue);
  });

  testWidgets('home, turn on, and removing money after a confirmation', (tester) async {
    onRequest((r) => jsonResponse({
          'data': r.url.path.endsWith('/gyms') ? [gym(1, on: true), gym(2, waiting: true)] : []
        }));
    await pumpApp(tester, height: 1400);
    expect(find.byType(AdminHomeView), findsOneWidget);
    expect(find.text('Paid, still off'), findsOneWidget);
    await tester.tap(find.text('Turn on'));
    await settle(tester);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Turn on').last);
    await settle(tester);
    expect(sent.where((r) => r.method == 'POST').last.url.path, '/api/v1/admin/whatsapp/gyms/2/toggle');
    await closeMessage(tester);

    await tester.tap(find.widgetWithText(GymCard, 'Gym 2'));
    await settle(tester);
    await tester.tap(find.text('Add or remove money'));
    await settle(tester);
    await tester.tap(find.text('Remove money'));
    await settle(tester);
    await tester.enterText(find.widgetWithText(TextFormField, 'Amount'), '200');
    await tester.enterText(find.widgetWithText(TextFormField, 'Note'), 'Mistake');
    await tester.tap(find.text('Next'));
    await settle(tester);
    expect(find.text('₹300'), findsOneWidget); // the new balance
    await tester.tap(find.widgetWithText(ElevatedButton, 'Remove'));
    await settle(tester);
    expect(sent.where((r) => r.method == 'POST').last.body, '{"amount":-200,"note":"Mistake"}');
    expect(sent.any((r) => r.url.path.contains('/staff/') || r.url.path.contains('gym-owner')), isFalse);
  });
}
