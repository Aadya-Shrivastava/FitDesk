import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:gymtrainee/Model/dashboardmodel.dart';
import 'package:gymtrainee/Model/json_utils.dart';
import 'package:gymtrainee/Model/viewattendacnemodel.dart';
import 'package:gymtrainee/controller/eventscontroller.dart';
import 'package:gymtrainee/controller/feescontroller.dart';
import 'package:gymtrainee/controller/membershipcontroller.dart';
import 'package:gymtrainee/controller/notificationcontroller.dart';
import 'package:gymtrainee/controller/nutritioncontroller.dart';
import 'package:gymtrainee/controller/paymentcontroller.dart';
import 'package:gymtrainee/controller/profilecontroller.dart';
import 'package:gymtrainee/controller/todayworkoutcontroller.dart';
import 'package:gymtrainee/widgets/api_client.dart';
import 'package:gymtrainee/widgets/localStorage/PrefConst.dart';
import 'package:gymtrainee/widgets/localStorage/localstorage.dart';
import 'package:gymtrainee/widgets/push/push_service.dart';

class HomeController extends GetxController {
  var isLoading = true.obs;
  final error = ''.obs;
  var dashboardData = dashboard().obs;

  // Today's check-in state, read from the attendance screen's local cache.
  final checkedInTime = ''.obs;
  final checkedOutTime = ''.obs;

  // Shared with their own screens so data is fetched once and stays in sync.
  late final ProfileController profile;
  late final NotificationController notifications;
  late final FeesController fees;
  late final EventsController events;
  late final MembershipController membership;
  late final TodayWorkoutController workout;
  late final NutritionController nutrition;

  // Kept for the existing hero card bindings.
  final name = ''.obs;
  final email = ''.obs;
  final phone = ''.obs;

  @override
  void onInit() {
    super.onInit();
    profile = Get.put(ProfileController());
    notifications = Get.put(NotificationController());
    fees = Get.put(FeesController());
    events = Get.put(EventsController());
    membership = Get.put(MembershipController());
    workout = Get.put(TodayWorkoutController());
    nutrition = Get.put(NutritionController());
    // Here rather than on the fees screen, so a payment that could not be
    // confirmed last time is retried as soon as the app opens.
    Get.put(PaymentController());
    ever(profile.user, (_) => _syncProfile());
    _syncProfile();
    syncTodayAttendance();
    fetchDashboardData();
  }

  @override
  void onReady() {
    super.onReady();
    PushService.homeOpened(); // opens the notification that started the app
  }

  @override
  void onClose() {
    PushService.homeClosed();
    super.onClose();
  }

  void _syncProfile() {
    name.value = profile.name;
    email.value = profile.email;
    phone.value = profile.phone;
  }

  Future<void> fetchDashboardData() async {
    error.value = '';
    try {
      final body = await Api.get('/trainee/dashboard');
      dashboardData.value = dashboard.fromJson(asMap(body) ?? {});
    } catch (e) {
      Api.report('Dashboard.fetchDashboardData', e);
      error.value = Api.message(e);
    } finally {
      isLoading.value = false;
    }
  }

  /// Pull-to-refresh: reload everything shown on the dashboard.
  Future<void> refreshAll() async {
    await Future.wait([
      fetchDashboardData(),
      profile.fetchProfile(),
      notifications.fetchNotifications(),
      fees.fetchFees(),
      events.fetchEvents(),
      membership.fetchMembership(),
      workout.fetchToday(),
      nutrition.fetchPlans(),
      syncTodayAttendance(),
    ]);
  }

  Future<void> loadTodayAttendance() async {
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final cachedDate =
        await PrefManager().readValue(key: PrefConst.attendanceDate) ?? '';
    if (cachedDate != today) {
      checkedInTime.value = '';
      checkedOutTime.value = '';
      return;
    }
    checkedInTime.value =
        (await PrefManager().readValue(key: PrefConst.checkedInTime) ?? '').toString();
    checkedOutTime.value =
        (await PrefManager().readValue(key: PrefConst.checkedOutTime) ?? '').toString();
  }

  /// Brings today's check-in from the server (scanned on another phone, or
  /// entered by the gym). The cached times stay on screen if this fails.
  Future<void> syncTodayAttendance() async {
    await loadTodayAttendance();
    try {
      final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
      final rows = Api.findList(
              await Api.get('/trainee/attendance'), ['attendance', 'attendances'])
          .map(Attendance.fromJson)
          .where((a) => (a.date ?? '').startsWith(today))
          .toList()
        ..sort((a, b) => (b.id ?? 0).compareTo(a.id ?? 0));
      if (rows.isEmpty) return;
      final pref = PrefManager();
      await pref.writeValue(key: PrefConst.attendanceDate, value: today);
      await pref.writeValue(
          key: PrefConst.checkedInTime, value: rows.first.checkedInTime ?? '');
      await pref.writeValue(
          key: PrefConst.checkedOutTime, value: rows.first.checkedOutTime ?? '');
      await loadTodayAttendance();
    } catch (e) {
      Api.report('Dashboard.syncTodayAttendance', e);
    }
  }

  String get greeting {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }
}
