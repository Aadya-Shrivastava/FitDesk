import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:gymtrainee/Model/checkinmodel.dart';
import 'package:gymtrainee/Model/json_utils.dart';
import 'package:gymtrainee/controller/dashboardcontroller.dart';
import 'package:gymtrainee/widgets/api_client.dart';
import 'package:gymtrainee/widgets/localStorage/PrefConst.dart';
import 'package:gymtrainee/widgets/localStorage/localstorage.dart';
import 'package:gymtrainee/widgets/routes/page_constants.dart';

/// How far to go to get a position.
enum LocateMode {
  /// Only if permission was given before.
  silent,

  /// Show the permission question.
  ask,

  /// Ask, or open the settings page when the phone no longer asks.
  askOrSettings,
}

enum CheckInFix { scanAgain, retry, allowLocation, renew, none }

/// Why a scan did not work, and what the member can do about it.
class CheckInProblem {
  final String title;
  final String message;
  final CheckInFix fix;
  const CheckInProblem(this.title, this.message, this.fix);
}

typedef Locate = Future<(double, double)?> Function(LocateMode mode);

class CheckInController extends GetxController {
  CheckInController({Locate? locate, void Function(CheckInResult)? onDone})
      : _locate = locate ?? _deviceLocation,
        _onDone = onDone ?? _showResult;

  final Locate _locate;
  final void Function(CheckInResult) _onDone;

  final sending = false.obs;
  final problem = Rxn<CheckInProblem>();
  bool _finished = false;
  String _qr = '';

  /// True while the camera should look for a code.
  bool get isScanning => !sending.value && problem.value == null && !_finished;

  /// Called for every frame with a code; only the first one counts.
  Future<void> onScan(String raw) async {
    if (!isScanning) return;
    final text = raw.trim();
    if (text.toLowerCase().startsWith('http')) {
      problem.value = const CheckInProblem('Wrong QR',
          'This is the enquiry QR. Scan the check-in QR.', CheckInFix.scanAgain);
      return;
    }
    if (!text.startsWith('FD1.')) {
      problem.value = const CheckInProblem('Wrong QR',
          'This is not a check-in QR. Scan the check-in QR at your gym.', CheckInFix.scanAgain);
      return;
    }
    _qr = text;
    await _send(LocateMode.silent);
  }

  void scanAgain() => problem.value = null;

  Future<void> retry() => _send(LocateMode.silent);

  Future<void> allowLocation() => _send(LocateMode.askOrSettings);

  Future<void> _send(LocateMode mode) async {
    if (sending.value || _finished) return;
    sending.value = true;
    problem.value = null;
    try {
      var position = await _locate(mode);
      dynamic body;
      try {
        body = await _post(position);
      } on ApiException catch (e) {
        // Location is only asked for when this branch really needs it.
        if (e.reason != 'location_required' || position != null || mode != LocateMode.silent) {
          rethrow;
        }
        position = await _locate(LocateMode.ask);
        if (position == null) rethrow;
        body = await _post(position);
      }
      final result = CheckInResult.fromJson(asMap(body) ?? {});
      _finished = true;
      await _remember(result);
      _onDone(result);
    } catch (e) {
      Api.report('CheckIn.send', e);
      problem.value = problemFor(e);
    } finally {
      sending.value = false;
    }
  }

  Future<dynamic> _post((double, double)? position) => Api.post('/check-in/scan', {
        'qr': _qr,
        if (position != null) 'latitude': position.$1,
        if (position != null) 'longitude': position.$2,
      });

  static CheckInProblem problemFor(Object e) {
    final message = Api.message(e);
    final (title, fix) = switch (e is ApiException ? e.reason : null) {
      'invalid_qr' => ('QR not recognised', CheckInFix.scanAgain),
      'qr_expired' => ('QR has expired', CheckInFix.scanAgain),
      'location_required' => ('Location needed', CheckInFix.allowLocation),
      'too_far' => ('You are too far away', CheckInFix.retry),
      'membership_expired' => ('Membership expired', CheckInFix.renew),
      'membership_none' => ('No membership', CheckInFix.renew),
      'membership_frozen' => ('Membership frozen', CheckInFix.none),
      'branch_location_missing' => ('Gym location not set', CheckInFix.none),
      _ => e is ApiException && !e.isTemporary
          ? ('Check-in failed', CheckInFix.scanAgain)
          : ('Could not check in', CheckInFix.retry),
    };
    return CheckInProblem(title, message, fix);
  }

  /// Keeps the "Today" card on the dashboard in step with the scan.
  static Future<void> _remember(CheckInResult r) async {
    final a = r.attendance;
    if (a == null) return;
    final pref = PrefManager();
    final date = a.date ?? DateFormat('yyyy-MM-dd').format(DateTime.now());
    await pref.writeValue(
        key: PrefConst.attendanceDate,
        value: date.length > 10 ? date.substring(0, 10) : date);
    await pref.writeValue(key: PrefConst.checkedInTime, value: a.checkedInTime ?? '');
    await pref.writeValue(key: PrefConst.checkedOutTime, value: a.checkedOutTime ?? '');
    if (Get.isRegistered<HomeController>()) {
      await Get.find<HomeController>().loadTodayAttendance();
    }
  }

  static void _showResult(CheckInResult r) =>
      Get.offNamed(RouteName.checkinResult, arguments: r);

  /// Null when there is no permission, no GPS or no fix in time.
  static Future<(double, double)?> _deviceLocation(LocateMode mode) async {
    try {
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied && mode != LocateMode.silent) {
        p = await Geolocator.requestPermission();
      }
      if (p != LocationPermission.always && p != LocationPermission.whileInUse) {
        if (p == LocationPermission.deniedForever && mode == LocateMode.askOrSettings) {
          await Geolocator.openAppSettings();
        }
        return null;
      }
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (mode == LocateMode.askOrSettings) await Geolocator.openLocationSettings();
        return null;
      }
      final at = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 12)),
      );
      return (at.latitude, at.longitude);
    } catch (_) {
      return null; // the server decides whether it can do without
    }
  }
}
