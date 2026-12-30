import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:gymadmin/main.dart';
import 'package:gymadmin/widgets/api_client.dart';
import 'package:gymadmin/widgets/session.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Requests the app made since [setUpApp].
final sent = <http.Request>[];

/// Fresh storage, a logged-in user (a gym owner unless told otherwise) and no real network.
Future<void> setUpApp({String type = 'owner'}) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  _serveFonts();
  Get.testMode = true;
  final dir = await Directory.systemTemp.createTemp('gymadmin_test');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'), (_) async => dir.path);
  FlutterSecureStorage.setMockInitialValues({'token': 'test-token'});
  Session.resetCache();
  await GetStorage.init();
  await GetStorage().erase();
  await GetStorage().write('login', true);
  await GetStorage().write('userId', '65');
  await GetStorage().write('userName', 'Khyati');
  await GetStorage().write('userType', type);
  await GetStorage().write('hasSeenAppTour', true);
  Api.debugErrors = false; // no snackbars without a screen
  sent.clear();
  onRequest((r) => throw StateError('Unexpected request: ${r.method} ${r.url}'));
}

void onRequest(http.Response Function(http.Request r) handler) {
  Api.client = MockClient((r) async {
    sent.add(r);
    return handler(r);
  });
}

/// Font loading is real async work: let it finish, then redraw.
Future<void> settleFonts(WidgetTester tester) async {
  // New text can ask for another weight, so go round until nothing is left.
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(() async {
      await GoogleFonts.pendingFonts();
      await Future<void>.delayed(const Duration(milliseconds: 30));
    });
    await tester.pump();
  }
}

http.Response jsonResponse(Object body, [int status = 200]) =>
    http.Response.bytes(utf8.encode(json.encode(body)), status,
        headers: {'content-type': 'application/json; charset=utf-8'});

Map<String, dynamic> sentBody([int index = 0]) =>
    Map<String, dynamic>.from(json.decode(sent[index].body) as Map);

/// Poppins is downloaded at runtime, which tests can't do. Pretend it is
/// bundled and serve Flutter's own Roboto for every weight.
void _serveFonts() {
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final flutterRoot = Platform.environment['FLUTTER_ROOT']!;
  final roboto =
      File('$flutterRoot/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf').readAsBytesSync();
  const weights = ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold', 'Black', 'Light'];
  final manifest = {
    for (final w in weights)
      'google_fonts/Poppins-$w.ttf': [
        {'asset': 'google_fonts/Poppins-$w.ttf'}
      ],
  };
  messenger.setMockMessageHandler('flutter/assets', (message) async {
    final key = Uri.decodeFull(utf8.decode(message!.buffer.asUint8List(
        message.offsetInBytes, message.lengthInBytes)));
    if (key == 'AssetManifest.bin') return const StandardMessageCodec().encodeMessage(manifest);
    if (key.startsWith('google_fonts/')) return ByteData.sublistView(roboto);
    final file = File('build/unit_test_assets/$key');
    return file.existsSync() ? ByteData.sublistView(file.readAsBytesSync()) : null;
  });
}

/// A page on a phone-sized screen, with the app's theme and size setup.
Future<void> pumpApp(WidgetTester tester, {Widget? home, double height = 844}) async {
  tester.view.physicalSize = Size(390, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  if (home == null) {
    await tester.pumpWidget(const MyApp());
    await tester.pump(const Duration(seconds: 4)); // splash
  } else {
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(480, 800),
      builder: (_, _) => GetMaterialApp(theme: ThemeData.dark(), home: home),
    ));
  }
  await settle(tester);
}

/// Lets answers arrive and screen changes finish.
Future<void> settle(WidgetTester tester) async {
  await settleFonts(tester);
  await tester.pump(const Duration(milliseconds: 600));
  await settleFonts(tester);
}

/// Waits until the short message at the bottom has closed again.
Future<void> closeMessage(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(seconds: 1));
  }
}
