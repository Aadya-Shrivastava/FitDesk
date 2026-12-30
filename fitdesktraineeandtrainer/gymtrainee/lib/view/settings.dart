import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:gymtrainee/controller/settingscontroller.dart';
import 'package:gymtrainee/theme/app_palette.dart';
import 'package:gymtrainee/widgets/ui_kit.dart';
import 'package:permission_handler/permission_handler.dart';

class SettingsView extends StatelessWidget {
  SettingsView({super.key});

  final SettingsController c = Get.put(SettingsController());

  Future<void> _toggle(bool on) async {
    final problem = await c.setWhatsapp(on);
    if (problem != null) {
      Get.snackbar('Could not save', problem, snackPosition: SnackPosition.BOTTOM);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppPalette.background,
        appBar: simpleAppBar('Settings'),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const SectionHeader('Reminders'),
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Column(
                children: [
                  Obx(() => SwitchListTile(
                        value: c.whatsapp.value,
                        onChanged: c.isSaving.value ? null : _toggle,
                        activeTrackColor: AppPalette.success,
                        title: Text('Get reminders on WhatsApp', style: appText(14)),
                        subtitle: Text(
                            c.isSaving.value ? 'Saving...' : 'Fees and membership reminders',
                            style: appText(12, color: AppPalette.textSecondary)),
                      )),
                  Divider(height: 1, color: AppPalette.border),
                  ListTile(
                    title: Text('Phone notifications', style: appText(14)),
                    subtitle: Text('Turn them on or off in your phone settings',
                        style: appText(12, color: AppPalette.textSecondary)),
                    trailing: Icon(Icons.open_in_new_rounded,
                        size: 18, color: AppPalette.textSecondary),
                    onTap: openAppSettings,
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}
