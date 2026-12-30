import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:gymadmin/Model/alertmodel.dart';
import 'package:gymadmin/controller/alertscontroller.dart';
import 'package:gymadmin/theme/app_palette.dart';
import 'package:gymadmin/widgets/push/push_service.dart';
import 'package:gymadmin/widgets/routes/page_constants.dart';
import 'package:gymadmin/widgets/screen_kit.dart';
import 'package:gymadmin/widgets/state_views.dart';
import 'package:gymadmin/widgets/ui_kit.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final c = Get.isRegistered<AlertsController>()
      ? Get.find<AlertsController>()
      : Get.put(AlertsController());
  bool _marking = false;

  @override
  void initState() {
    super.initState();
    if (!c.list.loading.value) c.list.load();
  }

  Future<void> _readAll() async {
    setState(() => _marking = true);
    final problem = await c.readAll();
    if (!mounted) return;
    setState(() => _marking = false);
    if (problem != null) say('Could not mark as read', problem);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppPalette.background,
        appBar: simpleAppBar('Notifications', actions: [
          Obx(() => c.unread == 0
              ? const SizedBox.shrink()
              : TextButton(
                  onPressed: _marking ? null : _readAll,
                  child: Text('Mark all read',
                      style: appText(12.5, weight: FontWeight.w600)))),
        ]),
        body: LoaderBody<AlertList>(
          loader: c.list,
          isEmpty: (d) => d.alerts.isEmpty,
          empty: () => EmptyView(
              icon: Icons.notifications_none_rounded,
              title: 'No notifications yet',
              subtitle: 'New leads, check-ins and messages will show up here.',
              onRefresh: c.list.load),
          children: (d) => [
            for (final a in d.alerts)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AppCard(
                  padding: const EdgeInsets.all(14),
                  onTap: a.data['type'] == 'lead' ? () => PushService.openAlert(a.data) : null,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      IconBadge(
                          a.data['type'] == 'lead'
                              ? Icons.person_add_alt_1_rounded
                              : Icons.notifications_rounded,
                          color: AppPalette.secondary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(a.title,
                                style: appText(14,
                                    weight: a.isRead ? FontWeight.w500 : FontWeight.w700)),
                            if (a.message.isNotEmpty)
                              Text(a.message,
                                  style: appText(12.5, color: AppPalette.textSecondary)),
                            const SizedBox(height: 4),
                            Text(timeAgo(a.createdAt),
                                style: appText(11, color: AppPalette.textFaint)),
                          ],
                        ),
                      ),
                      if (!a.isRead)
                        Padding(
                          padding: EdgeInsets.only(left: 8, top: 4),
                          child: CircleAvatar(radius: 4, backgroundColor: AppPalette.secondary),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
}

/// Bell with the number of unread alerts, for the home screens.
class AlertBell extends StatelessWidget {
  const AlertBell({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<AlertsController>();
    return Obx(() => IconButton(
          tooltip: 'Notifications',
          onPressed: () => Get.toNamed(RouteName.notifications),
          icon: Badge(
            isLabelVisible: c.unread > 0,
            label: Text(c.unread > 99 ? '99+' : '${c.unread}'),
            child: const Icon(Icons.notifications_none_rounded),
          ),
        ));
  }
}
