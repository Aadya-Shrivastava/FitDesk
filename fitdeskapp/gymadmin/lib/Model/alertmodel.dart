import 'parse_utils.dart';

/// GET /staff/alerts and /admin/alerts
class AlertList {
  final int unread;
  final List<AlertItem> alerts;

  AlertList.fromJson(Map<String, dynamic> j)
      : unread = asInt(j['unread']) ?? 0,
        alerts = asMaps(j['alerts']).map(AlertItem.fromJson).toList();
}

class AlertItem {
  final String title, message, module;
  final Map<String, dynamic> data;
  final bool isRead;
  final String? createdAt;

  AlertItem.fromJson(Map<String, dynamic> j)
      : title = asText(j['title']) ?? 'Notification',
        message = asText(j['message']) ?? '',
        module = asText(j['module']) ?? '',
        data = asMap(j['data']) ?? {},
        isRead = asBool(j['is_read']) ?? false,
        createdAt = asText(j['created_at']);
}
