import 'dart:typed_data';

import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:gymadmin/Model/parse_utils.dart';
import 'package:gymadmin/Model/progressmodel.dart';
import 'package:gymadmin/widgets/api_client.dart';
import 'package:gymadmin/widgets/photo_tools.dart';

class ProgressController extends GetxController {
  ProgressController(this.memberId);
  final int memberId;
  String get _path => '/staff/members/$memberId/progress';

  final isLoading = false.obs;
  final error = ''.obs;
  final data = Rxn<ProgressData>();
  final selectedType = ''.obs;

  static String _day(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

  Future<void> fetchProgress() async {
    isLoading.value = true;
    error.value = '';
    try {
      final body = await Api.get(_path);
      final fresh = ProgressData.fromJson(asMap(asMap(body)?['data']) ?? {});
      if (!fresh.types.contains(selectedType.value)) {
        selectedType.value = fresh.types.firstOrNull ?? '';
      }
      data.value = fresh;
    } catch (e) {
      Api.report('Progress.fetch', e);
      error.value = Api.message(e);
    } finally {
      isLoading.value = false;
    }
  }

  // The actions below return null when done, otherwise the message to show.

  Future<String?> addValues(DateTime date, Map<String, double> values) => _run(() async {
        await Api.post(_path, {'date': _day(date), 'measurements': values});
        selectedType.value = values.keys.first;
      });

  Future<String?> addPhoto(Uint8List bytes, DateTime takenOn, String pose) async {
    final jpeg = await preparePhoto(bytes);
    if (jpeg == null) return 'This picture could not be read. Please choose another one.';
    return _run(() => Api.uploadJpeg('$_path/photos', 'photo', jpeg,
        {'taken_on': _day(takenOn), 'pose': pose}));
  }

  Future<String?> deletePhoto(ProgressPhoto photo) =>
      _run(() => Api.delete('/progress/photos/${photo.id}'));

  Future<String?> _run(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      Api.report('Progress', e);
      return Api.message(e);
    }
    await fetchProgress();
    return null;
  }
}
