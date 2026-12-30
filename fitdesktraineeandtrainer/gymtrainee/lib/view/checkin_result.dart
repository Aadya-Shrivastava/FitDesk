import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:gymtrainee/Model/checkinmodel.dart';
import 'package:gymtrainee/theme/app_palette.dart';
import 'package:gymtrainee/widgets/routes/page_constants.dart';
import 'package:gymtrainee/widgets/ui_kit.dart';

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
    final m = r.membership;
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
                  if (m != null)
                    _row(Icons.card_membership_rounded, 'Membership', m.summary,
                        color: membershipColor(m)),
                ],
              ),
            ),
            if (r.feePending) ...[
              const SizedBox(height: 14),
              AppCard(
                child: Row(
                  children: [
                    IconBadge(Icons.currency_rupee_rounded, color: AppPalette.warning),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Fee pending', style: appText(14.5, weight: FontWeight.w600)),
                          if (r.feeAmount != null)
                            Text(fmtMoney(r.feeAmount!),
                                style: appText(12.5, color: AppPalette.textSecondary)),
                        ],
                      ),
                    ),
                    ElevatedButton(
                      onPressed: () => Get.toNamed(RouteName.viewfees),
                      child: const Text('Pay'),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 24),
            BusyButton(label: 'Done', onPressed: () => Get.back()),
          ],
        ),
      ),
    );
  }

  Widget _row(IconData icon, String label, String value, {Color? color}) => Padding(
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
                  style: appText(14, weight: FontWeight.w600, color: color ?? AppPalette.textPrimary)),
            ),
          ],
        ),
      );
}
