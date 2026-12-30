import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:gymtrainee/Model/membershipmodel.dart';
import 'package:gymtrainee/controller/membershipcontroller.dart';
import 'package:gymtrainee/theme/app_palette.dart';
import 'package:gymtrainee/widgets/routes/page_constants.dart';
import 'package:gymtrainee/widgets/state_views.dart';
import 'package:gymtrainee/widgets/ui_kit.dart';

class MembershipView extends StatelessWidget {
  MembershipView({super.key});

  final MembershipController c = Get.put(MembershipController());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPalette.background,
      appBar: simpleAppBar('Membership'),
      body: Obx(() {
        final m = c.info.value;
        if (m == null) {
          return c.error.value.isEmpty
              ? const LoadingView()
              : ErrorView(message: c.error.value, onRetry: c.fetchMembership);
        }
        if (m.isNone && m.history.isEmpty) {
          return EmptyView(
            icon: Icons.card_membership_rounded,
            title: 'No membership yet',
            subtitle: 'Contact your gym to choose a plan. It will show up here.',
            onRefresh: c.fetchMembership,
          );
        }
        return RefreshIndicator(
          color: AppPalette.secondary,
          onRefresh: c.fetchMembership,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              if (c.error.value.isNotEmpty) ...[
                InlineError(message: c.error.value, onRetry: c.fetchMembership),
                const SizedBox(height: 12),
              ],
              MembershipCard(m: m),
              const SizedBox(height: 12),
              const AppCard(
                child: _Note(
                    'To freeze your membership or change your plan, contact your gym.'),
              ),
              if (m.freezes.isNotEmpty) ...[
                const SizedBox(height: 22),
                const SectionHeader('Freezes'),
                for (final p in m.freezes)
                  _PeriodCard(p: p, icon: Icons.ac_unit_rounded, fallback: 'Freeze'),
              ],
              if (m.history.isNotEmpty) ...[
                const SizedBox(height: 22),
                const SectionHeader('History'),
                for (final p in m.history)
                  _PeriodCard(p: p, icon: Icons.history_rounded, fallback: 'Membership'),
              ],
            ],
          ),
        );
      }),
    );
  }
}

/// Status, plan and days left. Used here and on the dashboard.
class MembershipCard extends StatelessWidget {
  final MembershipInfo m;
  final VoidCallback? onTap;
  const MembershipCard({super.key, required this.m, this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = membershipColor(m);
    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBadge(Icons.card_membership_rounded, color: color, size: 46),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        [
                          m.planTitle ?? 'Membership',
                          if (m.package != null) m.package!.replaceAll('_', ' ').capitalizeFirst!,
                        ].join('  •  '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: appText(12, color: AppPalette.textSecondary)),
                    const SizedBox(height: 2),
                    Text(m.summary, style: appText(16, weight: FontWeight.w700)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusChip(
                label: m.isExpired
                    ? 'EXPIRED'
                    : m.endsSoon
                        ? 'ENDING SOON'
                        : m.isNone
                            ? 'NONE'
                            : m.status.toUpperCase(),
                color: color,
              ),
            ],
          ),
          if (!m.isNone && m.progress != null) ...[
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: m.progress,
                minHeight: 6,
                backgroundColor: AppPalette.track,
                color: color,
              ),
            ),
          ],
          if (!m.isNone) ...[
            const SizedBox(height: 10),
            Text(
                [
                  if (m.startDate != null) 'From ${fmtDate(m.startDate)}',
                  m.expiryDate == null ? 'No end date' : 'Until ${fmtDate(m.expiryDate)}',
                ].join('  •  '),
                style: appText(11.5, color: AppPalette.textSecondary)),
          ],
          if (m.canRenew) ...[
            const SizedBox(height: 14),
            BusyButton(
                label: 'Renew', onPressed: () { Get.toNamed(RouteName.viewfees); }),
          ],
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  final String text;
  const _Note(this.text);

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Icon(Icons.info_outline_rounded, size: 20, color: AppPalette.secondary),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: appText(12.5, color: AppPalette.textSecondary))),
        ],
      );
}

class _PeriodCard extends StatelessWidget {
  final MembershipPeriod p;
  final IconData icon;
  final String fallback;
  const _PeriodCard({required this.p, required this.icon, required this.fallback});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: AppCard(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              IconBadge(icon, color: AppPalette.secondary, size: 38),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.title ?? fallback, style: appText(14, weight: FontWeight.w600)),
                    Text(
                        '${p.from == null ? '…' : fmtDate(p.from)} – ${p.to == null ? 'open' : fmtDate(p.to)}',
                        style: appText(12, color: AppPalette.textSecondary)),
                    if (p.note != null)
                      Text(p.note!, style: appText(12, color: AppPalette.textSecondary)),
                  ],
                ),
              ),
              if (p.status != null)
                StatusChip(label: p.status!.toUpperCase(), color: AppPalette.secondary),
            ],
          ),
        ),
      );
}
