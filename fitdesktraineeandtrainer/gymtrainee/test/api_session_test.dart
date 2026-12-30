import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:get_storage/get_storage.dart';
import 'package:gymtrainee/widgets/api_client.dart';
import 'package:gymtrainee/widgets/session.dart';

import 'helpers.dart';

Future<ApiException> failure(Future<dynamic> call) async {
  try {
    await call;
  } on ApiException catch (e) {
    return e;
  }
  fail('expected an ApiException');
}

void main() {
  setUp(setUpApp);

  test('sends the bearer token', () async {
    onRequest((_) => jsonResponse({'success': true, 'data': []}));
    await Api.get('/trainee/fees');
    expect(sent.single.headers['Authorization'], 'Bearer test-token');
    expect(sent.single.url.toString(),
        'https://fitdesk.theapexinnovation.com/api/v1/trainee/fees');
  });

  test('422 keeps the message for the user and the reason for logic', () async {
    onRequest((_) => jsonResponse(
        {'success': false, 'message': 'You are 900 m away.', 'reason': 'too_far'}, 422));
    final e = await failure(Api.post('/check-in/scan', {}));
    expect((e.message, e.reason, e.statusCode), ('You are 900 m away.', 'too_far', 422));
    expect(e.isTemporary, isFalse);
  });

  test('success:false in a 200 answer is a failure', () async {
    onRequest((_) => jsonResponse({'success': false, 'message': 'No.'}));
    expect((await failure(Api.get('/trainee/fees'))).message, 'No.');
  });

  test('403 on a gym module means not available, elsewhere the server message', () async {
    onRequest((_) => jsonResponse({'success': false, 'message': 'Forbidden here'}, 403));
    expect((await failure(Api.get('/trainee/events'))).message, Api.notAvailable);
    expect((await failure(Api.get('/trainee/fees'))).message, 'Forbidden here');
  });

  test('429 asks to wait a minute; 429, 500 and offline are temporary', () async {
    onRequest((_) => jsonResponse({'message': 'Too Many Attempts.'}, 429));
    final limited = await failure(Api.get('/trainee/fees'));
    expect(limited.message, contains('wait a minute'));
    expect(limited.isTemporary, isTrue);
    onRequest((_) => jsonResponse({}, 500));
    expect((await failure(Api.get('/trainee/fees'))).isTemporary, isTrue);
    onRequest((_) => throw const SocketException('offline'));
    final offline = await failure(Api.get('/trainee/fees'));
    expect(offline.message, contains('No internet'));
    expect(offline.isTemporary, isTrue);
  });

  test('a wrong password shows the server message, not "session expired"', () async {
    onRequest((_) => jsonResponse({'success': false, 'message': 'Wrong password.'}, 401));
    final e = await failure(Api.post('/auth/login', {}, sessionCall: true));
    expect(e.message, 'Wrong password.');
    expect(Session.isLoggedIn, isTrue);
  });

  test('moves a token from the old plain storage to secure storage', () async {
    await GetStorage().write('token', 'old-token');
    Session.resetCache();
    expect(await Session.token(), 'old-token');
    expect(GetStorage().read('token'), isNull);
    Session.resetCache();
    expect(await Session.token(), 'old-token');
  });

  test('logout tells the server and clears the phone even when offline', () async {
    final keep = Session.memberKey('pendingPayments');
    await GetStorage().write(keep, 'x');
    onRequest((_) => throw const SocketException('offline'));
    await Session.logout();
    expect(sent.single.url.path, endsWith('/auth/logout'));
    expect(await Session.token(), '');
    expect(Session.isLoggedIn, isFalse);
    expect(GetStorage().read('userJson'), isNull);
    expect(GetStorage().read(keep), 'x'); // unconfirmed payments must survive
  });
}
