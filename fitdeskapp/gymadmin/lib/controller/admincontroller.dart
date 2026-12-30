import 'package:get/get.dart';

import 'package:gymadmin/Model/adminmodel.dart';
import 'package:gymadmin/Model/ownermodel.dart';
import 'package:gymadmin/Model/parse_utils.dart';
import 'package:gymadmin/controller/loaders.dart';
import 'package:gymadmin/widgets/api_client.dart';

/// The WhatsApp wallets of all gyms. Lives as long as the admin home.
class AdminGymsController extends GetxController {
  final gyms = Loader(() async => GymWallet.sorted(Api.findList(
      await Api.get('/admin/whatsapp/gyms'), const ['gyms']).map(GymWallet.fromJson)));

  @override
  void onInit() {
    super.onInit();
    gyms.load();
  }

  GymWallet? byId(int id) => gyms.data.value?.firstWhereOrNull((g) => g.id == id);

  // The actions return null when done, otherwise the message to show.

  Future<String?> toggle(int id, bool on) =>
      _run('toggle', '/admin/whatsapp/gyms/$id/toggle', {'enabled': on});

  Future<String?> adjust(int id, num amount, String note) =>
      _run('adjust', '/admin/whatsapp/gyms/$id/adjust', {'amount': amount, 'note': note});

  Future<String?> _run(String what, String path, Map<String, dynamic> body) async {
    final problem = await Api.attempt('Gyms.$what', () => Api.post(path, body));
    if (problem == null) await gyms.load();
    return problem;
  }
}

PagedLoader<WalletEntry> gymStatement(int id) => PagedLoader((page) async => PageOf.parse(
    await Api.get('/admin/whatsapp/gyms/$id/transactions?page=$page'),
    const ['transactions'],
    WalletEntry.fromJson));

class WhatsappSettingsController extends GetxController {
  final settings = Loader(
      () async => WhatsappSettings.fromJson(dataOf(await Api.get('/admin/whatsapp/settings'))));

  /// [token] stays out of the request when it was not typed in again.
  Future<String?> save(
          {required String phoneNumberId,
          required String token,
          required String language,
          required double price,
          required double minRecharge}) async {
    final problem = await Api.attempt('Whatsapp.save', () => Api.post('/admin/whatsapp/settings', {
          'phone_number_id': phoneNumberId,
          if (token.isNotEmpty) 'access_token': token,
          'language': language,
          'price_per_message': price,
          'min_recharge': minRecharge,
        }));
    if (problem == null) await settings.load();
    return problem;
  }

  Future<String?> test(String phone) => Api.attempt(
      'Whatsapp.test', () => Api.post('/admin/whatsapp/test', {'phone': phone}));
}
