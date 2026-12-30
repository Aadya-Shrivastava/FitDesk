import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get_storage/get_storage.dart';

import 'package:gymtrainee/Model/json_utils.dart';
import 'package:gymtrainee/widgets/api_client.dart';
import 'package:gymtrainee/widgets/localStorage/PrefConst.dart';
import 'package:gymtrainee/widgets/push/push_service.dart';

/// The signed-in member: token in secure storage, everything else in GetStorage.
class Session {
  Session._();

  static const _secure = FlutterSecureStorage();
  static String? _token;

  static Future<String> token() async {
    if (_token != null) return _token!;
    // Older versions kept the token in plain GetStorage; move it over once.
    final legacy = (GetStorage().read(PrefConst.token) ?? '').toString();
    if (legacy.isNotEmpty) {
      await saveToken(legacy);
      return legacy;
    }
    try {
      return _token = await _secure.read(key: PrefConst.token) ?? '';
    } catch (e) {
      debugPrint('Session.token: $e'); // unreadable keystore: log in again
      return _token = '';
    }
  }

  static Future<void> saveToken(String token) async {
    await _secure.write(key: PrefConst.token, value: token);
    await GetStorage().remove(PrefConst.token);
    _token = token;
  }

  static bool get isLoggedIn => GetStorage().read(PrefConst.login) == true;

  static String get userId =>
      asStr(asMap(GetStorage().read(PrefConst.userJson))?['id']) ?? '';

  /// Storage key that belongs to the current member and survives logout
  /// (unconfirmed payments, the WhatsApp choice).
  static String memberKey(String name) => '$_keep$name.$userId';
  static const _keep = 'member.';

  /// Ends the session on the server and clears this phone.
  static Future<void> logout() async {
    try {
      await Api.post('/auth/logout', {}, sessionCall: true)
          .timeout(const Duration(seconds: 8));
    } catch (_) {
      // Offline or already expired: still log out on this phone.
    }
    await clear();
  }

  /// Clears the token, cached profile and push token without calling the server.
  static Future<void> clear() async {
    await PushService.onLogout();
    _token = '';
    PaintingBinding.instance.imageCache.clear(); // private progress photos
    try {
      await _secure.delete(key: PrefConst.token);
    } catch (e) {
      debugPrint('Session.clear: $e');
    }
    final box = GetStorage();
    final keys = List<String>.from(box.getKeys<Iterable>());
    for (final k in keys) {
      if (!k.startsWith(_keep) && k != PrefConst.pushDeletePending) {
        await box.remove(k);
      }
    }
  }

  @visibleForTesting
  static void resetCache() => _token = null;
}
