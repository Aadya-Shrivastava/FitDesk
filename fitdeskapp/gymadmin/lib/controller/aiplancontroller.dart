import 'package:get/get.dart';

import 'package:gymadmin/Model/aiplanmodel.dart';
import 'package:gymadmin/Model/parse_utils.dart';
import 'package:gymadmin/controller/loaders.dart';
import 'package:gymadmin/controller/staffcontroller.dart';
import 'package:gymadmin/widgets/api_client.dart';
import 'package:gymadmin/widgets/screen_kit.dart';

Future<PageOf<AiPlan>> _plans(Map<String, String> query) async => PageOf.parse(
    await Api.get(Uri(path: '/staff/ai-plans', queryParameters: query).toString()),
    const ['plans', 'ai_plans'],
    AiPlan.fromJson);

class AiPlansController extends GetxController {
  AiPlansController({this.memberId});
  final int? memberId;
  final status = 'draft'.obs;

  late final list = PagedLoader<AiPlan>((page) => _plans({
        'status': status.value,
        if (memberId != null) 'member_id': '$memberId',
        'page': '$page',
      }));

  void setStatus(String s) {
    if (s == status.value) return;
    status.value = s;
    list.reload(clear: true);
  }

  // Null when done, otherwise the message to show.

  /// Sends [edited] only when the trainer changed something.
  static Future<String?> approve(AiPlan p, DateTime start, DateTime end,
          {Map<String, dynamic>? edited}) =>
      Api.attempt('AiPlan.approve', () async {
        await Api.post('/staff/ai-plans/${p.id}/approve', {
          'start_date': apiDate(start),
          'end_date': apiDate(end),
          'plan': ?edited,
        });
        StaffHomeController.refreshIfOpen();
      });

  static Future<String?> reject(AiPlan p) => Api.attempt('AiPlan.reject', () async {
        await Api.post('/staff/ai-plans/${p.id}/reject', {});
        StaffHomeController.refreshIfOpen();
      });
}

/// Asks the server to write a plan. This can take over a minute, and an answer
/// can get lost while the plan is still made, so nothing is retried by itself.
class AiPlanCreateController extends GetxController {
  AiPlanCreateController(this.memberId);
  final int memberId;

  static const timeout = Duration(seconds: 180);

  final sending = false.obs;
  final error = ''.obs;

  /// After a lost answer the list must be looked at before trying again.
  final mustCheck = false.obs;
  Set<int> _known = {};

  Future<Set<int>> _draftIds() async =>
      (await _drafts()).map((p) => p.id).toSet();
  Future<List<AiPlan>> _drafts() async =>
      (await _plans({'status': 'draft', 'member_id': '$memberId'})).items;

  /// The new plan, or null with [error] filled in.
  Future<AiPlan?> create(Map<String, dynamic> fields) async {
    if (sending.value) return null;
    sending.value = true;
    error.value = '';
    var asked = false;
    try {
      _known = await _draftIds();
      asked = true;
      final body = await Api.post('/staff/ai-plans', {'member_id': memberId, ...fields},
          timeout: timeout);
      StaffHomeController.refreshIfOpen();
      return planIn(body) ?? await _newest();
    } on ApiException catch (e) {
      // No answer or a gateway timeout: the server may still have made the plan.
      if (asked && (e.statusCode == null || (e.statusCode == 504 && e.reason == null))) {
        mustCheck.value = true;
        return await _look();
      }
      error.value = e.message;
    } catch (e) {
      Api.report('AiPlan.create', e);
      error.value = Api.message(e);
    } finally {
      sending.value = false;
    }
    return null;
  }

  /// The plan inside an answer, wherever the server put it.
  static AiPlan? planIn(dynamic body) {
    final data = dataOf(body);
    for (final m in [data, asMap(data['plan']), asMap(data['ai_plan'])].nonNulls) {
      if (asInt(m['id']) == null) continue;
      final plan = AiPlan.fromJson(m);
      if (plan.plan.isNotEmpty) return plan;
    }
    return null;
  }

  Future<AiPlan?> _newest() async =>
      (await _drafts()).firstWhereOrNull((p) => !_known.contains(p.id));

  /// Looks for the plan after a lost answer.
  Future<AiPlan?> checkList() async {
    if (sending.value) return null;
    sending.value = true;
    try {
      return await _look();
    } finally {
      sending.value = false;
    }
  }

  Future<AiPlan?> _look() async {
    try {
      final found = await _newest();
      mustCheck.value = false;
      if (found == null) {
        error.value = 'No answer came back and the plan is not in your list yet. '
            'Wait a minute and check the list, or try again.';
      }
      return found;
    } catch (e) {
      error.value = 'No answer came back. Check your list before you try again. ${Api.message(e)}';
      return null;
    }
  }
}
