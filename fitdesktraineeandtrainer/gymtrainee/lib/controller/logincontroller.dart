import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:gymtrainee/Model/loginmodel.dart';
import 'package:gymtrainee/widgets/localStorage/PrefConst.dart';
import 'package:gymtrainee/Model/json_utils.dart';
import 'package:gymtrainee/widgets/api_client.dart';
import 'package:gymtrainee/widgets/push/push_service.dart';
import 'package:gymtrainee/widgets/routes/page_constants.dart';
import 'package:gymtrainee/widgets/session.dart';

class Loginscreencontroller extends GetxController {
  final box = GetStorage();

  RxBool isLoading = false.obs;
  RxBool rememberMe = false.obs;

  final TextEditingController userNameController = TextEditingController(); // email
  final TextEditingController userPasswordController = TextEditingController();

  Future<void> loginUser() async {
    final String username = userNameController.text.trim();
    final String password = userPasswordController.text;
    if (username.isEmpty || password.isEmpty) {
      Get.snackbar("Missing details", "Please enter your email and password.");
      return;
    }

    isLoading.value = true;
    try {
      final decoded = await Api.post(
          '/auth/login', {'email': username, 'password': password},
          sessionCall: true);
      final loginData = loginmodel.fromJson(asMap(decoded) ?? {});
      final token = loginData.data?.token ?? '';
      if (token.isEmpty) {
        Get.snackbar("Login failed", loginData.message ?? "Please try again.");
        return;
      }
      await Session.saveToken(token);

      // This app is for members only; every other role has its own app.
      if (loginData.data?.user?.type?.toLowerCase() != 'trainee') {
        await Session.logout();
        Get.snackbar("Wrong app", "Please use the FitDesk trainer app.");
        return;
      }

      // Save the user details in local storage
      box.write(PrefConst.userName, loginData.data?.user?.name);
      box.write(PrefConst.userEmail, loginData.data?.user?.email);
      box.write(PrefConst.userPhone, loginData.data?.user?.phoneNumber);
      box.write(PrefConst.userId, loginData.data?.user?.profile);
      box.write(PrefConst.userIsActive, true);
      // Trainee details (fitness goal, membership dates...) come nested
      // under data.user.trainee or data.trainee; keep the raw maps so the
      // profile/dashboard can show them without another API call.
      final rawData = asMap(asMap(decoded)?['data']) ?? {};
      final rawUser = asMap(rawData['user']) ?? {};
      final rawTrainee =
          asMap(rawUser['trainee']) ?? asMap(rawData['trainee']) ?? {};
      box.write(PrefConst.userJson, rawUser);
      box.write(PrefConst.traineeJson, rawTrainee);
      box.write(PrefConst.userType,
          asStr(rawTrainee['fitness_goal']) ?? loginData.data?.user?.trainee?.fitnessGoal);
      box.write(PrefConst.login, true);

      PushService.registerToken();

      // Navigate to the dashboard or desired screen
      Get.offNamed(RouteName.dashboard);
    } catch (e) {
      Get.snackbar("Login failed", Api.message(e));
      Api.report('Login.loginUser', e); // DEBUG-LOG
    } finally {
      isLoading.value = false;
    }
  }
}
