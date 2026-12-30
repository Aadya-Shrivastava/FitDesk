import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:gymadmin/controller/alertscontroller.dart';
import 'package:gymadmin/theme/app_palette.dart';
import 'package:gymadmin/view/notifications.dart';
import 'package:gymadmin/widgets/logout.dart';
import 'package:gymadmin/widgets/push/push_service.dart';
import 'package:gymadmin/widgets/routes/page_constants.dart';
import 'package:gymadmin/widgets/session.dart';
import 'package:gymadmin/widgets/ui_kit.dart';

/// Goes around every home screen: keeps the alert badge fresh and lets tapped
/// notifications open once the user is really inside the app.
class HomeScope extends StatefulWidget {
  final Widget child;
  final VoidCallback? onResume;
  const HomeScope({super.key, required this.child, this.onResume});

  @override
  State<HomeScope> createState() => _HomeScopeState();
}

class _HomeScopeState extends State<HomeScope> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Get.delete<AlertsController>(force: true); // may belong to the last account
    Get.put(AlertsController(), permanent: true);
    WidgetsBinding.instance.addPostFrameCallback((_) => PushService.homeOpened());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    PushService.homeClosed();
    Get.delete<AlertsController>(force: true);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    AlertsController.refreshIfOpen();
    widget.onResume?.call();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Home of the trainer and super admin modes, with their own menu.
class ModeHome extends StatelessWidget {
  final String title, role;
  final List<(IconData, String, String route)> menu;
  final Widget body;
  final VoidCallback? onResume;
  const ModeHome(
      {super.key,
      required this.title,
      required this.role,
      required this.menu,
      required this.body,
      this.onResume});

  @override
  Widget build(BuildContext context) => HomeScope(
        onResume: onResume,
        child: Scaffold(
          backgroundColor: AppPalette.background,
          appBar: simpleAppBar(title, actions: [
            const AlertBell(),
            Padding(
              padding: const EdgeInsets.only(right: 12, left: 4),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => Get.toNamed(RouteName.profile),
                child: Tooltip(
                  message: 'Profile',
                  child: UserAvatar(url: '', initials: initialsFor(Session.userName), size: 36),
                ),
              ),
            ),
          ]),
          drawer: Drawer(
            backgroundColor: AppPalette.background,
            child: SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(gradient: AppPalette.headerGradient),
                    child: Row(children: [
                      ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Image.asset('assets/images/gym_header.jpeg',
                              width: 56, height: 56, fit: BoxFit.cover)),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(Session.userName.isEmpty ? 'FitDesk' : Session.userName,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: appText(17, weight: FontWeight.w700)),
                            Text(role, style: appText(12.5, color: AppPalette.textSecondary)),
                          ],
                        ),
                      ),
                    ]),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      children: [
                        for (final (icon, label, route) in menu)
                          ListTile(
                            leading: Icon(icon, color: AppPalette.secondary),
                            title: Text(label, style: appText(15, weight: FontWeight.w500)),
                            onTap: () {
                              Navigator.pop(context);
                              Get.toNamed(route);
                            },
                          ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        confirmLogout();
                      },
                      icon: const Icon(Icons.logout_rounded),
                      label: const Text('Logout'),
                      style: OutlinedButton.styleFrom(
                          foregroundColor: AppPalette.error,
                          side: BorderSide(color: AppPalette.error),
                          padding: const EdgeInsets.symmetric(vertical: 13)),
                    ),
                  ),
                ],
              ),
            ),
          ),
          body: body,
        ),
      );
}

String initialsFor(String name) => name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
