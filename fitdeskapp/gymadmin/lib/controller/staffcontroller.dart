import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:gymadmin/Model/parse_utils.dart';
import 'package:gymadmin/Model/staffmodel.dart';
import 'package:gymadmin/controller/loaders.dart';
import 'package:gymadmin/widgets/api_client.dart';

class StaffHomeController extends GetxController {
  final home = Loader(() async => StaffHome.fromJson(dataOf(await Api.get('/staff/home'))));

  @override
  void onInit() {
    super.onInit();
    home.load();
  }

  static void refreshIfOpen() {
    if (Get.isRegistered<StaffHomeController>()) Get.find<StaffHomeController>().home.load();
  }
}

/// Filters of the member list. The empty one shows everybody.
const memberFilters = {
  '': 'All',
  'active': 'Active',
  'expiring': 'Ending soon',
  'expired': 'Expired',
  'not_coming': 'Not coming',
};

class StaffMembersController extends GetxController {
  StaffMembersController([String start = '']) : filter = start.obs;

  final RxString filter;
  String _search = '';

  late final list = PagedLoader<StaffMember>((page) async => PageOf.parse(
      await Api.get(Uri(path: '/staff/members', queryParameters: {
        if (filter.value.isNotEmpty) 'filter': filter.value,
        if (_search.isNotEmpty) 'search': _search,
        'per_page': '30',
        'page': '$page',
      }).toString()),
      const ['members'],
      StaffMember.fromJson));

  void setFilter(String f) {
    if (f == filter.value) return;
    filter.value = f;
    list.reload(clear: true);
  }

  void search(String text) {
    _search = text;
    list.reload(clear: true);
  }
}

/// Something that is shown one month at a time.
class MonthController<T> extends GetxController {
  MonthController(this._fetch);
  final Future<T> Function(String month) _fetch;

  final month = DateTime(DateTime.now().year, DateTime.now().month).obs;
  late final loader = Loader<T>(() => _fetch(DateFormat('yyyy-MM').format(month.value)));

  void show(DateTime m) {
    month.value = DateTime(m.year, m.month);
    loader.reset(); // never show one month's numbers under another month
    loader.load();
  }
}

MonthController<WorkMonth> workMonths() => MonthController(
    (m) async => WorkMonth.fromJson(dataOf(await Api.get('/staff/attendance?month=$m'))));

MonthController<List<PayRow>> payMonths() => MonthController(
    (m) async => PayRow.listFrom(await Api.get('/staff/trainer-pay?month=$m')));
