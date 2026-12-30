import 'package:get/get.dart';

import 'package:gymadmin/Model/leadmodel.dart';
import 'package:gymadmin/Model/parse_utils.dart';
import 'package:gymadmin/controller/loaders.dart';
import 'package:gymadmin/controller/ownercontroller.dart';
import 'package:gymadmin/widgets/api_client.dart';
import 'package:gymadmin/widgets/screen_kit.dart';

class LeadsController extends GetxController {
  /// A status, "due" for follow-ups due today or earlier, or empty for all.
  LeadsController([String start = '']) : filter = start.obs;

  final RxString filter;
  String _search = '';

  late final list = PagedLoader<Lead>((page) async => PageOf.parse(
      await Api.get(Uri(path: '/gym-owner/leads', queryParameters: {
        if (filter.value == 'due') 'due': '1' else if (filter.value.isNotEmpty) 'status': filter.value,
        if (_search.isNotEmpty) 'search': _search,
        'per_page': '30',
        'page': '$page',
      }).toString()),
      const ['leads'],
      Lead.fromJson));

  /// "New (3)"
  Map<String, String> get filters {
    final counts = asMap(list.extra['counts']) ?? {};
    return {
      '': 'All',
      'due': 'Follow-up due',
      for (final e in leadStatuses.entries)
        e.key: asInt(counts[e.key]) == null ? e.value : '${e.value} (${asInt(counts[e.key])})',
    };
  }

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

class LeadController extends GetxController {
  LeadController(this.id);
  final int id;

  late final lead = Loader(() async => Lead.fromAnswer(await Api.get('/gym-owner/leads/$id')));

  // The actions return null when done, otherwise the message to show.

  static Future<String?> add(Map<String, dynamic> fields) =>
      _run('Lead.add', () => Api.post('/gym-owner/leads', fields));

  /// Sends the whole lead with [changes] on top, so nothing gets emptied.
  static Future<String?> save(Lead l, Map<String, dynamic> changes) =>
      _run('Lead.save', () => Api.put('/gym-owner/leads/${l.id}', {
            'name': l.name,
            'phone': l.phone,
            'email': l.email,
            'source': l.source,
            'interest': l.interest,
            'status': l.status,
            'trial_date': _date(l.trialDate),
            'follow_up_date': _date(l.followUpDate),
            ...changes,
          }));

  static String? _date(String? raw) => raw == null || raw.length < 10 ? raw : raw.substring(0, 10);

  Future<String?> change(Map<String, dynamic> changes) async {
    final problem = await save(lead.data.value!, changes);
    if (problem == null) await lead.load();
    return problem;
  }

  Future<String?> addNote(String note, DateTime? followUp) async {
    final problem = await _run('Lead.note', () => Api.post('/gym-owner/leads/$id/notes', {
          'note': note,
          if (followUp != null) 'follow_up_date': apiDate(followUp),
        }));
    if (problem == null) await lead.load();
    return problem;
  }

  Future<String?> delete() => _run('Lead.delete', () => Api.delete('/gym-owner/leads/$id'));

  static Future<String?> convert(int id, Map<String, dynamic> fields) =>
      _run('Lead.convert', () => Api.post('/gym-owner/leads/$id/convert', fields));

  static Future<String?> _run(String where, Future<dynamic> Function() call) async {
    final problem = await Api.attempt(where, call);
    if (problem == null) OverviewController.refreshIfOpen();
    return problem;
  }
}
