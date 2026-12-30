import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:gymtrainee/widgets/api_client.dart';
import 'package:gymtrainee/widgets/session.dart';

class SettingsController extends GetxController {
  final _key = Session.memberKey('whatsapp');

  // The server cannot tell the current value, so the last choice made on this
  // phone is shown. Reminders are on until the member turns them off.
  late final RxBool whatsapp = (GetStorage().read(_key) != false).obs;
  final isSaving = false.obs;

  /// Null when saved, otherwise the message to show.
  Future<String?> setWhatsapp(bool on) async {
    if (isSaving.value) return null;
    isSaving.value = true;
    final before = whatsapp.value;
    whatsapp.value = on;
    try {
      await Api.post('/trainee/whatsapp', {'opt_in': on});
      await GetStorage().write(_key, on);
      return null;
    } catch (e) {
      Api.report('Settings.setWhatsapp', e);
      whatsapp.value = before;
      return Api.message(e);
    } finally {
      isSaving.value = false;
    }
  }
}
