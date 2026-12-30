import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:gymtrainee/Model/extramodels.dart';
import 'package:gymtrainee/controller/notificationcontroller.dart';
import 'package:gymtrainee/theme/app_palette.dart';
import 'package:gymtrainee/widgets/push/push_service.dart';
import 'package:gymtrainee/widgets/routes/page_constants.dart';
import 'package:gymtrainee/widgets/state_views.dart';
import 'package:gymtrainee/widgets/ui_kit.dart';

class NotificationsView extends StatelessWidget {
  NotificationsView({super.key});

  final NotificationController c = Get.put(NotificationController());

  Future<void> _markAll() async {
    final problem = await c.markAllRead();
    if (problem != null) {
      Get.snackbar('Could not mark as read', problem, snackPosition: SnackPosition.BOTTOM);
    }
  }

  void _open(NotificationItem n) {
    c.markRead(n);
    // Announcements have no screen of their own; reading them here is enough.
    if (PushService.routeFor(n.module) != RouteName.notifications) {
      PushService.openModule(n.module);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPalette.background,
      appBar: simpleAppBar('Notifications', actions: [
        Obx(() => c.unreadCount > 0
            ? TextButton(
                onPressed: c.isMarkingAll.value ? null : _markAll,
                style: TextButton.styleFrom(foregroundColor: AppPalette.textPrimary),
                child: Text(c.isMarkingAll.value ? 'Marking...' : 'Mark all read'),
              )
            : const SizedBox.shrink()),
      ]),
      body: Obx(() {
        if (c.isLoading.value && c.items.isEmpty) return const LoadingView();
        if (c.error.value.isNotEmpty && c.items.isEmpty) {
          return ErrorView(message: c.error.value, onRetry: c.fetchNotifications);
        }
        if (c.items.isEmpty) {
          return EmptyView(
            icon: Icons.notifications_off_rounded,
            title: 'You\'re all caught up',
            subtitle: 'Announcements and reminders from your gym will appear here.',
            onRefresh: c.fetchNotifications,
          );
        }
        return RefreshIndicator(
          color: AppPalette.secondary,
          onRefresh: c.fetchNotifications,
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            itemCount: c.items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (_, i) {
              final n = c.items[i];
              final unread = c.isUnread(n);
              return AppCard(
                onTap: () => _open(n),
                gradient: unread ? AppPalette.headerGradient : null,
                padding: const EdgeInsets.all(14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    IconBadge(_icon(n.module),
                        color: unread ? AppPalette.secondary : AppPalette.textSecondary,
                        size: 40),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(n.title,
                                    style: appText(14,
                                        weight: unread ? FontWeight.w700 : FontWeight.w600)),
                              ),
                              if (unread)
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                      color: AppPalette.secondary, shape: BoxShape.circle),
                                ),
                            ],
                          ),
                          if (n.message.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(n.message,
                                style: appText(12.5, color: AppPalette.textSecondary)),
                          ],
                          if (n.createdAt != null) ...[
                            const SizedBox(height: 8),
                            Text('${timeAgo(n.createdAt)}  •  ${fmtDate(n.createdAt, pattern: 'dd MMM, hh:mm a')}',
                                style: appText(10.5, color: AppPalette.textSecondary)),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      }),
    );
  }

  static IconData _icon(String? module) => switch (PushService.routeFor(module)) {
        RouteName.viewfees => Icons.currency_rupee_rounded,
        RouteName.membership => Icons.card_membership_rounded,
        RouteName.viewworkout => Icons.fitness_center_rounded,
        _ => Icons.campaign_rounded,
      };
}
