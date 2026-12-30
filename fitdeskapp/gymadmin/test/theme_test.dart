import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_storage/get_storage.dart';
import 'package:gymadmin/main.dart';
import 'package:gymadmin/theme/app_palette.dart';

import 'helpers.dart';

double contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return ((x > y ? x : y) + 0.05) / ((x > y ? y : x) + 0.05);
}

void main() {
  setUp(setUpApp);
  tearDown(() => AppPalette.isDark = true);

  test('text and status colours are readable in light mode', () {
    AppPalette.isDark = false;
    for (final c in [
      AppPalette.textPrimary,
      AppPalette.textSecondary,
      AppPalette.textFaint,
      AppPalette.secondary,
      AppPalette.success,
      AppPalette.warning,
      AppPalette.error,
    ]) {
      expect(contrast(c, AppPalette.surface), greaterThanOrEqualTo(4.5), reason: '$c');
    }
    expect(contrast(AppPalette.onPrimary, AppPalette.primary), greaterThanOrEqualTo(4.5));
  });

  testWidgets('follows the phone, also while the app is open', (tester) async {
    GetStorage().write('login', false);
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    Color page() => tester.widget<Scaffold>(find.byType(Scaffold).last).backgroundColor!;

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpWidget(const MyApp());
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(seconds: 1));
    await settleFonts(tester);
    expect(page(), const Color(0xFF000000));

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await settleFonts(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(page(), const Color(0xFFF6F5FA));
    expect(Theme.of(tester.element(find.byType(Scaffold).last)).brightness, Brightness.light);
    await settleFonts(tester);
  });
}
