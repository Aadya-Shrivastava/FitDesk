import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:gymtrainee/main.dart';
import 'package:gymtrainee/widgets/routes/page_constants.dart';

import 'helpers.dart';

void main() {
  setUp(setUpApp);

  testWidgets('starts on the splash screen, then asks a new user to log in', (tester) async {
    GetStorage().write('login', false);
    await tester.pumpWidget(const MyApp());
    expect(find.text('FITDESK'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(seconds: 1));
    expect(Get.currentRoute, RouteName.signin);
    await settleFonts(tester);
  });
}
