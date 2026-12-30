import 'dart:math';
import 'dart:typed_data';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymtrainee/Model/progressmodel.dart';
import 'package:gymtrainee/controller/progresscontroller.dart';
import 'package:gymtrainee/view/progress.dart';
import 'package:gymtrainee/widgets/photo_tools.dart';
import 'package:image/image.dart' as img;

import 'helpers.dart';

final documented = {
  'series': {
    'Weight': [
      {'date': '2027-03-10', 'value': '78.5'},
      {'date': '2027-02-10', 'value': 82},
    ],
    'Waist': [
      {'date': '2027-02-10', 'value': 88}
    ],
  },
  'change': {'Weight': -3.5},
  'bmi': 25.6,
  'photos': [
    {
      'id': 1,
      'taken_on': '2027-03-10',
      'pose': 'front',
      'url': 'https://fitdesk.theapexinnovation.com/api/v1/progress/photos/1'
    }
  ],
};

void main() {
  setUp(setUpApp);

  test('parses strings and numbers and sorts by date', () {
    final d = ProgressData.fromJson(documented);
    expect(d.types, ['Weight', 'Waist']);
    expect(d.series['Weight']!.map((p) => p.value), [82, 78.5]);
    expect((d.changeOf('Weight'), d.changeOf('Waist'), d.bmi), (-3.5, null, 25.6));
    expect(withUnit('Weight', -3.5), '-3.5 kg');
    expect(withUnit('Fat', 18), '18%');
  });

  test('empty maps arrive as []', () {
    final d = ProgressData.fromJson({'series': [], 'change': [], 'bmi': null, 'photos': []});
    expect(d.isEmpty, isTrue);
    expect(d.types, isEmpty);
  });

  test('adding values sends the documented body and reloads', () async {
    onRequest((_) => jsonResponse({'success': true, 'data': documented}));
    final c = ProgressController();
    expect(await c.addValues(DateTime(2026, 12, 30), {'Weight': 78.5, 'Waist': 88}), isNull);
    expect(sentBody(), {
      'date': '2026-12-30',
      'measurements': {'Weight': 78.5, 'Waist': 88}
    });
    expect(sent.last.method, 'GET');
    expect(c.data.value!.photos.length, 1);
  });

  test('a rejected value shows the server message', () async {
    onRequest((_) => jsonResponse({'success': false, 'message': 'Weight is too high.'}, 422));
    expect(await ProgressController().addValues(DateTime.now(), {'Weight': 399}),
        'Weight is too high.');
  });

  test('photo upload is multipart with photo, taken_on and pose', () async {
    onRequest((_) => jsonResponse({'success': true, 'data': documented}));
    final jpeg = img.encodeJpg(img.Image(width: 20, height: 20));
    expect(await ProgressController().addPhoto(jpeg, DateTime(2026, 12, 30), 'side'), isNull);
    final r = sent.first;
    expect(r.headers['content-type'], startsWith('multipart/form-data'));
    expect(r.headers['Authorization'], 'Bearer test-token');
    final text = String.fromCharCodes(r.bodyBytes);
    expect(text, contains('name="photo"; filename="photo.jpg"'));
    expect(text, contains('2026-12-30'));
    expect(text, contains('side'));
  });

  test('delete uses the documented path', () async {
    onRequest((_) => jsonResponse({'success': true, 'data': documented}));
    await ProgressController()
        .deletePhoto(ProgressPhoto.fromJson({'id': 7, 'url': '', 'pose': 'front'}));
    expect((sent.first.method, sent.first.url.path), ('DELETE', '/api/v1/progress/photos/7'));
  });

  test('photos are brought under the limit, other files refused', () async {
    final random = Random(1);
    final noisy = img.Image(width: 900, height: 600);
    for (final p in noisy) {
      p.setRgb(random.nextInt(256), random.nextInt(256), random.nextInt(256));
    }
    final big = img.encodePng(noisy);
    const limit = 200 * 1024;
    expect(big.length, greaterThan(limit));
    final small = (await preparePhoto(big, limit: limit))!;
    expect(small.length, lessThan(limit));
    expect(small.sublist(0, 2), [0xFF, 0xD8]);
    expect(await preparePhoto(Uint8List.fromList([1, 2, 3, 4])), isNull);
  });

  test('the token only goes to our own server over https', () {
    expect(PrivatePhoto.isOwnServer('https://fitdesk.theapexinnovation.com/api/v1/progress/photos/1'),
        isTrue);
    expect(PrivatePhoto.isOwnServer('https://evil.example/photos/1'), isFalse);
    expect(PrivatePhoto.isOwnServer('http://fitdesk.theapexinnovation.com/x'), isFalse);
    expect(PrivatePhoto.isOwnServer('https://fitdesk.theapexinnovation.com.evil.example/x'), isFalse);
  });

  testWidgets('a chart for several values, only the number for one', (tester) async {
    final d = ProgressData.fromJson(documented);
    Future<void> show(String type) async {
      await tester.pumpWidget(
          MaterialApp(home: Scaffold(body: MeasurementCard(data: d, type: type))));
      await settleFonts(tester);
      await tester.pump(const Duration(seconds: 1));
    }

    await show('Weight');
    expect(find.byType(LineChart), findsOneWidget);
    expect(find.text('78.5 kg'), findsOneWidget);
    expect(find.text('-3.5 kg'), findsOneWidget);
    expect(find.text('25.6'), findsOneWidget);
    expect(find.text('10 Feb'), findsOneWidget);
    expect(find.text('10 Mar'), findsOneWidget);

    await show('Waist');
    expect(find.byType(LineChart), findsNothing);
    expect(find.text('88 cm'), findsOneWidget);
  });
}
