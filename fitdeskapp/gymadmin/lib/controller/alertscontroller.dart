import 'package:get/get.dart';

import 'package:gymadmin/Model/alertmodel.dart';
import 'package:gymadmin/Model/parse_utils.dart';
import 'package:gymadmin/controller/loaders.dart';
import 'package:gymadmin/widgets/api_client.dart';
import 'package:gymadmin/widgets/session.dart';

/// The bell on every home screen and the alert list behind it.
class AlertsController extends GetxController {
  // A super admin has separate alerts; the staff ones refuse that account.
  final _base = Session.mode == AppMode.admin ? '/admin/alerts' : '/staff/alerts';

  late final list = Loader(() async => AlertList.fromJson(dataOf(await Api.get(_base))));

  int get unread => list.data.value?.unread ?? 0;

  @override
  void onInit() {
    super.onInit();
    list.load();
  }

  /// Null when done, otherwise the message to show.
  Future<String?> readAll() => Api.attempt('Alerts.readAll', () async {
        await Api.post('$_base/read-all', {});
        await list.load();
      });

  static void refreshIfOpen() {
    if (Get.isRegistered<AlertsController>()) Get.find<AlertsController>().list.load();
  }
}
