import 'package:get_storage/get_storage.dart';
import 'package:gymadmin/widgets/localStorage/PrefConst.dart';
import 'package:gymadmin/widgets/session.dart';

/// Plain key/value storage. The login token is the exception: it is kept in
/// secure storage by [Session], whichever way it is read or written.
class PrefManager {
  Future<void> writeValue({required String key, required dynamic value}) async {
    if (key == PrefConst.token) return Session.saveToken('${value ?? ''}');
    await GetStorage().write(key, value);
  }

  Future<dynamic>? readValue({required String key}) async {
    if (key == PrefConst.token) return Session.token();
    return GetStorage().read(key);
  }

  Future<void> clearPref({required String key}) => Session.clear();
}
