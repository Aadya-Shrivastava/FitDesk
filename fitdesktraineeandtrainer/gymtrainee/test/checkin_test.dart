import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_storage/get_storage.dart';
import 'package:gymtrainee/Model/checkinmodel.dart';
import 'package:gymtrainee/controller/checkincontroller.dart';
import 'package:gymtrainee/view/checkin_result.dart';

import 'helpers.dart';

Map<String, dynamic> answer({String action = 'checked_in', dynamic fee}) => {
      'success': true,
      'message': 'OK',
      'data': {
        'action': action,
        'branch': {'id': 1, 'name': 'Indirapuram'},
        'attendance': {
          'id': 9,
          'date': '2026-12-30',
          'checked_in_time': '07:05:00',
          'checked_out_time': action == 'checked_out' ? '08:30:00' : null,
        },
        'membership': {'status': 'active', 'plan': null, 'expiry_date': null},
        'fee_pending': fee,
      }
    };

void main() {
  setUp(setUpApp);

  late List<LocateMode> asked;
  late List<CheckInResult> done;
  CheckInController make({(double, double)? silent, (double, double)? afterAsking}) {
    asked = [];
    done = [];
    return CheckInController(
      locate: (mode) async {
        asked.add(mode);
        return mode == LocateMode.silent ? silent : afterAsking;
      },
      onDone: done.add,
    );
  }

  test('the enquiry QR and foreign codes never reach the API', () async {
    final c = make();
    await c.onScan('https://fitdesk.theapexinnovation.com/enquiry/1');
    expect(c.problem.value!.message, 'This is the enquiry QR. Scan the check-in QR.');
    c.scanAgain();
    await c.onScan('hello');
    expect(c.problem.value!.fix, CheckInFix.scanAgain);
    expect(sent, isEmpty);
  });

  test('repeated frames send one request', () async {
    onRequest((_) => jsonResponse(answer()));
    final c = make(silent: (28.66, 77.37));
    await Future.wait([c.onScan('FD1.abc'), c.onScan('FD1.abc'), c.onScan('FD1.abc')]);
    await c.onScan('FD1.abc');
    expect(sent.length, 1);
    expect(sentBody(), {'qr': 'FD1.abc', 'latitude': 28.66, 'longitude': 77.37});
    expect(done.single.isIn, isTrue);
    expect(GetStorage().read('checkedInTime'), '07:05:00');
  });

  test('without permission it sends no location and does not ask', () async {
    onRequest((_) => jsonResponse(answer()));
    final c = make();
    await c.onScan('FD1.abc');
    expect(sentBody(), {'qr': 'FD1.abc'});
    expect(asked, [LocateMode.silent]);
  });

  test('asks for location only when the server requires it, then resends', () async {
    onRequest((r) => sent.length == 1
        ? jsonResponse(
            {'success': false, 'message': 'Location needed', 'reason': 'location_required'}, 422)
        : jsonResponse(answer()));
    final c = make(afterAsking: (1.0, 2.0));
    await c.onScan('FD1.abc');
    expect(asked, [LocateMode.silent, LocateMode.ask]);
    expect(sentBody(1)['latitude'], 1.0);
    expect(done.length, 1);
  });

  test('refused location shows how to allow it', () async {
    onRequest((_) => jsonResponse(
        {'success': false, 'message': 'Turn on location', 'reason': 'location_required'}, 422));
    final c = make();
    await c.onScan('FD1.abc');
    expect(c.problem.value!.fix, CheckInFix.allowLocation);
    expect(c.problem.value!.message, 'Turn on location');
    expect(sent.length, 1);
  });

  test('every documented reason has a next step and shows the server message', () async {
    const fixes = {
      'invalid_qr': CheckInFix.scanAgain,
      'qr_expired': CheckInFix.scanAgain,
      'too_far': CheckInFix.retry,
      'membership_expired': CheckInFix.renew,
      'membership_none': CheckInFix.renew,
      'membership_frozen': CheckInFix.none,
      'branch_location_missing': CheckInFix.none,
    };
    for (final e in fixes.entries) {
      onRequest((_) =>
          jsonResponse({'success': false, 'message': 'msg ${e.key}', 'reason': e.key}, 422));
      final c = make(silent: (1, 2));
      await c.onScan('FD1.x');
      expect(c.problem.value!.fix, e.value, reason: e.key);
      expect(c.problem.value!.message, 'msg ${e.key}');
      expect(c.sending.value, isFalse);
    }
  });

  test('fee_pending in any shape', () {
    CheckInResult parse(dynamic fee) => CheckInResult.fromJson(answer(fee: fee));
    for (final none in [null, false, 0, '0.00', [], {}, {'balance_amount': '0.00'}]) {
      expect(parse(none).feePending, isFalse, reason: '$none');
    }
    expect(parse(true).feePending, isTrue);
    expect(parse(true).feeAmount, isNull);
    expect(parse('1000.00').feeAmount, 1000);
    expect(parse({'id': 5, 'balance_amount': '750.00'}).feeAmount, 750);
  });

  testWidgets('result page shows time, branch, membership and Pay', (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: CheckInResultView(
            r: CheckInResult.fromJson(answer(action: 'checked_out', fee: '1000.00')))));
    await settleFonts(tester);
    for (final t in ['Checked out', '08:30 AM', 'Indirapuram', 'Lifetime', 'Fee pending', '₹1,000', 'Pay']) {
      expect(find.text(t), findsOneWidget, reason: t);
    }
  });
}
