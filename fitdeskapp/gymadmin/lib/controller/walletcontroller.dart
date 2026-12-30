import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

import 'package:gymadmin/Model/ownermodel.dart';
import 'package:gymadmin/Model/parse_utils.dart';
import 'package:gymadmin/controller/loaders.dart';
import 'package:gymadmin/widgets/api_client.dart';
import 'package:gymadmin/widgets/razorpay_gateway.dart';
import 'package:gymadmin/widgets/screen_kit.dart';
import 'package:gymadmin/widgets/session.dart';

/// The WhatsApp wallet. A paid recharge is stored before it is verified, and
/// verified as often as it takes, so the owner never has to pay twice.
class WalletController extends GetxController {
  WalletController({CheckoutGateway? gateway, void Function(String, String)? notify})
      : _gateway = gateway ?? RazorpayGateway(),
        _notify = notify ?? say;

  final CheckoutGateway _gateway;
  final void Function(String title, String message) _notify;
  final _box = GetStorage();
  // Fixed at the start, so a session that ends mid-payment can't change it.
  final _pendingKey = Session.userKey('walletPayment');

  final wallet = Loader(() async => Wallet.fromJson(dataOf(await Api.get('/gym-owner/wallet'))));
  final statement = PagedLoader<WalletEntry>((page) async => PageOf.parse(
      await Api.get('/gym-owner/wallet/transactions?page=$page'),
      const ['transactions'],
      WalletEntry.fromJson));

  /// True from the tap on Recharge until Razorpay reports back.
  final paying = false.obs;
  final verifying = false.obs;

  /// Paid, but not yet confirmed by the server.
  final pending = Rxn<Map<String, dynamic>>();

  /// The server refused the payment for good; the owner has to ask for help.
  bool get refused => pending.value?['refused'] == true;
  String? _orderId;

  @override
  void onInit() {
    super.onInit();
    pending.value = asMap(_box.read(_pendingKey));
    _gateway.listen(onPaid: onPaid, onFailed: onFailed);
    load();
    if (pending.value != null && !refused) verify(quiet: true);
  }

  @override
  void onClose() {
    _gateway.dispose();
    super.onClose();
  }

  Future<void> load() => Future.wait([wallet.load(), statement.reload()]);

  /// Null when Razorpay opened, otherwise the message to show.
  Future<String?> recharge(int amount) async {
    if (paying.value) return null;
    if (pending.value != null) return 'Your last payment is still being confirmed.';
    paying.value = true;
    final problem = await Api.attempt('Wallet.recharge', () async {
      final body = asMap(await Api.post('/gym-owner/wallet/recharge', {'amount': amount})) ?? {};
      final o = {...body, ...dataOf(body)};
      final key = asText(o['key_id']), order = asText(o['order_id']), paise = asInt(o['amount']);
      if (key == null || order == null || paise == null) {
        throw ApiException('Online payment is not available right now.');
      }
      _orderId = order;
      _gateway.open({
        'key': key,
        'order_id': order,
        'amount': paise,
        'currency': asText(o['currency']) ?? 'INR',
        'name': 'FitDesk',
        'description': 'WhatsApp wallet recharge',
        'prefill': asMap(o['prefill']) ?? {},
      });
    });
    if (problem != null) paying.value = false;
    return problem;
  }

  Future<void> onPaid(String? orderId, String? paymentId, String? signature) async {
    paying.value = false;
    pending.value = {
      'razorpay_order_id': orderId ?? _orderId ?? '',
      'razorpay_payment_id': paymentId ?? '',
      'razorpay_signature': signature ?? '',
    };
    await _box.write(_pendingKey, pending.value);
    await verify();
  }

  void onFailed(bool cancelled) {
    paying.value = false;
    _notify(cancelled ? 'Payment cancelled' : 'Payment not completed',
        cancelled ? 'You can recharge whenever you are ready.' : 'No payment was confirmed.');
  }

  static const safeText = 'Your payment is safe. The balance will update soon.';

  Future<void> verify({bool quiet = false}) async {
    final p = pending.value;
    if (p == null || verifying.value) return;
    verifying.value = true;
    try {
      await Api.post('/gym-owner/wallet/verify', {
        for (final k in ['razorpay_order_id', 'razorpay_payment_id', 'razorpay_signature']) k: p[k],
      });
      await clearPending();
      _notify('Recharge done', 'The money is in your WhatsApp wallet.');
      await load();
    } catch (e) {
      Api.report('Wallet.verify', e);
      if (e is ApiException && !e.isTemporary && e.statusCode != 401) {
        pending.value = {...p, 'refused': true, 'problem': e.message};
        await _box.write(_pendingKey, pending.value);
      }
      if (!quiet) _notify('Payment received', refused ? Api.message(e) : safeText);
    } finally {
      verifying.value = false;
    }
  }

  Future<void> clearPending() async {
    pending.value = null;
    await _box.remove(_pendingKey);
  }
}
