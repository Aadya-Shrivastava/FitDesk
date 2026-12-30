import 'dart:convert';

import 'package:gymtrainee/Model/json_utils.dart';

/// Answer of POST /payment/initiate. The fields are at the top level.
class PaymentIntent {
  /// "razorpay", "upi" or "none".
  final String type;
  final String message;
  final String keyId;
  final String orderId;
  final int amountPaise;
  final String currency;
  final String name;
  final String description;
  final Map<String, dynamic> prefill;
  final String upiUrl;
  final String? qrSvg; // decoded SVG text, null when missing or unreadable

  PaymentIntent.fromJson(Map<String, dynamic> j)
      : type = (asStr(j['type']) ?? 'none').toLowerCase(),
        message = asStr(j['message']) ?? '',
        keyId = asStr(j['key_id']) ?? '',
        orderId = asStr(j['order_id']) ?? '',
        amountPaise = asInt(j['amount']) ?? 0,
        currency = asStr(j['currency']) ?? 'INR',
        name = asStr(j['name']) ?? 'FitDesk',
        description = asStr(j['description']) ?? '',
        prefill = asMap(j['prefill']) ?? const {},
        upiUrl = asStr(j['upi_url']) ?? '',
        qrSvg = decodeSvg(asStr(j['qr_svg']));

  bool get isRazorpay => type == 'razorpay' && keyId.isNotEmpty && orderId.isNotEmpty;
  bool get isUpi => type == 'upi' && (upiUrl.isNotEmpty || qrSvg != null);

  Map<String, dynamic> get checkoutOptions => {
        'key': keyId,
        'order_id': orderId,
        'amount': amountPaise,
        'currency': currency,
        'name': name,
        'description': description,
        'prefill': prefill,
      };

  /// Accepts plain base64, a data: URI, or SVG text.
  static String? decodeSvg(String? raw) {
    var v = (raw ?? '').trim();
    if (v.isEmpty) return null;
    if (!v.startsWith('<')) {
      if (v.startsWith('data:')) v = v.substring(v.indexOf(',') + 1);
      try {
        v = utf8.decode(base64.decode(base64.normalize(v.replaceAll(RegExp(r'\s'), ''))));
      } on FormatException {
        return null;
      }
    }
    return v.contains('<svg') ? v : null;
  }
}

/// A Razorpay payment the member has made but the server has not confirmed.
class PendingPayment {
  final int feeId;
  final String orderId;
  final String paymentId;
  final String signature;

  /// Set when the server answered "no"; empty while it just wasn't reachable.
  final String problem;

  const PendingPayment(this.feeId, this.orderId, this.paymentId, this.signature,
      {this.problem = ''});

  PendingPayment withProblem(String text) =>
      PendingPayment(feeId, orderId, paymentId, signature, problem: text);

  PendingPayment.fromJson(Map<String, dynamic> j)
      : feeId = asInt(j['fee_id']) ?? 0,
        orderId = asStr(j['razorpay_order_id']) ?? '',
        paymentId = asStr(j['razorpay_payment_id']) ?? '',
        signature = asStr(j['razorpay_signature']) ?? '',
        problem = asStr(j['problem']) ?? '';

  Map<String, dynamic> get verifyBody => {
        'fee_id': feeId,
        'razorpay_order_id': orderId,
        'razorpay_payment_id': paymentId,
        'razorpay_signature': signature,
      };

  Map<String, dynamic> toJson() => {...verifyBody, 'problem': problem};
}
