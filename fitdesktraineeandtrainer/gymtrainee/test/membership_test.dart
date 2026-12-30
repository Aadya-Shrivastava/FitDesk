import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtrainee/Model/membershipmodel.dart';
import 'package:gymtrainee/controller/membershipcontroller.dart';
import 'package:gymtrainee/view/membership.dart';
import 'package:intl/intl.dart';

import 'helpers.dart';

String day(int offset) {
  final n = DateTime.now();
  return DateFormat('yyyy-MM-dd').format(DateTime(n.year, n.month, n.day + offset));
}

MembershipInfo info(String status, {int? ends, dynamic plan}) => MembershipInfo.fromJson({
      'status': status,
      'plan': plan,
      'start_date': day(-30),
      'expiry_date': ends == null ? null : day(ends),
      'freezes': [],
      'history': [],
    });

void main() {
  setUp(setUpApp);

  test('days left and Renew', () {
    final active = info('active', ends: 20);
    expect((active.summary, active.canRenew), ('20 days left', false));
    expect((info('active', ends: 7).endsSoon, info('active', ends: 8).endsSoon), (true, false));
    expect(info('active', ends: 0).summary, 'Expires today');
    expect(info('active', ends: 0).canRenew, isTrue);
    final expired = info('expired', ends: -3);
    expect((expired.summary, expired.canRenew), ('Expired 3 days ago', true));
  });

  test('lifetime, frozen, none and a null plan', () {
    final life = info('active');
    expect((life.summary, life.canRenew, life.daysLeft, life.planTitle),
        ('Lifetime', false, null, null));
    expect((info('frozen', ends: 3).summary, info('frozen', ends: 3).canRenew), ('Frozen', false));
    final none = MembershipInfo.fromJson({'status': 'none', 'freezes': [], 'history': []});
    expect((none.summary, none.isLifetime, none.canRenew), ('No membership', false, false));
  });

  test('reads the documented answer', () async {
    onRequest((_) => jsonResponse({
          'success': true,
          'data': {
            'member_id': 65,
            'status': 'active',
            'plan': {'id': 17, 'title': 'Gold', 'package': 'quarterly'},
            'start_date': '2026-10-18',
            'expiry_date': '2027-01-18',
            'freezes': [
              {'start_date': '2026-11-01', 'end_date': '2026-11-05', 'reason': 'Travel'}
            ],
            'history': [],
          }
        }));
    final c = MembershipController();
    await c.fetchMembership();
    final m = c.info.value!;
    expect((m.planTitle, m.package, m.freezes.single.note), ('Gold', 'quarterly', 'Travel'));
  });

  test('a failure keeps a message for the retry screen', () async {
    onRequest((_) => jsonResponse({'message': 'x'}, 500));
    final c = MembershipController();
    await c.fetchMembership();
    expect(c.info.value, isNull);
    expect(c.error.value, contains('Server error'));
    expect(c.isLoading.value, isFalse);
  });

  testWidgets('card offers Renew only when needed', (tester) async {
    Future<void> show(MembershipInfo m) async {
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: MembershipCard(m: m))));
      await settleFonts(tester);
    }

    await show(info('active', ends: 20, plan: {'title': 'Gold', 'package': 'quarterly'}));
    expect(find.text('20 days left'), findsOneWidget);
    expect(find.text('Renew'), findsNothing);
    await show(info('expired', ends: -1));
    expect(find.text('Renew'), findsOneWidget);
  });
}
