import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:gymadmin/Model/broadcastmodel.dart';
import 'package:gymadmin/Model/leadmodel.dart';
import 'package:gymadmin/Model/ownermodel.dart';
import 'package:gymadmin/controller/broadcastcontroller.dart';
import 'package:gymadmin/controller/leadscontroller.dart';
import 'package:gymadmin/controller/ownercontroller.dart';
import 'package:gymadmin/controller/walletcontroller.dart';
import 'package:gymadmin/view/broadcasts.dart';
import 'package:gymadmin/view/leads.dart';
import 'package:gymadmin/view/member_actions.dart';
import 'package:gymadmin/view/qr_screens.dart';
import 'package:gymadmin/view/today.dart';
import 'package:gymadmin/widgets/api_client.dart';
import 'package:gymadmin/widgets/razorpay_gateway.dart';
import 'package:gymadmin/widgets/session.dart';
import 'package:http/http.dart' as http;

import 'helpers.dart';

final svg = base64.encode(utf8.encode(
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10"><rect width="5" height="5"/></svg>'));
final enquiry = {
  'gym_name': 'Iron Gym',
  'powered_by': 'Apex Innovation IT Solutions',
  'url': 'https://x.in/e/abc',
  'svg_base64': svg,
  'visits': 14,
  'enquiries': 6
};

class FakeGateway implements CheckoutGateway {
  Map<String, dynamic>? opened;
  @override
  void listen({required onPaid, required onFailed}) {}
  @override
  void open(Map<String, dynamic> options) => opened = options;
  @override
  void dispose() {}
}

http.Response offline() => throw http.ClientException('offline');

void main() {
  setUp(setUpApp);
  tearDown(Get.reset);

  group('enquiry QR', () {
    test('opens without internet from the saved copy, until logout', () async {
      onRequest((_) => jsonResponse({'data': enquiry}));
      await EnquiryQrController().qr.load();
      onRequest((_) => offline());
      final c = EnquiryQrController()..open();
      expect(c.qr.data.value!.gymName, 'Iron Gym');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(c.qr.data.value, isNotNull);
      await Session.clear();
      expect(GetStorage().read(EnquiryQrController.storageKey), isNull);
    });

    test('a poster that is not a PDF is refused', () async {
      onRequest((_) => http.Response('<html>', 200));
      await expectLater(EnquiryQrController.poster(), throwsA(isA<ApiException>()));
      onRequest((_) => http.Response('%PDF-1.7', 200));
      expect((await EnquiryQrController.poster()).path, endsWith('.pdf'));
      expect(sent.last.headers['Authorization'], 'Bearer test-token');
    });

    testWidgets('shows what a visitor needs', (tester) async {
      onRequest((_) => jsonResponse({'data': enquiry}));
      await pumpApp(tester, home: const EnquiryQrView());
      for (final t in ['Iron Gym', 'by FitDesk', 'Powered by Apex Innovation IT Solutions']) {
        expect(find.text(t), findsOneWidget);
      }
      expect(SvgQr.decode(svg), contains('<svg'));
      expect(SvgQr.decode('not base64!'), isNull);
    });
  });

  testWidgets('an expired check-in QR does not stay on the screen', (tester) async {
    onRequest((_) => jsonResponse({'data': {'branch': 'Main', 'svg_base64': svg, 'refresh_in': 30}}));
    await pumpApp(tester,
        home: BranchQrView(branch: Branch.fromJson({'id': 1, 'name': 'Main'})));
    expect(find.byType(SvgQr), findsOneWidget);
    onRequest((_) => offline());
    await tester.pump(const Duration(seconds: 31));
    await settle(tester);
    expect(find.byType(SvgQr), findsNothing);
    expect(find.text('Try again'), findsOneWidget);
    await tester.pumpWidget(const SizedBox()); // stops the timer
  });

  group('leads', () {
    test('filters, counts and notes', () async {
      onRequest((_) => jsonResponse({
            'data': {
              'leads': [
                {'id': 1, 'name': 'Ravi', 'status': 'new', 'follow_up_date': '2020-01-01'}
              ],
              'counts': {'new': '3'},
              'last_page': 1
            }
          }));
      final c = LeadsController('due');
      await c.list.reload();
      expect(sent.last.url.queryParameters['due'], '1');
      expect(c.filters['new'], 'New (3)');
      expect(c.list.items.single.isDue, isTrue);
      final l = Lead.fromAnswer({
        'data': {
          'lead': {'id': 1, 'name': 'Ravi'},
          'notes': [{'note': 'Call back'}]
        }
      });
      expect(l.notes.single.text, 'Call back');
      expect(Lead.fromJson({'id': 1, 'counts': []}).notes, isEmpty);
    });

    test('changing the status keeps the other fields', () async {
      onRequest((_) => jsonResponse({'success': true}));
      final l = Lead.fromJson({
        'id': 4, 'name': 'Ravi', 'phone': '9876543210', 'interest': 'Yoga',
        'follow_up_date': '2027-01-04T00:00:00Z'
      });
      expect(await LeadController.save(l, {'status': 'lost'}), isNull);
      expect(sent.single.method, 'PUT');
      expect(sentBody(), containsPair('interest', 'Yoga'));
      expect(sentBody(), containsPair('follow_up_date', '2027-01-04'));
      expect(sentBody(), containsPair('status', 'lost'));
    });

    testWidgets('after a call it offers a follow-up note', (tester) async {
      onRequest((_) => jsonResponse(
          {'data': {'id': 1, 'name': 'Ravi', 'phone': '9876543210', 'status': 'new'}}));
      tester.binding.defaultBinaryMessenger.setMockMessageHandler(
          'dev.flutter.pigeon.url_launcher_android.UrlLauncherApi.launchUrl', null);
      await pumpApp(tester, home: const LeadView(id: 1), height: 1300);
      expect(find.text('Make member'), findsOneWidget);
      final state = tester.state(find.byType(LeadView)) as WidgetsBindingObserver;
      state.didChangeAppLifecycleState(AppLifecycleState.paused);
      state.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await settle(tester);
      expect(find.text('How did the call go?'), findsNothing); // no call was made
    });
  });

  test('overview reads numbers, lists and odd shapes', () {
    final o = Overview.fromJson({
      'collection': {'today': '1500.00', 'today_by_method': {'cash': '500', 'upi': 1000}},
      'dues': {
        'total': '2000.00', 'count': 1,
        'list': [{'fee_id': 1, 'member_id': 65, 'name': 'K', 'balance': '2000.00', 'upi_to_verify': true}]
      },
      'members': {'active': 9, 'expiring_7_days': [{'id': 3, 'name': 'A'}], 'expired': []},
      'checkins_today': '5',
      'leads': {'open': 2, 'follow_up_due': [{'id': 1, 'name': 'Ravi'}]}
    });
    expect((o.collectedToday, o.byMethod['upi'], o.duesTotal, o.checkins), (1500, 1000, 2000, 5));
    expect(o.dues.single.upiToVerify, isTrue);
    expect(o.expiring.single.id, 3);
    expect(Overview.fromJson({'collection': [], 'members': []}).active, 0);
  });

  testWidgets('every number on Today opens its list', (tester) async {
    onRequest((_) => jsonResponse({
          'data': {
            'dues': {'count': 1, 'total': 700, 'list': [{'name': 'Asha', 'balance': 700, 'phone': '9876543210'}]},
            'members': {'active': 1, 'expired': []},
          }
        }));
    await pumpApp(tester, home: TodayView(), height: 1400);
    await tester.tap(find.text('1 fee due'));
    await settle(tester);
    expect(find.text('Asha'), findsOneWidget);
    expect(find.text('WhatsApp'), findsOneWidget);
  });

  group('broadcast', () {
    test('a retry keeps its id, a changed message gets a new one', () async {
      onRequest((_) => offline());
      final c = BroadcastFormController()
        ..choose(Audience.fromJson({'key': 'expiring', 'label': 'Ending', 'needs': 'days'}));
      expect(await c.send('T', 'M'), isNotNull);
      onRequest((_) => jsonResponse({'success': true}));
      expect(await c.send('T', 'M'), isNull);
      expect(sentBody(0)['request_id'], sentBody(1)['request_id']);
      expect(sentBody(1), containsPair('days', 7));
      await c.send('T', 'M');
      expect(sentBody(2)['request_id'], isNot(sentBody(1)['request_id']));
      expect(sentBody(0)['request_id'], matches(RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));
    });

    test('says what is missing', () {
      final c = BroadcastFormController();
      expect(c.missing, isNotNull);
      c.choose(Audience.fromJson({'key': 'plan', 'needs': 'plan_id'}));
      expect(c.missing, isNotNull);
      c.picked.value = 18;
      expect(c.missing, isNull);
      expect(c.target, {'audience': 'plan', 'plan_id': 18});
      c.choose(Audience.fromJson({'key': 'some', 'needs': 'user_ids'}));
      c.people.add(Person.fromJson({'id': 5, 'name': 'A'}));
      expect(c.target, {'audience': 'some', 'user_ids': [5]});
    });

    testWidgets('nothing is sent before the count is confirmed', (tester) async {
      onRequest((r) => switch (r.url.pathSegments.last) {
            'options' => jsonResponse({
                'data': {'audiences': [{'key': 'all', 'label': 'All members', 'needs': null}]}
              }),
            'preview' => jsonResponse({'data': {'recipients': 42, 'with_push': 30, 'names': ['A']}}),
            _ => jsonResponse({'success': true}),
          });
      await pumpApp(tester, home: const BroadcastFormView());
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await settle(tester);
      await tester.tap(find.text('All members').last);
      await settle(tester);
      await tester.enterText(find.widgetWithText(TextFormField, 'Title'), 'Holiday');
      await tester.enterText(find.widgetWithText(TextFormField, 'Message'), 'Closed on Friday');
      await tester.tap(find.text('Check and send'));
      await settle(tester);
      expect(find.text('42'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await settle(tester);
      expect(sent.any((r) => r.url.path.endsWith('/broadcasts')), isFalse);
    });
  });

  group('wallet', () {
    final notes = <String>[];
    late FakeGateway gate;
    WalletController make() {
      notes.clear();
      gate = FakeGateway();
      return Get.put(WalletController(gateway: gate, notify: (t, m) => notes.add('$t: $m')));
    }

    http.Response answer(http.Request r, http.Response verify) =>
        switch (r.url.pathSegments.last) {
          'verify' => verify,
          'recharge' => jsonResponse({
              'success': true, 'key_id': 'k', 'order_id': 'o1', 'amount': 50000, 'currency': 'INR',
              'prefill': []
            }),
          'wallet' => jsonResponse({'data': {'enabled': false, 'balance': '10.00', 'min_recharge': '100.00'}}),
          _ => jsonResponse({'data': {'transactions': [{'amount': '5.00', 'type': 'debit'}]}}),
        };

    test('a 502 keeps the payment and confirms it later', () async {
      onRequest((r) => answer(r, jsonResponse({'success': false, 'message': 'x'}, 502)));
      final c = make();
      expect(await c.recharge(500), isNull);
      expect(gate.opened!['amount'], 50000);
      await c.onPaid('o1', 'p1', 's1');
      expect(notes.last, contains('payment is safe'));
      expect(await c.recharge(500), contains('still being confirmed'));
      Get.delete<WalletController>();
      onRequest((r) => answer(r, jsonResponse({'success': true})));
      final again = make(); // the app was opened again
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(again.pending.value, isNull);
      expect(notes.single, startsWith('Recharge done'));
      expect(again.statement.items.single.amount, -5);
      expect(again.wallet.data.value!.minRecharge, 100);
    });

    test('cancelling frees the button', () async {
      onRequest((r) => answer(r, jsonResponse({})));
      final c = make();
      await c.recharge(500);
      expect(c.paying.value, isTrue);
      c.onFailed(true);
      expect(c.paying.value, isFalse);
      expect(c.pending.value, isNull);
    });
  });

  testWidgets('a plan change shows the price first', (tester) async {
    onRequest((r) => switch (r.url.pathSegments.last) {
          'membership' => jsonResponse({
              'data': {'status': 'active', 'plan': {'title': 'Gold'}, 'expiry_date': '2099-01-01'}
            }),
          'memberships' => jsonResponse({'data': {'memberships': [{'id': 18, 'title': 'Silver'}]}}),
          _ => jsonResponse({'data': {'price': '3000.00', 'credit': 500, 'payable': 2500}}),
        });
    await pumpApp(tester,
        home: MemberActionsView(person: Person.fromJson({'id': 65, 'name': 'Khyati'})), height: 1200);
    expect(find.text('Gold'), findsOneWidget);
    await tester.tap(find.text('Change plan'));
    await settle(tester);
    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await settle(tester);
    await tester.tap(find.text('Silver').last);
    await settle(tester);
    await tester.tap(find.text('See the price'));
    await settle(tester);
    expect(find.text('₹2,500'), findsOneWidget);
    expect(json.decode(sent.last.body), {'membership_plan': 18, 'preview': true});
    await tester.tap(find.widgetWithText(ElevatedButton, 'Change plan'));
    await settle(tester);
    expect(sent.where((r) => r.method == 'POST').last.body, '{"membership_plan":18}');
    await closeMessage(tester);
  });
}
