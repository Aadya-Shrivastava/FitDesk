import 'parse_utils.dart';

/// What an audience needs before it can be used.
class Audience {
  final String key, label;
  final String? needs;
  Audience.fromJson(Map<String, dynamic> j)
      : key = asText(j['key']) ?? '',
        label = asText(j['label']) ?? asText(j['key']) ?? '',
        needs = asText(j['needs']);
}

/// GET .../broadcasts/options
class BroadcastOptions {
  final List<Audience> audiences;

  /// needs -> id -> name, for the audiences that need one thing picked.
  final Map<String, Map<int, String>> choices;

  BroadcastOptions.fromJson(Map<String, dynamic> j)
      : audiences = asMaps(j['audiences']).map(Audience.fromJson).toList(),
        choices = {
          'plan_id': _names(j['plans']),
          'branch_id': _names(j['branches']),
          'trainer_id': _names(j['trainers']),
          'gym_id': _names(j['gyms']),
        };

  static Map<int, String> _names(dynamic v) => {
        for (final m in asMaps(v))
          if (asInt(m['id'] ?? m['gym_id']) case final id?)
            id: asText(m['name'] ?? m['title'] ?? m['label']) ?? '#$id'
      };
}

class BroadcastPreview {
  final int recipients;
  final int? withPush;
  final List<String> names;
  BroadcastPreview.fromJson(Map<String, dynamic> j)
      : recipients = asInt(j['recipients']) ?? 0,
        withPush = asInt(j['with_push']),
        names = asList(j['names']).map(asText).nonNulls.toList();
}

class Broadcast {
  final String title, message, status;
  final String? audience, createdAt;
  final int? recipients;
  Broadcast.fromJson(Map<String, dynamic> j)
      : title = asText(j['title']) ?? 'Notification',
        message = asText(j['message']) ?? '',
        status = (asText(j['status']) ?? 'queued').toLowerCase(),
        audience = asText(j['audience_label'] ?? j['audience']),
        createdAt = asText(j['created_at']),
        recipients = asInt(j['recipients'] ?? j['recipient_count'] ?? j['total']);
}
