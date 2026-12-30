import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

import 'package:gymtrainee/Model/extramodels.dart';
import 'package:gymtrainee/Model/json_utils.dart';
import 'package:gymtrainee/Model/paymentmodel.dart';
import 'package:gymtrainee/controller/feescontroller.dart';
import 'package:gymtrainee/controller/membershipcontroller.dart';
import 'package:gymtrainee/widgets/api_client.dart';
import 'package:gymtrainee/widgets/razorpay_gateway.dart';
import 'package:gymtrainee/widgets/routes/page_constants.dart';
import 'package:gymtrainee/widgets/session.dart';

/// Paying a fee. A fee is paid only when the server says so: Razorpay's own
/// success is stored first and then verified, as often as it takes.
class PaymentController extends GetxController {
  PaymentController(
      {CheckoutGateway? gateway,
      void Function(String title, String message)? notify,
      void Function(FeeItem fee, PaymentIntent intent)? openUpi})
      : _gateway = gateway ?? RazorpayGateway(),
        _notify = notify ?? _snack,
        _openUpi = openUpi ?? _upiScreen;

  final CheckoutGateway _gateway;
  final void Function(String title, String message) _notify;
  final void Function(FeeItem fee, PaymentIntent intent) _openUpi;
  final FeesController _fees = Get.find<FeesController>();

  // Fixed at login, so a session that ends mid-payment can't change the key.
  final _pendingKey = Session.memberKey('pendingPayments');
  final _upiKey = Session.memberKey('upiSent');
  final _openKey = Session.memberKey('openCheckout');
  final _box = GetStorage();

  /// Fee whose payment is being started or is open in Razorpay.
  final busyFee = RxnInt();
  final verifying = <int>{}.obs;
  final pending = <int, PendingPayment>{}.obs;

  /// Fee id -> UPI reference sent to the gym.
  final upiSent = <int, String>{}.obs;

  @override
  void onInit() {
    super.onInit();
    for (final m in asList(_box.read(_pendingKey)).map(asMap).nonNulls) {
      final p = PendingPayment.fromJson(m);
      pending[p.feeId] = p;
    }
    (asMap(_box.read(_upiKey)) ?? {}).forEach((k, v) {
      final id = int.tryParse(k);
      if (id != null) upiSent[id] = v.toString();
    });
    _gateway.listen(onPaid: onPaid, onFailed: onFailed);
    ever(_fees.fees, (_) => _dropSettled());
    retryPending();
  }

  @override
  void onClose() {
    _gateway.dispose();
    super.onClose();
  }

  Future<void> pay(FeeItem fee) async {
    final id = fee.id;
    // An unconfirmed payment must be confirmed, never paid a second time.
    if (id == null || busyFee.value != null || pending.containsKey(id)) return;
    busyFee.value = id;
    var opened = false;
    try {
      if (asInt(asMap(_box.read(_openKey))?['fee_id']) == id) {
        // The last checkout for this fee never reported back; it may have
        // gone through, so look before asking for money again.
        await _fees.fetchFees();
        if (_fees.error.value.isNotEmpty) {
          _notify('Could not start payment', _fees.error.value);
          return;
        }
        if (_fees.fees.any((f) => f.id == id && f.isPaid)) {
          await _box.remove(_openKey);
          _notify('Already paid', 'This fee has been paid.');
          return;
        }
      }
      final body = await Api.post('/payment/initiate', {'fee_id': id});
      final intent = PaymentIntent.fromJson(asMap(body) ?? {});
      if (intent.isRazorpay) {
        await _box.write(_openKey, {'fee_id': id, 'order_id': intent.orderId});
        _gateway.open(intent.checkoutOptions);
        opened = true;
      } else if (intent.isUpi) {
        _openUpi(fee, intent);
      } else {
        _notify('Online payment', intent.message.isEmpty || intent.message == 'OK'
            ? 'Online payment is not available. Please pay at your gym.'
            : intent.message);
      }
    } catch (e) {
      Api.report('Payment.pay', e);
      _notify('Could not start payment', Api.message(e));
    } finally {
      // With Razorpay open the button stays busy until it reports back.
      if (!opened) busyFee.value = null;
    }
  }

  @visibleForTesting
  Future<void> onPaid(String? orderId, String? paymentId, String? signature) async {
    final open = asMap(_box.read(_openKey));
    final feeId = busyFee.value ?? asInt(open?['fee_id']);
    busyFee.value = null;
    if (feeId == null || paymentId == null) {
      _notify('Payment received',
          'We could not match it to a fee. Show this to your gym: ${paymentId ?? '-'}');
      return;
    }
    // Saved before anything else: from here on the money may have moved.
    pending[feeId] = PendingPayment(
        feeId, orderId ?? asStr(open?['order_id']) ?? '', paymentId, signature ?? '');
    await _savePending();
    await _box.remove(_openKey);
    await verify(feeId);
  }

  @visibleForTesting
  Future<void> onFailed(bool cancelled) async {
    busyFee.value = null;
    await _box.remove(_openKey);
    _notify(cancelled ? 'Payment cancelled' : 'Payment not completed',
        cancelled ? 'You can pay whenever you are ready.' : 'No payment was confirmed. Please try again.');
  }

  /// Asks the server to confirm a payment. [quiet] is for automatic retries.
  Future<void> verify(int feeId, {bool quiet = false}) async {
    final p = pending[feeId];
    if (p == null || !verifying.add(feeId)) return;
    try {
      final body = await Api.post('/payment/razorpay/verify', p.verifyBody);
      if (asBool(asMap(body)?['success']) != true) {
        throw ApiException('The payment is not confirmed yet.');
      }
      pending.remove(feeId);
      await _savePending();
      _notify('Payment confirmed', 'Thank you. Your fee is paid.');
      await _reload();
    } catch (e) {
      Api.report('Payment.verify', e);
      final refused = e is ApiException && !e.isTemporary && e.statusCode != 401;
      if (refused) {
        pending[feeId] = p.withProblem(e.message);
        await _savePending();
      }
      if (!quiet) {
        _notify(
            refused ? 'Payment not confirmed' : 'Payment received',
            refused
                ? '${e.message} Do not pay again; show the payment ID to your gym.'
                : 'We could not confirm it yet and will try again. Do not pay again.');
      }
    } finally {
      verifying.remove(feeId);
    }
  }

  Future<void> retryPending() =>
      Future.wait([for (final id in pending.keys.toList()) verify(id, quiet: true)]);

  /// Null when sent, otherwise the message to show.
  Future<String?> confirmUpi(int feeId, String reference) async {
    try {
      await Api.post(
          '/payment/upi/confirm', {'fee_id': feeId, 'transaction_id': reference});
      upiSent[feeId] = reference;
      await _saveUpi();
      _fees.fetchFees();
      return null;
    } catch (e) {
      Api.report('Payment.confirmUpi', e);
      return Api.message(e);
    }
  }

  Future<void> _reload() => Future.wait([
        _fees.fetchFees(),
        if (Get.isRegistered<MembershipController>())
          Get.find<MembershipController>().fetchMembership(),
      ]);

  /// Forgets notes about fees the server now lists as paid.
  void _dropSettled() {
    final paid = _fees.fees.where((f) => f.isPaid).map((f) => f.id).toSet();
    if (pending.keys.any(paid.contains)) {
      pending.removeWhere((id, _) => paid.contains(id));
      _savePending();
    }
    if (upiSent.keys.any(paid.contains)) {
      upiSent.removeWhere((id, _) => paid.contains(id));
      _saveUpi();
    }
  }

  Future<void> _savePending() =>
      _box.write(_pendingKey, pending.values.map((p) => p.toJson()).toList());

  Future<void> _saveUpi() =>
      _box.write(_upiKey, {for (final e in upiSent.entries) '${e.key}': e.value});

  static void _snack(String title, String message) => Get.snackbar(title, message,
      snackPosition: SnackPosition.BOTTOM, duration: const Duration(seconds: 5));

  static void _upiScreen(FeeItem fee, PaymentIntent intent) =>
      Get.toNamed(RouteName.upiPayment, arguments: (fee, intent));
}
