import 'dart:convert';
import 'dart:math';

import 'package:get/get.dart';

import 'package:gymadmin/Model/broadcastmodel.dart';
import 'package:gymadmin/Model/ownermodel.dart';
import 'package:gymadmin/Model/parse_utils.dart';
import 'package:gymadmin/controller/loaders.dart';
import 'package:gymadmin/widgets/api_client.dart';
import 'package:gymadmin/widgets/session.dart';

/// Owner and super admin send notifications the same way, at two addresses.
String get _base => Session.mode == AppMode.admin ? '/admin/broadcasts' : '/gym-owner/broadcasts';

/// Random (version 4) UUID.
String newUuid() {
  final r = Random.secure();
  final b = List.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final h = b.map((v) => v.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
      '${h.substring(16, 20)}-${h.substring(20)}';
}

/// Finds people by name, for sending to some of them or for a transfer.
Future<List<Person>> searchPeople(String text) async => Api.findList(
    await Api.get(Uri(path: '$_base/users', queryParameters: {'search': text}).toString()),
    const ['users', 'members', 'people']).map(Person.fromJson).where((p) => p.id != null).toList();

class BroadcastsController extends GetxController {
  final list = PagedLoader<Broadcast>((page) async => PageOf.parse(
      await Api.get('$_base?page=$page'), const ['broadcasts'], Broadcast.fromJson));
}

class BroadcastFormController extends GetxController {
  final options = Loader(
      () async => BroadcastOptions.fromJson(dataOf(await Api.get('$_base/options'))));

  final audience = Rxn<Audience>();
  final days = 7.obs;
  final picked = RxnInt(); // plan, branch, trainer or gym
  final people = <Person>[].obs;

  String _sentAs = '', _requestId = '';

  void choose(Audience? a) {
    audience.value = a;
    picked.value = null;
    people.clear();
  }

  /// What is still missing, or null when the audience is complete.
  String? get missing {
    final a = audience.value;
    if (a == null) return 'Choose who gets it.';
    return switch (a.needs) {
      null => null,
      'days' => days.value < 1 ? 'Enter the number of days.' : null,
      'user_ids' => people.isEmpty ? 'Choose at least one person.' : null,
      _ => picked.value == null ? 'Choose one from the list.' : null,
    };
  }

  Map<String, dynamic> get target {
    final a = audience.value!;
    return {
      'audience': a.key,
      ...switch (a.needs) {
        null => const <String, dynamic>{},
        'days' => {'days': days.value},
        'user_ids' => {'user_ids': [for (final p in people) p.id]},
        final key => {key: picked.value},
      },
    };
  }

  Future<BroadcastPreview> preview() async =>
      BroadcastPreview.fromJson(dataOf(await Api.post('$_base/preview', target)));

  /// Null when accepted. The same notification keeps its id when it is sent
  /// again after an error, so nobody gets it twice.
  Future<String?> send(String title, String message) => Api.attempt('Broadcast.send', () async {
        final body = {...target, 'title': title, 'message': message};
        final text = json.encode(body);
        if (text != _sentAs) {
          _sentAs = text;
          _requestId = newUuid();
        }
        await Api.post(_base, {...body, 'request_id': _requestId});
        _sentAs = ''; // the next one is a new notification
      });
}
