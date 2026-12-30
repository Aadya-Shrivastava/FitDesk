import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:gymadmin/widgets/routes/page_constants.dart';
import 'package:gymadmin/widgets/session.dart';

/// Asks first, then ends the session and opens login.
void confirmLogout() {
  final busy = false.obs;
  Get.dialog(
    Obx(() => PopScope(
          canPop: !busy.value,
          child: AlertDialog(
            title: const Text('Logout Confirmation'),
            content: const Text('Are you sure you want to log out?'),
            actions: [
              TextButton(
                onPressed: busy.value ? null : () => Get.back(),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
                onPressed: busy.value
                    ? null
                    : () async {
                        busy.value = true;
                        await Session.logout();
                        Get.offAllNamed(RouteName.signin);
                      },
                child: Text(busy.value ? 'Logging out...' : 'Logout'),
              ),
            ],
          ),
        )),
    barrierDismissible: false,
  );
}
