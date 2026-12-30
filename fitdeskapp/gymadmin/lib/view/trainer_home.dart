import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:gymadmin/Model/staffmodel.dart';
import 'package:gymadmin/controller/staffcontroller.dart';
import 'package:gymadmin/theme/app_palette.dart';
import 'package:gymadmin/widgets/mode_shell.dart';
import 'package:gymadmin/widgets/routes/page_constants.dart';
import 'package:gymadmin/widgets/screen_kit.dart';
import 'package:gymadmin/widgets/state_views.dart';
import 'package:gymadmin/widgets/ui_kit.dart';

class TrainerHomeView extends StatelessWidget {
  TrainerHomeView({super.key});

  final c = Get.put(StaffHomeController());

  static void _members(String filter) => Get.toNamed(RouteName.myMembers, arguments: filter);

  @override
  Widget build(BuildContext context) => ModeHome(
        title: 'Home',
        role: 'Trainer',
        onResume: c.home.load,
        menu: const [
          (Icons.groups_rounded, 'My members', RouteName.myMembers),
          (Icons.auto_awesome_outlined, 'AI plans', RouteName.aiPlans),
          (Icons.qr_code_scanner_rounded, 'Scan to check in', RouteName.checkin),
          (Icons.calendar_month_rounded, 'My attendance', RouteName.myAttendance),
          (Icons.payments_outlined, 'My pay', RouteName.myPay),
          (Icons.notifications_none_rounded, 'Notifications', RouteName.notifications),
          (Icons.person_outline_rounded, 'Profile', RouteName.profile),
        ],
        body: LoaderBody<StaffHome>(
          loader: c.home,
          children: (h) => [
            _attendance(h.attendance),
            const SizedBox(height: 24),
            const SectionHeader('My members'),
            TwoColumns([
              CountTile(
                  value: '${h.count('total')}',
                  label: 'All members',
                  icon: Icons.groups_rounded,
                  color: AppPalette.secondary,
                  onTap: () => _members('')),
              CountTile(
                  value: '${h.count('active')}',
                  label: 'Active',
                  icon: Icons.check_circle_outline_rounded,
                  color: AppPalette.success,
                  onTap: () => _members('active')),
              CountTile(
                  value: '${h.count('expiring')}',
                  label: 'Ending in 7 days',
                  icon: Icons.schedule_rounded,
                  color: AppPalette.warning,
                  onTap: () => _members('expiring')),
              CountTile(
                  value: '${h.count('expired')}',
                  label: 'Expired',
                  icon: Icons.event_busy_rounded,
                  color: AppPalette.error,
                  onTap: () => _members('expired')),
              CountTile(
                  value: '${h.count('not_coming')}',
                  label: 'Away for 7 days',
                  icon: Icons.person_off_outlined,
                  color: AppPalette.warning,
                  onTap: () => _members('not_coming')),
              CountTile(
                  value: '${h.count('checked_in_today')}',
                  label: 'Came today',
                  icon: Icons.login_rounded,
                  color: AppPalette.success,
                  onTap: () => _members('')),
            ]),
            const SizedBox(height: 14),
            const SectionHeader("Today's classes"),
            if (h.classes.isEmpty)
              const NoteCard(
                  icon: Icons.self_improvement_rounded,
                  title: 'No classes today',
                  text: 'Classes you teach today will show up here.')
            else
              for (final k in h.classes)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AppCard(
                    child: Row(children: [
                      IconBadge(Icons.self_improvement_rounded, color: AppPalette.secondary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(k.title, style: appText(14.5, weight: FontWeight.w600)),
                          Text('${fmtTime(k.start)} – ${fmtTime(k.end)}',
                              style: appText(12.5, color: AppPalette.textSecondary)),
                        ]),
                      ),
                      StatusChip(
                          label: '${k.members} member${k.members == 1 ? '' : 's'}',
                          color: AppPalette.secondary),
                    ]),
                  ),
                ),
            const SizedBox(height: 14),
            const SectionHeader('More'),
            LinkTile(
                icon: Icons.auto_awesome_outlined,
                title: 'AI plans',
                subtitle: h.aiDrafts == 0
                    ? 'Workout and diet plans'
                    : '${h.aiDrafts} draft${h.aiDrafts == 1 ? '' : 's'} to check',
                color: h.aiDrafts == 0 ? AppPalette.secondary : AppPalette.warning,
                onTap: () => Get.toNamed(RouteName.aiPlans)),
            const SizedBox(height: 10),
            LinkTile(
                icon: Icons.calendar_month_rounded,
                title: 'My attendance',
                onTap: () => Get.toNamed(RouteName.myAttendance)),
            const SizedBox(height: 10),
            LinkTile(
                icon: Icons.payments_outlined,
                title: 'My pay',
                onTap: () => Get.toNamed(RouteName.myPay)),
          ],
        ),
      );

  Widget _attendance(WorkDay? a) {
    final isIn = a?.inTime != null, isOut = a?.outTime != null;
    final (title, text) = isOut
        ? ('Done for today', '${fmtTime(a!.inTime)} – ${fmtTime(a.outTime)}')
        : isIn
            ? ('Checked in', 'Since ${fmtTime(a!.inTime)}')
            : ('Not checked in yet', 'Scan the check-in QR when you reach the gym');
    return AppCard(
      gradient: AppPalette.headerGradient,
      child: Column(children: [
        Row(children: [
          IconBadge(isIn ? Icons.check_circle_outline_rounded : Icons.login_rounded,
              color: isIn ? AppPalette.success : AppPalette.warning, size: 46),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: appText(17, weight: FontWeight.w700)),
              Text(text, style: appText(12.5, color: AppPalette.textSecondary)),
            ]),
          ),
        ]),
        const SizedBox(height: 16),
        BusyButton(
            label: isIn && !isOut ? 'Scan to check out' : 'Scan to check in',
            icon: Icons.qr_code_scanner_rounded,
            onPressed: () { Get.toNamed(RouteName.checkin); }),
      ]),
    );
  }
}
