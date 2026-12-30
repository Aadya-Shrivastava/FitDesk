import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:gymadmin/Model/loginmodel.dart';
import 'package:gymadmin/Model/parse_utils.dart';
import 'package:gymadmin/widgets/api_client.dart';
import 'package:gymadmin/widgets/localStorage/PrefConst.dart';
import 'package:gymadmin/widgets/localStorage/localstorage.dart';
import 'package:gymadmin/widgets/push/push_service.dart';
import 'package:gymadmin/widgets/session.dart';

class Loginscreencontroller extends GetxController {
  RxBool isLoading = false.obs;
  RxBool rememberMe = false.obs;

  final TextEditingController userNameController = TextEditingController(); // email
  final TextEditingController userPasswordController = TextEditingController();

  @override
  void onInit() {
    super.onInit();
    _fillRemembered();
  }

  Future<void> _fillRemembered() async {
    final saved = await Session.remembered();
    if (saved == null || userNameController.text.isNotEmpty) return;
    userNameController.text = saved.$1;
    userPasswordController.text = saved.$2;
    rememberMe.value = true;
  }

  void toggleRememberMe(bool value) => rememberMe.value = value;

  Future<void> loginUser() async {
    if (isLoading.value) return;
    final email = userNameController.text.trim();
    final password = userPasswordController.text.trim();
    if (email.isEmpty || password.isEmpty) {
      _error("Error", "Please fill in both fields.");
      return;
    }

    isLoading.value = true;
    try {
      final home = await signIn(email, password);
      Get.offAllNamed(home);
    } catch (e) {
      Api.report('Login', e);
      _error("Login Failed", Api.message(e));
    } finally {
      isLoading.value = false;
    }
  }

  /// Logs in and returns the home screen for this kind of account.
  Future<String> signIn(String email, String password) async {
    final body = await Api.post('/auth/login', {'email': email, 'password': password},
        sessionCall: true);
    final data = dataOf(body);
    final token = asStr(data['token']) ?? '';
    final user = User.fromJson(asMap(data['user']) ?? {});
    if (token.isEmpty) throw ApiException('Please try again.');
    await Session.saveToken(token);

    final mode = AppMode.of(user.type);
    if (mode == null) {
      await Session.logout();
      throw ApiException(user.type?.toLowerCase() == 'trainee'
          ? 'Please use the FitDesk member app.'
          : 'This app is for trainers and gym owners. Ask your gym owner for help.');
    }

    if (rememberMe.value) {
      await Session.remember(email, password);
    } else {
      await Session.forget();
    }
    final pref = PrefManager();
    await pref.writeValue(key: PrefConst.userId, value: '${user.id ?? ''}');
    await pref.writeValue(key: PrefConst.userName, value: user.name ?? '');
    await pref.writeValue(key: PrefConst.userEmail, value: user.email ?? '');
    await pref.writeValue(key: PrefConst.userPhone, value: user.phoneNumber ?? '');
    await pref.writeValue(key: PrefConst.userType, value: user.type ?? '');
    await pref.writeValue(key: PrefConst.userIsActive, value: '${user.isActive ?? ''}');
    await pref.writeValue(key: PrefConst.login, value: true);
    PushService.registerToken();
    return mode.home;
  }

  static void _error(String title, String message) =>
      Get.snackbar(title, message, backgroundColor: Colors.red, colorText: Colors.white);
}
