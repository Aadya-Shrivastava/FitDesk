import 'package:get/get.dart';
import 'package:gymadmin/widgets/routes/page_constants.dart';
import 'package:gymadmin/widgets/session.dart';

class Splashscreencontroller extends GetxController {

  @override
  void onInit() {
    super.onInit();
    _navigate();
  }

  Future<void> _navigate() async {
    // ⏳ Splash delay
    await Future.delayed(const Duration(seconds: 3));

    // Each kind of account has its own home screen.
    Get.offNamed(Session.mode?.home ?? RouteName.signin);
  }
}
