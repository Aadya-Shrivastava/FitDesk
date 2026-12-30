import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:gymadmin/Model/aiplanmodel.dart';
import 'package:gymadmin/Model/parse_utils.dart';
import 'package:gymadmin/Model/staffmodel.dart';
import 'package:gymadmin/controller/aiplancontroller.dart';
import 'package:gymadmin/controller/checkincontroller.dart';
import 'package:gymadmin/controller/progresscontroller.dart';
import 'package:gymadmin/controller/staffcontroller.dart';
import 'package:gymadmin/view/ai_plan_review.dart';
import 'package:gymadmin/view/my_members.dart';
import 'package:gymadmin/view/my_work.dart';
import 'package:gymadmin/widgets/api_client.dart';
import 'package:gymadmin/widgets/screen_kit.dart';
import 'package:gymadmin/widgets/ui_kit.dart';
import 'package:http/http.dart' as http;

import 'helpers.dart';

Map<String, dynamic> member(int id, [Map<String, dynamic> more = const {}]) =>
    {'id': id, 'name': 'Member $id', 'status': 'active', ...more};

final draft = AiPlan.fromJson({
  'id': 9,
  'trainee_id': 65,
  'member_name': 'Khyati',
  'type': 'workout',
  'status': 'draft',
  'plan': {
    'summary': 'Start easy',
    'precautions': ['Warm up'],
    'extra': 'keep me',
    'days': [
      {
        'day': 'Monday',
        'focus': 'Chest',
        'exercises': [
          {'name': 'Push-ups', 'sets': 3, 'reps': '8-12', 'rest_seconds': 60, 'weight_kg': 0}
        ]
      }
    ]
  }
});

void main() {
  setUp(() => setUpApp(type: 'trainer'));
  tearDown(Get.reset);

  test('home and members survive missing and odd values', () {
    final h = StaffHome.fromJson({'my_attendance': [], 'members': [], 'ai_drafts': '2'});
    expect(h.attendance, isNull);
    expect(h.count('active'), 0);
    expect(h.aiDrafts, 2);
    final m = StaffMember.fromJson({'id': '7', 'name': null, 'status': 'expired', 'age': null});
    expect(m.id, 7);
    expect(memberStatus(m).$1, 'Expired');
    final soon = StaffMember.fromJson(
        member(1, {'expiry_date': apiDate(DateTime.now().add(const Duration(days: 3)))}));
    expect(memberStatus(soon).$1, '3 days left');
  });

  test('members: pages are added, and a new filter starts over', () async {
    onRequest((r) => jsonResponse({
          'data': {
            'members': [member(int.parse(r.url.queryParameters['page']!))],
            'total': 2,
            'page': 1,
            'last_page': 2
          }
        }));
    final c = StaffMembersController('expiring');
    await c.list.reload();
    expect(sent.last.url.queryParameters['filter'], 'expiring');
    await c.list.loadMore();
    await c.list.loadMore(); // no third page
    expect(c.list.items.map((m) => m.id), [1, 2]);
    expect(sent.length, 2);
    c.search('ra & co');
    expect(c.list.items, isEmpty);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(sent.last.url.queryParameters['search'], 'ra & co');
  });

  test('an answer to an older search is thrown away', () async {
    final c = StaffMembersController();
    var n = 0;
    onRequest((r) => jsonResponse({'data': {'members': [member(++n)]}}));
    final slow = c.list.reload();
    final fast = c.list.reload();
    await Future.wait([slow, fast]);
    expect(c.list.items.single.id, 2);
  });

  test('progress uses the address of this member', () async {
    onRequest((r) => jsonResponse({'data': {'series': [], 'photos': []}}));
    final c = ProgressController(65);
    expect(await c.addValues(DateTime(2026, 12, 30), {'Weight': 78.5}), isNull);
    expect(sent.first.url.path, '/api/v1/staff/members/65/progress');
    expect(sentBody(), {'date': '2026-12-30', 'measurements': {'Weight': 78.5}});
  });

  test('pay comes as a list, under a key, or alone', () {
    final row = {'salary': '1000.00', 'total': 1500, 'status': 'paid'};
    for (final data in [[row], {'pays': [row]}, row]) {
      final p = PayRow.listFrom({'data': data}).single;
      expect((p.salary, p.total, p.isPaid), (1000, 1500, true));
    }
    expect(PayRow.listFrom({'data': []}), isEmpty);
  });

  test('attendance month', () {
    final m = WorkMonth.fromJson({
      'days_present': 1,
      'attendance': [
        {'date': '2026-12-30', 'checked_in_time': '07:00:00', 'checked_out_time': '09:30:00'}
      ]
    });
    expect(m.days[DateTime(2026, 12, 30)]!.duration, '2h 30m');
  });

  group('check-in', () {
    CheckInController make({(double, double)? at}) =>
        CheckInController(locate: (_) async => at, onDone: (_) {});

    test('the enquiry QR never reaches the server', () async {
      final c = make();
      await c.onScan('https://fitdesk.theapexinnovation.com/e/abc');
      expect(c.problem.value!.message, 'This is the enquiry QR. Scan the check-in QR.');
      expect(sent, isEmpty);
    });

    test('one scan sends one request, with the location', () async {
      onRequest((_) => jsonResponse({'data': {'action': 'checked_in', 'branch': 'Main'}}));
      final c = make(at: (28.6, 77.3));
      await Future.wait([c.onScan('FD1.x'), c.onScan('FD1.x')]);
      expect(sent.length, 1);
      expect(sentBody(), {'qr': 'FD1.x', 'latitude': 28.6, 'longitude': 77.3});
    });

    test('shows why it was refused', () async {
      onRequest((_) => jsonResponse(
          {'success': false, 'message': 'QR is old', 'reason': 'qr_expired'}, 422));
      final c = make(at: (1, 1));
      await c.onScan('FD1.x');
      expect(c.problem.value!.message, 'QR is old');
      expect(c.problem.value!.fix, CheckInFix.scanAgain);
    });
  });

  group('AI plan', () {
    test('a lost answer looks at the list before trying again', () async {
      var lists = 0;
      onRequest((r) {
        if (r.method == 'POST') throw http.ClientException('gone');
        lists++;
        return jsonResponse({
          'data': [
            {'id': 1, 'plan': {'summary': 'old'}},
            if (lists > 2) {'id': 2, 'plan': {'summary': 'new'}},
          ]
        });
      });
      final c = AiPlanCreateController(65);
      expect(await c.create({'type': 'diet'}), isNull);
      expect(sent.where((r) => r.method == 'POST').length, 1, reason: 'no retry by itself');
      expect(c.error.value, contains('not in your list yet'));
      expect((await c.checkList())!.id, 2);
    });

    test('shows the reason from the server', () async {
      onRequest((r) => r.method == 'GET'
          ? jsonResponse({'data': []})
          : jsonResponse({'success': false, 'message': 'Limit reached', 'reason': 'ai_limit'}, 422));
      final c = AiPlanCreateController(65);
      await c.create({});
      expect(c.error.value, 'Limit reached');
      expect(c.mustCheck.value, isFalse);
    });

    testWidgets('an edited plan goes back complete', (tester) async {
      onRequest((_) => jsonResponse({'success': true}));
      await pumpApp(tester, home: AiPlanReviewView(p: draft), height: 1200);
      expect(find.text('AI draft'), findsOneWidget);
      await tester.tap(find.text('Push-ups'));
      await settle(tester);
      await tester.enterText(find.widgetWithText(TextFormField, 'Sets'), '4');
      await tester.tap(find.text('Save'));
      await settle(tester);
      await tester.tap(find.text('Approve with changes'));
      await settle(tester);
      await tester.tap(find.widgetWithText(BusyButton, 'Approve'));
      await settle(tester);
      final body = sentBody();
      expect(sent.single.url.path, '/api/v1/staff/ai-plans/9/approve');
      final plan = asMap(body['plan'])!;
      expect(plan['extra'], 'keep me');
      final e = asMap(asList(asMap(asList(plan['days']).single)!['exercises']).single)!;
      expect(e['sets'], 4);
      expect(e['reps'], '8-12');
      expect(asMap(asList(draft.plan['days']).single)!['exercises'][0]['sets'], 3);
      await closeMessage(tester);
    });

    test('an unchanged plan is not sent back', () async {
      onRequest((_) => jsonResponse({'success': true}));
      await AiPlansController.approve(draft, DateTime(2027), DateTime(2027, 1, 28));
      expect(sentBody(), {'start_date': '2027-01-01', 'end_date': '2027-01-28'});
    });
  });

  testWidgets('member list, attendance and pay show their states', (tester) async {
    onRequest((r) => jsonResponse({'success': false, 'message': 'Down'}, 500));
    await pumpApp(tester, home: const MyMembersView());
    expect(find.text('Down'), findsOneWidget);
    onRequest((r) => jsonResponse({'data': {'members': [member(3, {'phone_number': '+91 98765-43210'})]}}));
    await tester.tap(find.text('Try again'));
    await settle(tester);
    expect(find.text('Member 3'), findsOneWidget);
    await pumpApp(tester, home: const MyAttendanceView());
    expect(find.textContaining('present'), findsOneWidget);
    onRequest((r) => jsonResponse({'data': []}));
    await pumpApp(tester, home: const MyPayView());
    expect(find.text('No pay for this month yet'), findsOneWidget);
  });

  test('phone numbers', () {
    expect(whatsappUri('+91 98765-43210').toString(), 'https://wa.me/919876543210');
    expect(whatsappUri('12345'), isNull);
    expect(callUri('098765 43210').toString(), 'tel:09876543210');
    expect(callUri(null), isNull);
  });

  test('server errors: own messages are shown, framework pages are not', () async {
    onRequest((_) => http.Response('{"message":"SQLSTATE[42]"}', 500));
    await expectLater(Api.get('/x'), throwsA(isA<ApiException>()
        .having((e) => e.message, 'message', isNot(contains('SQL')))));
  });
}
