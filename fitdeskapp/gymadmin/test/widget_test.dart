import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:gymadmin/controller/logincontroller.dart';
import 'package:gymadmin/view/trainer_home.dart';
import 'package:gymadmin/view/dashboard.dart';
import 'package:gymadmin/widgets/api_client.dart';
import 'package:gymadmin/widgets/push/push_service.dart';
import 'package:gymadmin/widgets/routes/page_constants.dart';
import 'package:gymadmin/widgets/session.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'helpers.dart';

void main() {
  tearDown(Get.reset);

  Future<String> login(String type) {
    onRequest((r) => switch (r.url.path) {
          '/api/v1/auth/login' => jsonResponse({
              'success': true,
              'data': {
                'token': '1|abc',
                'user': {'id': '65', 'name': 'Khyati', 'type': type, 'is_active': true}
              }
            }),
          _ => jsonResponse({'success': true}),
        });
    return Loginscreencontroller().signIn('a@b.in', 'secret');
  }

  test('every kind of account gets its own home', () async {
    await setUpApp();
    await GetStorage().write('login', false);
    expect(await login('trainer'), RouteName.trainerHome);
    expect(Session.mode, AppMode.trainer);
    expect(GetStorage().read('token'), isNull, reason: 'the token belongs in secure storage');
    expect(await Session.token(), '1|abc');
    expect(await login('owner'), RouteName.dashboard);
    expect(await login('super admin'), RouteName.adminHome);
    expect(Session.mode, AppMode.admin);
  });

  test('members and unknown roles are logged out again', () async {
    await setUpApp();
    await GetStorage().write('login', false);
    await expectLater(login('trainee'),
        throwsA(isA<ApiException>().having((e) => e.message, 'message', 'Please use the FitDesk member app.')));
    expect(sent.last.url.path, '/api/v1/auth/logout');
    expect(Session.isLoggedIn, isFalse);
    expect(await Session.token(), '');
    await expectLater(login('receptionist'), throwsA(isA<ApiException>()));
    expect(Session.mode, isNull);
  });

  test('an old login moves its token and password out of plain storage', () async {
    await setUpApp();
    final box = GetStorage();
    await box.write('token', 'old');
    await box.write('rememberMe', true);
    await box.write('email', 'a@b.in');
    await box.write('password', 'secret');
    expect(await Session.token(), 'old');
    expect(await Session.remembered(), ('a@b.in', 'secret'));
    expect(box.read('token'), isNull);
    expect(box.read('password'), isNull);
    onRequest((_) => jsonResponse({'success': true}));
    await Session.logout();
    expect(await Session.remembered(), ('a@b.in', 'secret'), reason: 'remember me survives logout');
  });

  test('the push token goes to the right address', () async {
    await setUpApp(type: 'trainer');
    onRequest((_) => jsonResponse({'success': true}));
    await PushService.sendToken('t', platform: 'android', deviceName: 'Pixel 8');
    expect(sent.last.url.path, '/api/v1/staff/push-token');
    expect(sentBody(), {'device_token': 't', 'platform': 'android', 'device_name': 'Pixel 8'});
    await GetStorage().write('userType', 'super admin');
    await PushService.sendToken('t', platform: 'ios', deviceName: 'iPhone');
    expect(sent.last.url.path, '/api/v1/admin/push-token');
  });

  testWidgets('a trainer opens the trainer home and never calls the owner API', (tester) async {
    await tester.runAsync(() => setUpApp(type: 'trainer'));
    onRequest((r) => switch (r.url.path) {
          '/api/v1/staff/home' => jsonResponse({
              'data': {
                'my_attendance': null,
                'members': {'total': '12', 'expiring': 2},
                'classes_today': [],
                'ai_drafts': 1
              }
            }),
          '/api/v1/staff/alerts' => jsonResponse({
              'data': {'unread': 4, 'alerts': []}
            }),
          _ => throw StateError('${r.url}'),
        });
    await pumpApp(tester);
    expect(find.byType(TrainerHomeView), findsOneWidget);
    expect(find.text('Not checked in yet'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('4'), findsOneWidget); // the bell
    expect(sent.any((r) => r.url.path.contains('gym-owner')), isFalse);
  });

  testWidgets('an owner still gets the dashboard', (tester) async {
    await tester.runAsync(setUpApp);
    onRequest((_) => jsonResponse({'data': {'unread': 0, 'alerts': []}}));
    // The older screens use package:http directly, not Api.
    final old = MockClient((_) async => jsonResponse({
          'success': true,
          'data': {
            'stats': {'total_trainers': 2, 'total_trainees': 9},
            'analysis_report': {'income': [1, 2], 'expense': [1, 1]},
            'subscription': {'name': 'Pro'},
          }
        }));
    await http.runWithClient(() => pumpApp(tester, height: 2200), () => old);
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.text('9'), findsOneWidget);
    for (final t in ['Quick Actions', 'Enquiry QR', 'Today', 'Leads', 'Notify', 'WhatsApp']) {
      expect(find.text(t), findsOneWidget, reason: t);
    }
  });
}
