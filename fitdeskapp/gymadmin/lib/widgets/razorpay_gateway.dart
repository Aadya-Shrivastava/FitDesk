import 'package:razorpay_flutter/razorpay_flutter.dart';

/// Opens the payment window. Behind an interface so tests need no phone.
abstract class CheckoutGateway {
  /// Results can also arrive without [open], when Android had closed the app
  /// while the payment window was on top.
  void listen({
    required void Function(String? orderId, String? paymentId, String? signature) onPaid,
    required void Function(bool cancelled) onFailed,
  });
  void open(Map<String, dynamic> options);
  void dispose();
}

class RazorpayGateway implements CheckoutGateway {
  final _razorpay = Razorpay();

  @override
  void listen({
    required void Function(String? orderId, String? paymentId, String? signature) onPaid,
    required void Function(bool cancelled) onFailed,
  }) {
    _razorpay
      ..on(Razorpay.EVENT_PAYMENT_ERROR,
          (PaymentFailureResponse r) => onFailed(r.code == Razorpay.PAYMENT_CANCELLED))
      ..on(Razorpay.EVENT_EXTERNAL_WALLET, (ExternalWalletResponse _) => onFailed(true))
      ..on(Razorpay.EVENT_PAYMENT_SUCCESS,
          (PaymentSuccessResponse r) => onPaid(r.orderId, r.paymentId, r.signature));
  }

  @override
  void open(Map<String, dynamic> options) => _razorpay.open(options);

  @override
  void dispose() => _razorpay.clear();
}
