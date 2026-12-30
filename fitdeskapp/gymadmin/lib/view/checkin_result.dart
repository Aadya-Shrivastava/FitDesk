import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:gymadmin/Model/checkinmodel.dart';
import 'package:gymadmin/theme/app_palette.dart';
import 'package:gymadmin/widgets/ui_kit.dart';

class CheckInResultView extends StatelessWidget {
  final CheckInResult r;
  const CheckInResultView({super.key, required this.r});

  @override
  Widget build(BuildContext context) {
    final (title, icon, color) = r.isIn
        ? ('Checked in', Icons.login_rounded, AppPalette.success)
        : r.isOut
            ? ('Checked out', Icons.logout_rounded, AppPalette.success)
            : ('Already recorded', Icons.info_outline_rounded, AppPalette.warning);
    return Scaffold(
      backgroundColor: AppPalette.background,
      appBar: simpleAppBar('Check-in'),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const SizedBox(height: 12),
            Center(child: IconBadge(icon, color: color, size: 88)),
            const SizedBox(height: 18),
            Text(title, textAlign: TextAlign.center, style: appText(26, weight: FontWeight.w700)),
            if (!r.isIn && !r.isOut && r.message.isNotEmpty && r.message != 'OK') ...[
              const SizedBox(height: 6),
              Text(r.message,
                  textAlign: TextAlign.center,
                  style: appText(13.5, color: AppPalette.textSecondary)),
            ],
            const SizedBox(height: 24),
            AppCard(
              child: Column(
                children: [
                  _row(Icons.schedule_rounded, 'Time', fmtTime(r.time)),
                  if (r.branch.isNotEmpty)
                    _row(Icons.location_on_outlined, 'Branch', r.branch),
                ],
              ),
            ),
            const SizedBox(height: 24),
            BusyButton(label: 'Done', onPressed: () => Get.back()),
          ],
        ),
      ),
    );
  }

  Widget _row(IconData icon, String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Icon(icon, size: 20, color: AppPalette.secondary),
            const SizedBox(width: 12),
            Text(label, style: appText(13, color: AppPalette.textSecondary)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(value,
                  textAlign: TextAlign.right,
                  style: appText(14, weight: FontWeight.w600)),
            ),
          ],
        ),
      );
}
