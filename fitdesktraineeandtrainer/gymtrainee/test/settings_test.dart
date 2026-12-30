import 'package:flutter_test/flutter_test.dart';
import 'package:gymtrainee/controller/settingscontroller.dart';

import 'helpers.dart';

void main() {
  setUp(setUpApp);

  test('on by default, sends opt_in and remembers the choice', () async {
    onRequest((_) => jsonResponse({'success': true}));
    final c = SettingsController();
    expect(c.whatsapp.value, isTrue);
    expect(await c.setWhatsapp(false), isNull);
    expect(sent.single.url.path, endsWith('/trainee/whatsapp'));
    expect(sentBody(), {'opt_in': false});
    expect(SettingsController().whatsapp.value, isFalse);
  });

  test('a failure puts the switch back', () async {
    onRequest((_) => jsonResponse({}, 500));
    final c = SettingsController();
    expect(await c.setWhatsapp(false), contains('Server error'));
    expect(c.whatsapp.value, isTrue);
    expect(SettingsController().whatsapp.value, isTrue);
  });
}
