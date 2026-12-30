import 'package:get/get.dart';
import 'package:gymtrainee/controller/checkincontroller.dart';

class Attendancebinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut(() => CheckInController());
  }
}
