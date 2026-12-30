import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:gymadmin/Model/staffmodel.dart';
import 'package:gymadmin/controller/staffcontroller.dart';
import 'package:gymadmin/theme/app_palette.dart';
import 'package:gymadmin/widgets/api_client.dart';
import 'package:gymadmin/widgets/routes/page_constants.dart';
import 'package:gymadmin/widgets/screen_kit.dart';
import 'package:gymadmin/widgets/state_views.dart';
import 'package:gymadmin/widgets/ui_kit.dart';

/// Green = active, amber = ending within a week or frozen, red = expired.
(String, Color) memberStatus(StaffMember m) {
  final left = m.daysLeft;
  if (m.status == 'expired' || (left != null && left < 0)) return ('Expired', AppPalette.error);
  if (m.status == 'active' && left != null && left <= 7) {
    return (left == 0 ? 'Ends today' : '$left day${left == 1 ? '' : 's'} left', AppPalette.warning);
  }
  if (m.status == 'active') return ('Active', AppPalette.success);
  if (m.status == 'none' || m.status.isEmpty) return ('No plan', AppPalette.error);
  return (words(m.status), AppPalette.warning);
}

class MyMembersView extends StatefulWidget {
  final String filter;
  const MyMembersView({super.key, this.filter = ''});

  @override
  State<MyMembersView> createState() => _MyMembersViewState();
}

class _MyMembersViewState extends State<MyMembersView> {
  late final c = StaffMembersController(widget.filter)..list.reload();

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppPalette.background,
        appBar: simpleAppBar('My members'),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: SearchField(hint: 'Search by name or phone', onSearch: c.search),
          ),
          Obx(() => FilterChips(
              options: memberFilters, selected: c.filter.value, onPick: c.setFilter)),
          Expanded(
            child: PagedBody<StaffMember>(
              loader: c.list,
              emptyIcon: Icons.groups_outlined,
              emptyTitle: 'No members here',
              emptyText: 'Try another filter or search.',
              row: (m) {
                final (label, color) = memberStatus(m);
                return AppCard(
                  padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
                  onTap: () => Get.toNamed(RouteName.myMember, arguments: m),
                  child: Row(children: [
                    UserAvatar(
                        url: Api.fileUrl(m.profile), initials: initialsOf(m.name), size: 46),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(m.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: appText(14.5, weight: FontWeight.w600)),
                        Text(
                            [
                              m.plan ?? 'No plan',
                              if (m.lastVisit != null) 'last visit ${fmtDate(m.lastVisit, pattern: 'dd MMM')}',
                            ].join('  •  '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: appText(12, color: AppPalette.textSecondary)),
                        const SizedBox(height: 6),
                        StatusChip(label: label, color: color),
                      ]),
                    ),
                    ContactButtons(m.phone, small: true),
                  ]),
                );
              },
            ),
          ),
        ]),
      );
}

class MyMemberView extends StatelessWidget {
  final StaffMember m;
  const MyMemberView({super.key, required this.m});

  @override
  Widget build(BuildContext context) {
    final (label, color) = memberStatus(m);
    return Scaffold(
      backgroundColor: AppPalette.background,
      appBar: simpleAppBar('Member'),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AppCard(
            gradient: AppPalette.headerGradient,
            padding: const EdgeInsets.all(20),
            child: SizedBox(
              width: double.infinity,
              child: Column(children: [
                UserAvatar(url: Api.fileUrl(m.profile), initials: initialsOf(m.name), size: 84),
                const SizedBox(height: 12),
                Text(m.name, textAlign: TextAlign.center, style: appText(20, weight: FontWeight.w700)),
                const SizedBox(height: 8),
                StatusChip(label: label, color: color),
              ]),
            ),
          ),
          const SizedBox(height: 14),
          ContactButtons(m.phone),
          const SizedBox(height: 14),
          LinkTile(
              icon: Icons.show_chart_rounded,
              title: 'Progress',
              subtitle: 'Measurements and photos',
              onTap: () => Get.toNamed(RouteName.memberProgress, arguments: m)),
          const SizedBox(height: 10),
          LinkTile(
              icon: Icons.auto_awesome_outlined,
              title: 'AI plans',
              subtitle: 'Workout and diet drafts for you to check',
              onTap: () => Get.toNamed(RouteName.aiPlans, arguments: m)),
          const SizedBox(height: 24),
          const SectionHeader('Details'),
          AppCard(
            child: Column(children: [
              InfoLine('Phone', m.phone ?? '-'),
              InfoLine('Plan', m.plan ?? '-'),
              InfoLine('Started', fmtDate(m.startDate)),
              InfoLine('Ends', fmtDate(m.expiryDate), color: color),
              InfoLine('Last visit', fmtDate(m.lastVisit)),
              InfoLine('Goal', m.goal == null ? '-' : words(m.goal)),
              InfoLine('Age', m.age == null ? '-' : '${m.age}'),
              InfoLine('Gender', m.gender == null ? '-' : words(m.gender)),
            ]),
          ),
        ],
      ),
    );
  }
}
