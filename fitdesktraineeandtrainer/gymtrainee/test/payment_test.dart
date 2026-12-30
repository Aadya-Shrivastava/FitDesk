import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:gymtrainee/Model/extramodels.dart';
import 'package:gymtrainee/Model/paymentmodel.dart';
import 'package:gymtrainee/controller/feescontroller.dart';
import 'package:gymtrainee/controller/paymentcontroller.dart';
import 'package:gymtrainee/view/fees.dart';
import 'package:gymtrainee/widgets/fee_receipt.dart';
import 'package:gymtrainee/widgets/razorpay_gateway.dart';
import 'package:http/http.dart' as http;

import 'helpers.dart';

class FakeGateway implements CheckoutGateway {
  final opened = <Map<String, dynamic>>[];
  @override
  void listen({required onPaid, required onFailed}) {}
  @override
  void open(Map<String, dynamic> options) => opened.add(options);
  @override
  void dispose() {}
}

Map<String, dynamic> fee({String status = 'pending', String paid = '0.00', String type = 'monthly'}) => {
      'id': 58,
      'invoice_number': 'INV-58',
      'duration_type': type,
      'amount': '1000.00',
      'paid_amount': paid,
      'balance_amount': (1000 - double.parse(paid)).toStringAsFixed(2),
      'status': status,
      'due_date': '2027-01-30',
      'paid_date': null,
    };

const razorpay = {
  'success': true,
  'type': 'razorpay',
  'key_id': 'rzp_test',
  'order_id': 'order_1',
  'amount': 100000,
  'currency': 'INR',
  'name': 'Gym',
  'description': 'Fee',
  'prefill': [],
};

void main() {
  late FakeGateway gateway;
  late List<String> notes;
  late List<PaymentIntent> upi;
  late FeesController fees;

  setUp(() async {
    await setUpApp();
    gateway = FakeGateway();
    notes = [];
    upi = [];
    onRequest((_) => jsonResponse({'success': true, 'data': {'fees': []}}));
    fees = Get.put(FeesController());
    await pumpEventQueue();
    sent.clear();
  });
  tearDown(Get.reset);

  PaymentController make() => PaymentController(
      gateway: gateway, notify: (t, m) => notes.add('$t|$m'), openUpi: (_, i) => upi.add(i))
    ..onInit();

  /// Answers by the last part of the path.
  void serve(Map<String, http.Response Function()> routes) => onRequest((r) {
        final hit = routes.entries.where((e) => r.url.path.endsWith(e.key));
        if (hit.isEmpty) throw StateError('Unexpected ${r.url}');
        return hit.first.value();
      });

  http.Response feeList(Map<String, dynamic> f) => jsonResponse({
        'success': true,
        'data': {
          'fees': [f],
          'summary': {'total': '1000.00', 'paid': 0, 'pending': '1000.00', 'overdue': 0}
        }
      });

  final item = FeeItem.fromJson(fee());

  test('amounts as strings, partial is not paid, and the due date label', () {
    expect((item.amount, item.balanceAmount, item.canPay), (1000.0, 1000.0, true));
    final part = FeeItem.fromJson(fee(status: 'partially_paid', paid: '400.00'));
    expect((part.isPaid, part.isPartial, part.canPay), (false, true, true));
    expect(FeeItem.fromJson(fee(status: 'paid', paid: '1000.00')).canPay, isFalse);
    expect(item.dueLabel, 'Covers until');
    expect(FeeItem.fromJson(fee(type: 'one_time')).dueLabel, 'Due by');
  });

  test('razorpay: opens checkout, verifies, then reloads fees', () async {
    serve({
      '/payment/initiate': () => jsonResponse(razorpay),
      '/payment/razorpay/verify': () => jsonResponse({'success': true}),
      '/trainee/fees': () => feeList(fee(status: 'paid', paid: '1000.00')),
    });
    final c = make();
    await c.pay(item);
    expect(sentBody(), {'fee_id': 58});
    expect(gateway.opened.single['key'], 'rzp_test');
    expect(gateway.opened.single['amount'], 100000);
    expect(gateway.opened.single['prefill'], isEmpty);
    expect(c.busyFee.value, 58);

    await c.pay(item); // second tap while the window is open
    expect(gateway.opened.length, 1);

    await c.onPaid('order_1', 'pay_1', 'sig_1');
    expect(sentBody(1), {
      'fee_id': 58,
      'razorpay_order_id': 'order_1',
      'razorpay_payment_id': 'pay_1',
      'razorpay_signature': 'sig_1',
    });
    expect(c.pending, isEmpty);
    expect(notes.single, startsWith('Payment confirmed'));
    expect(fees.fees.single.isPaid, isTrue);
  });

  test('verify without network keeps the values, blocks paying again, retries on restart',
      () async {
    serve({
      '/payment/initiate': () => jsonResponse(razorpay),
      '/payment/razorpay/verify': () => throw const SocketException('offline'),
    });
    final c = make();
    await c.pay(item);
    await c.onPaid('order_1', 'pay_1', 'sig_1');
    expect(c.pending[58]!.paymentId, 'pay_1');
    expect(notes.single, contains('Do not pay again'));
    await c.pay(item);
    expect(gateway.opened.length, 1);

    // The app is started again, now online.
    sent.clear();
    serve({
      '/payment/razorpay/verify': () => jsonResponse({'success': true}),
      '/trainee/fees': () => feeList(fee(status: 'paid', paid: '1000.00')),
    });
    final again = make();
    await pumpEventQueue();
    expect(sentBody()['razorpay_signature'], 'sig_1');
    expect(again.pending, isEmpty);
  });

  test('a refused verification still never offers to pay again', () async {
    serve({
      '/payment/initiate': () => jsonResponse(razorpay),
      '/payment/razorpay/verify': () =>
          jsonResponse({'success': false, 'message': 'Signature mismatch.'}, 422),
    });
    final c = make();
    await c.pay(item);
    await c.onPaid('order_1', 'pay_1', 'bad');
    expect(c.pending[58]!.problem, 'Signature mismatch.');
    expect(notes.single, contains('Signature mismatch.'));
  });

  test('a lost checkout result is checked before money is asked for again', () async {
    serve({
      '/payment/initiate': () => jsonResponse(razorpay),
      '/trainee/fees': () => feeList(fee(status: 'paid', paid: '1000.00')),
    });
    await make().pay(item);
    final restarted = make();
    await restarted.pay(item);
    expect(gateway.opened.length, 1);
    expect(notes.single, startsWith('Already paid'));
  });

  test('cancelling frees the button', () async {
    serve({'/payment/initiate': () => jsonResponse(razorpay)});
    final c = make();
    await c.pay(item);
    await c.onFailed(true);
    expect(c.busyFee.value, isNull);
    expect(c.pending, isEmpty);
  });

  test('type none (400) shows the message', () async {
    serve({
      '/payment/initiate': () => jsonResponse(
          {'success': false, 'type': 'none', 'message': 'Pay at the front desk.'}, 400)
    });
    final c = make();
    await c.pay(item);
    expect(notes.single, contains('Pay at the front desk.'));
    expect(c.busyFee.value, isNull);
  });

  test('upi: QR is decoded and the reference is sent, not shown as paid', () async {
    const svg = '<svg xmlns="http://www.w3.org/2000/svg"></svg>';
    final encoded = base64.encode(utf8.encode(svg));
    serve({
      '/payment/initiate': () => jsonResponse(
          {'success': true, 'type': 'upi', 'qr_svg': encoded, 'upi_url': 'upi://pay?pa=x'}),
      '/payment/upi/confirm': () => jsonResponse({'success': true}),
      '/trainee/fees': () => feeList(fee()),
    });
    final c = make();
    await c.pay(item);
    expect((upi.single.qrSvg, c.busyFee.value), (svg, null));
    expect(PaymentIntent.decodeSvg('data:image/svg+xml;base64,$encoded'), svg);
    expect(PaymentIntent.decodeSvg('%%%'), isNull);

    expect(await c.confirmUpi(58, '412345678901'), isNull);
    expect(sentBody(1), {'fee_id': 58, 'transaction_id': '412345678901'});
    expect(c.upiSent[58], '412345678901');
    await pumpEventQueue();
    expect(fees.fees.single.isPaid, isFalse);
  });

  test('only a real PDF is opened as a receipt', () {
    expect(FeeReceipt.isPdf(utf8.encode('%PDF-1.7')), isTrue);
    expect(FeeReceipt.isPdf(utf8.encode('{"success":false}')), isFalse);
  });

  testWidgets('fees screen: Pay for a due fee, a note for an unconfirmed payment',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.reset);
    serve({'/trainee/fees': () => feeList(fee())});
    final c = Get.put(PaymentController(
        gateway: gateway, notify: (t, m) => notes.add(m), openUpi: (_, i) => upi.add(i)));
    await tester.pumpWidget(const GetMaterialApp(home: FeesView()));
    await settleFonts(tester);
    await settleFonts(tester);
    expect(find.text('Pay ₹1,000'), findsOneWidget);
    expect(find.text('Covers until 30 Jan 2027'), findsOneWidget);

    c.pending[58] = const PendingPayment(58, 'o', 'pay_9', 's');
    await tester.pump();
    expect(find.text('Pay ₹1,000'), findsNothing);
    expect(find.textContaining('Do not pay again'), findsOneWidget);
    expect(find.text('Payment ID: pay_9'), findsOneWidget);
  });
}
