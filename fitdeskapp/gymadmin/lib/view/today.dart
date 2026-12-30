import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:gymadmin/Model/leadmodel.dart';
import 'package:gymadmin/Model/ownermodel.dart';
import 'package:gymadmin/controller/ownercontroller.dart';
import 'package:gymadmin/theme/app_palette.dart';
import 'package:gymadmin/view/leads.dart';
import 'package:gymadmin/widgets/date_calc.dart';
import 'package:gymadmin/widgets/routes/page_constants.dart';
import 'package:gymadmin/widgets/screen_kit.dart';
import 'package:gymadmin/widgets/state_views.dart';
import 'package:gymadmin/widgets/ui_kit.dart';

/// What the owner should look at today. Every number opens its list.
class TodayView extends StatelessWidget {
  TodayView({super.key});

  final c = Get.put(OverviewController());

  void _people(String title, List<Person> Function(Overview) pick) =>
      _list(title, pick, (p) => PersonCard(p));

  void _list<T>(String title, List<T> Function(Overview) pick, Widget Function(T) row) =>
      Get.to(() => _OverviewList<T>(c: c, title: title, pick: pick, row: row),
          routeName: '/today-list', transition: Transition.rightToLeft);

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppPalette.background,
        appBar: simpleAppBar('Today'),
        body: LoaderBody<Overview>(
          loader: c.overview,
          children: (o) => [
            AppCard(
              gradient: AppPalette.headerGradient,
              onTap: () => Get.toNamed(RouteName.viewfees),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Collected today', style: appText(12.5, color: AppPalette.textSecondary)),
                FittedBox(
                    fit: BoxFit.scaleDown,
                    child:
                        Text(fmtMoney(o.collectedToday), style: appText(32, weight: FontWeight.w700))),
                for (final e in o.byMethod.entries) InfoLine(words(e.key), fmtMoney(e.value)),
                const Divider(height: 22),
                InfoLine('This month', fmtMoney(o.collectedMonth)),
              ]),
            ),
            const SizedBox(height: 14),
            TwoColumns([
              CountTile(
                  value: fmtMoney(o.duesTotal),
                  label: '${o.duesCount} fee${o.duesCount == 1 ? '' : 's'} due',
                  icon: Icons.currency_rupee_rounded,
                  color: AppPalette.error,
                  onTap: () => _list('Fees due', (o) => o.dues, (d) => DueCard(d))),
              CountTile(
                  value: '${o.checkins}',
                  label: 'Check-ins today',
                  icon: Icons.login_rounded,
                  color: AppPalette.success,
                  onTap: () => Get.toNamed(RouteName.viewattendance)),
            ]),
            const SizedBox(height: 14),
            const SectionHeader('Members'),
            TwoColumns([
              CountTile(
                  value: '${o.active}',
                  label: 'Active',
                  icon: Icons.check_circle_outline_rounded,
                  color: AppPalette.success,
                  onTap: () => Get.toNamed(RouteName.viewtrainee)),
              CountTile(
                  value: '${o.expiring.length}',
                  label: 'Ending in 7 days',
                  icon: Icons.schedule_rounded,
                  color: AppPalette.warning,
                  onTap: () => _people('Ending in 7 days', (o) => o.expiring)),
              CountTile(
                  value: '${o.expired.length}',
                  label: 'Expired',
                  icon: Icons.event_busy_rounded,
                  color: AppPalette.error,
                  onTap: () => _people('Expired', (o) => o.expired)),
              CountTile(
                  value: '${o.withoutFee.length}',
                  label: 'Without a fee',
                  icon: Icons.receipt_long_outlined,
                  color: AppPalette.warning,
                  onTap: () => _people('Without a fee', (o) => o.withoutFee)),
              CountTile(
                  value: '${o.notComing.length}',
                  label: 'Not coming',
                  icon: Icons.person_off_outlined,
                  color: AppPalette.warning,
                  onTap: () => _people('Not coming', (o) => o.notComing)),
            ]),
            const SizedBox(height: 14),
            const SectionHeader('Leads'),
            TwoColumns([
              CountTile(
                  value: '${o.openLeads}',
                  label: 'Open',
                  icon: Icons.person_search_outlined,
                  color: AppPalette.secondary,
                  onTap: () => Get.toNamed(RouteName.leads)),
              CountTile(
                  value: '${o.followUps.length}',
                  label: 'Follow-up due',
                  icon: Icons.phone_callback_rounded,
                  color: AppPalette.error,
                  onTap: () => _list(
                      'Follow-up due',
                      (o) => o.followUps.map(Lead.fromJson).toList(),
                      (l) => LeadCard(l,
                          onTap: () => Get.toNamed(RouteName.lead, arguments: l.id)))),
            ]),
          ],
        ),
      );
}

class _OverviewList<T> extends StatelessWidget {
  final OverviewController c;
  final String title;
  final List<T> Function(Overview) pick;
  final Widget Function(T) row;
  const _OverviewList(
      {super.key, required this.c, required this.title, required this.pick, required this.row});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppPalette.background,
        appBar: simpleAppBar(title),
        body: LoaderBody<Overview>(
          loader: c.overview,
          isEmpty: (o) => pick(o).isEmpty,
          empty: () => EmptyView(
              icon: Icons.check_circle_outline_rounded,
              title: 'Nobody here',
              subtitle: 'There is nothing to do on this list.',
              onRefresh: c.overview.load),
          children: (o) => [
            for (final x in pick(o))
              Padding(padding: const EdgeInsets.only(bottom: 10), child: row(x)),
          ],
        ),
      );
}

class PersonCard extends StatelessWidget {
  final Person p;
  const PersonCard(this.p, {super.key});

  @override
  Widget build(BuildContext context) {
    final about = [
      if (p.expiryDate != null)
        DateCalc.parse(p.expiryDate) == null
            ? p.expiryDate!
            : DateCalc.daysLeftLabel(DateCalc.parse(p.expiryDate)),
      if (p.lastVisit != null) 'last visit ${fmtDate(p.lastVisit, pattern: 'dd MMM')}',
    ].join('  •  ');
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
      onTap: p.id == null ? null : () => Get.toNamed(RouteName.memberActions, arguments: p),
      child: Row(children: [
        UserAvatar(url: '', initials: initialsOf(p.name), size: 42),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.name, style: appText(14.5, weight: FontWeight.w600)),
            Text(about.isEmpty ? p.phone ?? 'No phone number' : about,
                style: appText(12.5, color: AppPalette.textSecondary)),
          ]),
        ),
        ContactButtons(p.phone, small: true),
      ]),
    );
  }
}

class DueCard extends StatelessWidget {
  final Due d;
  const DueCard(this.d, {super.key});

  @override
  Widget build(BuildContext context) => AppCard(
        onTap: () => Get.toNamed(RouteName.viewfees),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(d.name, style: appText(14.5, weight: FontWeight.w600)),
                Text(
                    [
                      ?d.invoice,
                      if (d.payableFrom != null) 'from ${fmtDate(d.payableFrom)}',
                    ].join('  •  '),
                    style: appText(12.5, color: AppPalette.textSecondary)),
              ]),
            ),
            Text(fmtMoney(d.balance),
                style: appText(17, weight: FontWeight.w700, color: AppPalette.error)),
          ]),
          if (d.upiToVerify) ...[
            const SizedBox(height: 8),
            StatusChip(label: 'UPI payment to check', color: AppPalette.warning),
          ],
          const SizedBox(height: 12),
          ContactButtons(d.phone),
        ]),
      );
}
