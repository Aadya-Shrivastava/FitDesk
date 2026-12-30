import 'dart:async';
import 'dart:io';

import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:path_provider/path_provider.dart';

import 'package:gymadmin/Model/memberplanmodel.dart';
import 'package:gymadmin/Model/ownermodel.dart';
import 'package:gymadmin/Model/parse_utils.dart';
import 'package:gymadmin/controller/loaders.dart';
import 'package:gymadmin/widgets/api_client.dart';
import 'package:gymadmin/widgets/screen_kit.dart';

/// The enquiry QR. The last one stays on the phone until logout, so it opens
/// at once and without internet.
class EnquiryQrController extends GetxController {
  static const storageKey = 'enquiryQr';

  late final qr = Loader<EnquiryQr>(() async {
    final raw = dataOf(await Api.get('/gym-owner/enquiry-qr'));
    final fresh = EnquiryQr.fromJson(raw);
    if (fresh.svg.isEmpty) throw ApiException('The QR could not be loaded. Please try again.');
    await GetStorage().write(storageKey, raw);
    return fresh;
  });

  void open() {
    final saved = asMap(GetStorage().read(storageKey));
    if (saved != null) qr.data.value = EnquiryQr.fromJson(saved);
    qr.load();
  }

  /// The poster as a PDF in the temporary folder.
  static Future<File> poster() async {
    final bytes = await Api.download('/gym-owner/enquiry-qr/poster');
    if (bytes.length < 5 || String.fromCharCodes(bytes.take(4)) != '%PDF') {
      throw ApiException('The poster could not be opened. Please try again.');
    }
    final dir = await getTemporaryDirectory();
    return File('${dir.path}/enquiry-qr-poster.pdf').writeAsBytes(bytes, flush: true);
  }
}

class OverviewController extends GetxController {
  final overview =
      Loader(() async => Overview.fromJson(dataOf(await Api.get('/gym-owner/overview'))));

  @override
  void onInit() {
    super.onInit();
    overview.load();
  }

  static void refreshIfOpen() {
    if (Get.isRegistered<OverviewController>()) Get.find<OverviewController>().overview.load();
  }
}

/// The check-in QR at the reception. The code changes, so an old one is never
/// left on the screen.
class BranchQrController extends GetxController {
  BranchQrController(this.branchId);
  final int branchId;

  late final qr = Loader(
      () async => BranchQr.fromJson(dataOf(await Api.get('/gym-owner/branches/$branchId/qr'))));
  Timer? _timer;
  bool _closed = false;

  Future<void> refreshNow() async {
    _timer?.cancel();
    await qr.load();
    if (_closed) return;
    final failed = qr.error.value.isNotEmpty;
    if (failed) qr.data.value = null; // it has expired
    _timer?.cancel();
    _timer = Timer(Duration(seconds: failed ? 15 : qr.data.value!.refreshIn), refreshNow);
  }

  void close() {
    _closed = true;
    _timer?.cancel();
  }
}

/// Membership actions of a gym owner on one member.
class MemberActionsController extends GetxController {
  MemberActionsController(this.memberId);
  final int memberId;
  String get _path => '/gym-owner/trainees/$memberId';

  late final membership = Loader(() async {
    final data = dataOf(await Api.get('$_path/membership'));
    return MembershipInfo.fromJson(asMap(data['membership']) ?? data);
  });

  // The actions return null when done, otherwise the message to show.

  Future<String?> freeze(DateTime from, DateTime to, String reason) => _run('freeze',
      {'from_date': apiDate(from), 'to_date': apiDate(to), 'reason': reason});

  Future<String?> unfreeze() => _run('unfreeze', {});

  Future<PlanChange> previewPlan(int planId) async => PlanChange.fromJson(
      dataOf(await Api.post('$_path/change-plan', {'membership_plan': planId, 'preview': true})));

  Future<String?> changePlan(int planId) => _run('change-plan', {'membership_plan': planId});

  Future<String?> transfer(int toMember, num charge) =>
      _run('transfer', {'to_member_id': toMember, 'charge': charge});

  Future<String?> _run(String action, Map<String, dynamic> body) async {
    final problem = await Api.attempt('Member.$action', () => Api.post('$_path/$action', body));
    if (problem == null) {
      OverviewController.refreshIfOpen();
      await membership.load();
    }
    return problem;
  }
}

class PlanChange {
  final double price, credit, payable;
  PlanChange.fromJson(Map<String, dynamic> j)
      : price = asDouble(j['price']) ?? 0,
        credit = asDouble(j['credit']) ?? 0,
        payable = asDouble(j['payable']) ?? 0;
}

/// id -> name of the plans or categories, all pages.
Future<Map<int, String>> ownerChoices(String what) async {
  final out = <int, String>{};
  for (var page = 1; page <= 20; page++) {
    final p = PageOf.parse(await Api.get('/gym-owner/$what?page=$page'), [what], (m) => m);
    for (final m in p.items) {
      final id = asInt(m['id']);
      if (id != null) out[id] = asText(m['title'] ?? m['name']) ?? '#$id';
    }
    if (page >= p.lastPage) break;
  }
  return out;
}

