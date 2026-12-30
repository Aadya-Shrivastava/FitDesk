import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:gymadmin/binding/splashbinding.dart';
import 'package:gymadmin/theme/app_palette.dart';
import 'package:gymadmin/widgets/push/push_service.dart';
import 'package:gymadmin/widgets/routes/page_constants.dart';
import 'package:gymadmin/widgets/routes/page_routes.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await GetStorage.init();
  PushService.init();

  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  static bool get _phoneIsDark =>
      WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark;

  @override
  void initState() {
    super.initState();
    AppPalette.isDark = _phoneIsDark;
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// The phone switched between light and dark while the app is open.
  @override
  void didChangePlatformBrightness() {
    if (AppPalette.isDark == _phoneIsDark) return;
    setState(() => AppPalette.isDark = _phoneIsDark);
    // AppPalette is not an InheritedWidget, so open screens are rebuilt here.
    Get.forceAppUpdate();
  }

  @override
  Widget build(BuildContext context) {
    return ScreenUtilInit(
      designSize: const Size(480, 800),
      minTextAdapt: true,
      splitScreenMode: true,
      builder: (context, child) {
        return GetMaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'FitDesk Admin',
          // Dark or light like the phone, see lib/theme/app_palette.dart.
          theme: AppPalette.theme,
          // For screens without an app bar; app bars set their own style.
          builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
            value: AppPalette.overlayStyle,
            child: child!,
          ),
          initialBinding: Splashscreenbinding(),
          initialRoute: RouteName.splash_screen,
          getPages: AppRoutes.appRoutes(),
        );
      },
    );
  }
}
