// The FitDesk server sends to FCM tokens. The replacement API registers an
// installation id instead, which the server does not accept.
// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

import 'package:gymtrainee/Model/json_utils.dart';
import 'package:gymtrainee/controller/feescontroller.dart';
import 'package:gymtrainee/controller/membershipcontroller.dart';
import 'package:gymtrainee/controller/notificationcontroller.dart';
import 'package:gymtrainee/widgets/api_client.dart';
import 'package:gymtrainee/widgets/localStorage/PrefConst.dart';
import 'package:gymtrainee/widgets/routes/page_constants.dart';
import 'package:gymtrainee/widgets/session.dart';

/// Push notifications: permission, FCM token, showing and opening messages.
///
/// Without google-services.json / GoogleService-Info.plist Firebase cannot
/// start; every method then does nothing and the rest of the app still works.
class PushService {
  PushService._();

  // The channel id is repeated in AndroidManifest.xml.
  static const _channel = AndroidNotificationChannel(
    'fitdesk_updates',
    'Gym updates',
    description: 'Fees, membership, workouts and announcements from your gym',
    importance: Importance.high,
  );
  static final _local = FlutterLocalNotificationsPlugin();

  static Future<void>? _starting;
  static bool _available = false;
  static bool _homeOpen = false;

  /// Tapped message waiting for the dashboard, when the app was closed.
  static Map<String, dynamic>? _pendingTap;

  /// The screen a notification opens.
  static String routeFor(String? module) => switch (module) {
        'fee_due' ||
        'fee_created' ||
        'fee_paid' ||
        'fee_receipt' =>
          RouteName.viewfees,
        'membership_expiry' || 'membership_expired' => RouteName.membership,
        'workout_created' => RouteName.viewworkout,
        _ => RouteName.notifications,
      };

  static Future<void> init() => _starting ??= _start();

  static Future<void> _start() async {
    try {
      await Firebase.initializeApp();
    } catch (e) {
      debugPrint('Push is off, Firebase is not set up: $e');
      return;
    }
    _available = true;
    final fcm = FirebaseMessaging.instance;
    try {
      if (Platform.isAndroid) {
        await _local.initialize(
          settings: const InitializationSettings(
              android: AndroidInitializationSettings('ic_notification')),
          onDidReceiveNotificationResponse: (r) => _openPayload(r.payload),
        );
        await _local
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>()
            ?.createNotificationChannel(_channel);
        final launch = await _local.getNotificationAppLaunchDetails();
        if (launch?.didNotificationLaunchApp ?? false) {
          _openPayload(launch!.notificationResponse?.payload);
        }
      } else {
        // iOS shows the banner itself while the app is open.
        await fcm.setForegroundNotificationPresentationOptions(
            alert: true, badge: true, sound: true);
      }

      FirebaseMessaging.onMessage.listen(_onForeground);
      FirebaseMessaging.onMessageOpenedApp.listen((m) => open(m.data));
      fcm.onTokenRefresh.listen(_send);
      final first = await fcm.getInitialMessage();
      if (first != null) open(first.data);
    } catch (e) {
      debugPrint('Push start: $e');
    }

    if (Session.isLoggedIn) {
      unawaited(registerToken());
    } else {
      await _deleteIfPending();
    }
  }

  /// Asks for permission and sends this phone's token. Call after every login.
  static Future<void> registerToken() async {
    await init();
    if (!_available || !Session.isLoggedIn) return;
    try {
      await FirebaseMessaging.instance.requestPermission();
      await _deleteIfPending();
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) await _send(token);
    } catch (e) {
      // Sent again on the next app start or token refresh.
      debugPrint('Push token: $e');
    }
  }

  static Future<void> _send(String token) async {
    if (!Session.isLoggedIn) return;
    try {
      await sendToken(token,
          platform: Platform.isIOS ? 'ios' : 'android',
          deviceName: await _deviceName());
    } catch (e) {
      debugPrint('Push token upload: $e');
    }
  }

  @visibleForTesting
  static Future<void> sendToken(String token,
          {required String platform, required String deviceName}) =>
      Api.post('/trainee/push-token', {
        'device_token': token,
        'platform': platform,
        'device_name': deviceName,
      });

  static Future<String> _deviceName() async {
    try {
      final info = DeviceInfoPlugin();
      if (Platform.isIOS) return (await info.iosInfo).modelName;
      return (await info.androidInfo).model;
    } catch (_) {
      return Platform.isIOS ? 'iPhone' : 'Android';
    }
  }

  /// Deletes the token so the next person on this phone gets no old messages.
  static Future<void> onLogout() async {
    _pendingTap = null;
    if (!_available) return;
    await GetStorage().write(PrefConst.pushDeletePending, true);
    await _deleteIfPending();
    try {
      await _local.cancelAll();
    } catch (_) {}
  }

  /// Deleting needs internet, so an offline logout finishes the job later.
  static Future<void> _deleteIfPending() async {
    if (GetStorage().read(PrefConst.pushDeletePending) != true) return;
    try {
      await FirebaseMessaging.instance
          .deleteToken()
          .timeout(const Duration(seconds: 8));
      await GetStorage().remove(PrefConst.pushDeletePending);
    } catch (e) {
      debugPrint('Push token delete: $e');
    }
  }

  static Future<void> _onForeground(RemoteMessage m) async {
    if (!Session.isLoggedIn) return;
    if (Get.isRegistered<NotificationController>()) {
      unawaited(Get.find<NotificationController>().fetchNotifications());
    }
    if (!Platform.isAndroid) return;
    final title = m.notification?.title ?? asStr(m.data['title']);
    final body = m.notification?.body ?? asStr(m.data['message'] ?? m.data['body']);
    if (title == null && body == null) return;
    await _local.show(
      id: (m.messageId ?? '$title$body').hashCode & 0x7fffffff,
      title: title,
      body: body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _channel.id,
          _channel.name,
          channelDescription: _channel.description,
          importance: Importance.high,
          priority: Priority.high,
          styleInformation: BigTextStyleInformation(body ?? ''),
        ),
      ),
      payload: json.encode(m.data),
    );
  }

  static void _openPayload(String? payload) {
    try {
      open(asMap(json.decode(payload ?? '{}')) ?? {});
    } on FormatException {
      open({});
    }
  }

  /// Opens the screen for a tapped message, now or once the dashboard is up.
  static void open(Map<String, dynamic> data) {
    if (!_homeOpen) {
      _pendingTap = data;
      return;
    }
    if (!Session.isLoggedIn) return;
    openModule(asStr(data['module']));
  }

  static void openModule(String? module) {
    final route = routeFor(module);
    // Controllers outlive their screens, so reload what the message is about.
    if (route == RouteName.viewfees && Get.isRegistered<FeesController>()) {
      Get.find<FeesController>().fetchFees();
    }
    if (route == RouteName.membership && Get.isRegistered<MembershipController>()) {
      Get.find<MembershipController>().fetchMembership();
    }
    if (Get.isRegistered<NotificationController>()) {
      Get.find<NotificationController>().fetchNotifications();
    }
    if (Get.currentRoute != route) Get.toNamed(route);
  }

  /// The dashboard calls this when it is on screen and when it goes away.
  static void homeOpened() {
    _homeOpen = true;
    final tap = _pendingTap;
    _pendingTap = null;
    if (tap != null) open(tap);
  }

  static void homeClosed() => _homeOpen = false;
}
