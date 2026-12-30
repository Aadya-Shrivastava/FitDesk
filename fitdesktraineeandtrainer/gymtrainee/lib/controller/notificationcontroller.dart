import 'package:get/get.dart';
import 'package:gymtrainee/Model/extramodels.dart';
import 'package:gymtrainee/Model/json_utils.dart';
import 'package:gymtrainee/widgets/api_client.dart';

class NotificationController extends GetxController {
  final isLoading = false.obs;
  final isMarkingAll = false.obs;
  final error = ''.obs;
  final items = <NotificationItem>[].obs;
  final _serverUnread = 0.obs;

  /// Read on this phone since the last load, before the server list catches up.
  final _readNow = <String>{}.obs;

  /// The API can send one notification several times under different ids. Only
  /// the newest is listed, but all copies have to be marked read.
  final _copies = <String, List<NotificationItem>>{};

  static String _key(NotificationItem n) =>
      '${n.title.trim().toLowerCase()}|${n.message.trim().toLowerCase()}';

  bool isUnread(NotificationItem n) => (_copies[_key(n)] ?? [n]).any(_unreadCopy);

  bool _unreadCopy(NotificationItem n) => n.serverRead != true && !_readNow.contains(n.id);

  int get unreadCount => _serverUnread.value;

  @override
  void onInit() {
    super.onInit();
    fetchNotifications();
  }

  Future<void> fetchNotifications() async {
    isLoading.value = true;
    error.value = '';
    try {
      final body = await Api.get('/trainee/notifications');
      final list = Api.findList(body, ['notifications'])
          .map(NotificationItem.fromJson)
          .toList()
        ..sort((a, b) => (b.createdAt ?? '').compareTo(a.createdAt ?? ''));
      _copies.clear();
      _readNow.clear();
      for (final n in list) {
        _copies.putIfAbsent(_key(n), () => []).add(n);
      }
      _serverUnread.value = asInt(asMap(asMap(body)?['data'])?['unread_count']) ??
          list.where((n) => n.serverRead != true).length;
      items.assignAll(_copies.values.map((c) => c.first));
    } catch (e) {
      Api.report('Notifications.fetch', e);
      error.value = Api.message(e);
    } finally {
      isLoading.value = false;
    }
  }

  /// Marks one entry (and its copies) read. Failures are silent: the entry
  /// simply shows as unread again after the next refresh.
  Future<void> markRead(NotificationItem n) async {
    final unread = (_copies[_key(n)] ?? [n]).where(_unreadCopy).toList();
    if (unread.isEmpty) return;
    _readNow.addAll(unread.map((e) => e.id));
    _serverUnread.value = (_serverUnread.value - unread.length).clamp(0, 1 << 30);
    try {
      await Future.wait([
        for (final c in unread)
          Api.post('/trainee/notifications/${Uri.encodeComponent(c.id)}/read', {}),
      ]);
    } catch (e) {
      Api.report('Notifications.markRead', e);
    }
  }

  /// Null when done, otherwise the message to show.
  Future<String?> markAllRead() async {
    if (isMarkingAll.value) return null;
    isMarkingAll.value = true;
    try {
      await Api.post('/trainee/notifications/read-all', {});
      _readNow.addAll(_copies.values.expand((c) => c).map((e) => e.id));
      _serverUnread.value = 0;
      return null;
    } catch (e) {
      Api.report('Notifications.markAllRead', e);
      return Api.message(e);
    } finally {
      isMarkingAll.value = false;
    }
  }
}
