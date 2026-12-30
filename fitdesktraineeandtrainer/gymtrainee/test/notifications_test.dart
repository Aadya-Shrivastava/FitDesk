import 'package:flutter_test/flutter_test.dart';
import 'package:gymtrainee/controller/notificationcontroller.dart';
import 'package:gymtrainee/widgets/push/push_service.dart';
import 'package:gymtrainee/widgets/routes/page_constants.dart';

import 'helpers.dart';

Map<String, dynamic> note(int id, String title, {bool read = false, String? module}) => {
      'id': id,
      'module': module,
      'title': title,
      'message': 'm',
      'data': [],
      'is_read': read,
      'created_at': '2026-12-0$id 10:00:00',
    };

void main() {
  setUp(setUpApp);

  test('each module opens its screen', () {
    for (final m in ['fee_due', 'fee_created', 'fee_paid', 'fee_receipt']) {
      expect(PushService.routeFor(m), RouteName.viewfees);
    }
    expect(PushService.routeFor('membership_expiry'), RouteName.membership);
    expect(PushService.routeFor('membership_expired'), RouteName.membership);
    expect(PushService.routeFor('workout_created'), RouteName.viewworkout);
    expect(PushService.routeFor('announcement'), RouteName.notifications);
    expect(PushService.routeFor(null), RouteName.notifications);
  });

  test('push token body', () async {
    onRequest((_) => jsonResponse({'success': true}));
    await PushService.sendToken('abc', platform: 'android', deviceName: 'Pixel 8');
    expect(sent.single.url.path, endsWith('/trainee/push-token'));
    expect(sentBody(),
        {'device_token': 'abc', 'platform': 'android', 'device_name': 'Pixel 8'});
  });

  test('uses the server unread count and marks every copy read', () async {
    onRequest((r) => r.method == 'GET'
        ? jsonResponse({
            'success': true,
            'data': {
              'notifications': [
                note(1, 'Fee due', module: 'fee_due'),
                note(2, 'Fee due', module: 'fee_due'),
                note(3, 'Holiday', read: true),
              ],
              'unread_count': 7,
            }
          })
        : jsonResponse({'success': true}));
    final c = NotificationController();
    await c.fetchNotifications();
    expect(c.items.length, 2);
    expect(c.unreadCount, 7);

    final fee = c.items.firstWhere((n) => n.title == 'Fee due');
    expect(fee.module, 'fee_due');
    expect(c.isUnread(fee), isTrue);
    sent.clear();
    await c.markRead(fee);
    expect(sent.map((r) => r.url.pathSegments.reversed.take(2).toList()),
        unorderedEquals([['read', '1'], ['read', '2']]));
    expect(c.isUnread(fee), isFalse);
    expect(c.unreadCount, 5);

    expect(await c.markAllRead(), isNull);
    expect(sent.last.url.path, endsWith('/trainee/notifications/read-all'));
    expect(c.unreadCount, 0);
  });

  test('mark all read reports a failure and keeps the badge', () async {
    onRequest((_) => jsonResponse({'message': 'Slow down'}, 429));
    final c = NotificationController();
    expect(await c.markAllRead(), contains('wait a minute'));
    expect(c.isMarkingAll.value, isFalse);
  });
}
