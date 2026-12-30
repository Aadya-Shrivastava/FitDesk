import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get_storage/get_storage.dart';

import 'package:gymadmin/Model/parse_utils.dart';
import 'package:gymadmin/widgets/api_client.dart';
import 'package:gymadmin/widgets/localStorage/PrefConst.dart';
import 'package:gymadmin/widgets/push/push_service.dart';
import 'package:gymadmin/widgets/routes/page_constants.dart';

/// Which part of the app an account may use.
enum AppMode {
  trainer(RouteName.trainerHome),
  owner(RouteName.dashboard),
  admin(RouteName.adminHome);

  final String home;
  const AppMode(this.home);

  /// Null for accounts this app has no screens for.
  static AppMode? of(String? type) =>
      switch ((type ?? '').trim().toLowerCase().replaceAll(RegExp(r'[\s-]+'), '_')) {
        'trainer' => trainer,
        'owner' => owner,
        'super_admin' || 'superadmin' => admin,
        _ => null,
      };
}

/// The signed-in user: secrets in secure storage, the rest in GetStorage.
class Session {
  Session._();

  static const _secure = FlutterSecureStorage();
  static const _rememberEmail = 'rememberEmail', _rememberPassword = 'rememberPassword';
  static String? _token;

  static Future<String> token() async {
    if (_token != null) return _token!;
    // Older versions kept the token in plain GetStorage; move it over once.
    final legacy = asStr(GetStorage().read(PrefConst.token)) ?? '';
    if (legacy.isNotEmpty) {
      await saveToken(legacy);
      return legacy;
    }
    return _token = await _readSecure(PrefConst.token);
  }

  static Future<void> saveToken(String token) async {
    await _secure.write(key: PrefConst.token, value: token);
    await GetStorage().remove(PrefConst.token);
    _token = token;
  }

  static Future<String> _readSecure(String key) async {
    try {
      return await _secure.read(key: key) ?? '';
    } catch (e) {
      debugPrint('Session: $e'); // unreadable keystore: ask again
      return '';
    }
  }

  static bool get isLoggedIn => GetStorage().read(PrefConst.login) == true;

  /// Null when nobody is logged in or the account has no screens here.
  static AppMode? get mode {
    if (!isLoggedIn) return null;
    final type = asText(GetStorage().read(PrefConst.userType));
    // Before the trainer and admin modes only owners could log in.
    return type == null ? AppMode.owner : AppMode.of(type);
  }

  static String get userName => asStr(GetStorage().read(PrefConst.userName)) ?? '';

  /// Storage key that belongs to the current user and survives logout.
  static String userKey(String name) =>
      '$_keep$name.${asStr(GetStorage().read(PrefConst.userId)) ?? ''}';
  static const _keep = 'user.';

  // ---- remember me

  static Future<(String email, String password)?> remembered() async {
    final box = GetStorage();
    if (box.read('rememberMe') != true) return null;
    // Older versions kept the password in plain storage.
    final oldPassword = asStr(box.read('password'));
    if (oldPassword != null) await remember(asStr(box.read('email')) ?? '', oldPassword);
    return (await _readSecure(_rememberEmail), await _readSecure(_rememberPassword));
  }

  static Future<void> remember(String email, String password) async {
    await _secure.write(key: _rememberEmail, value: email);
    await _secure.write(key: _rememberPassword, value: password);
    await GetStorage().write('rememberMe', true);
    await GetStorage().remove('email');
    await GetStorage().remove('password');
  }

  static Future<void> forget() async {
    await _secure.delete(key: _rememberEmail);
    await _secure.delete(key: _rememberPassword);
    for (final k in ['rememberMe', 'email', 'password']) {
      await GetStorage().remove(k);
    }
  }

  // ---- logout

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

  /// Clears the token, cached data and push token without calling the server.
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
    final keep = {PrefConst.pushDeletePending, PrefConst.hasSeenAppTour, 'rememberMe', 'email', 'password'};
    for (final k in List<String>.from(box.getKeys<Iterable>())) {
      if (!k.startsWith(_keep) && !keep.contains(k)) await box.remove(k);
    }
  }

  @visibleForTesting
  static void resetCache() => _token = null;
}
