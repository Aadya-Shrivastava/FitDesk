import 'package:gymadmin/widgets/date_calc.dart';
import 'parse_utils.dart';

const leadStatuses = {
  'new': 'New',
  'contacted': 'Contacted',
  'trial': 'Trial',
  'converted': 'Converted',
  'lost': 'Lost',
};

const leadSources = {
  'walk_in': 'Walk-in',
  'qr': 'QR',
  'phone': 'Phone',
  'website': 'Website',
  'instagram': 'Instagram',
  'facebook': 'Facebook',
  'google': 'Google',
  'referral': 'Referral',
  'other': 'Other',
};

class Lead {
  final int id;
  final String name, status;
  final String? phone, email, source, interest, trialDate, followUpDate, createdAt;
  final List<LeadNote> notes;

  Lead.fromJson(Map<String, dynamic> j)
      : id = asInt(j['id']) ?? 0,
        name = asText(j['name']) ?? 'Visitor',
        status = (asText(j['status']) ?? 'new').toLowerCase(),
        phone = asText(j['phone'] ?? j['phone_number']),
        email = asText(j['email']),
        source = asText(j['source']),
        interest = asText(j['interest']),
        trialDate = asText(j['trial_date']),
        followUpDate = asText(j['follow_up_date']),
        createdAt = asText(j['created_at']),
        notes = asMaps(j['notes']).map(LeadNote.fromJson).toList();

  /// GET /gym-owner/leads/{id}: the lead can be `data` or sit under `lead`,
  /// with the notes next to it.
  factory Lead.fromAnswer(dynamic body) {
    final data = dataOf(body);
    final lead = asMap(data['lead']) ?? data;
    return Lead.fromJson({...lead, 'notes': lead['notes'] ?? data['notes']});
  }

  bool get isOpen => status != 'converted' && status != 'lost';

  /// The follow-up is due today or was due earlier.
  bool get isDue => isOpen && (DateCalc.daysUntil(DateCalc.parse(followUpDate)) ?? 1) <= 0;
}

class LeadNote {
  final String text;
  final String? createdAt, by;
  LeadNote.fromJson(Map<String, dynamic> j)
      : text = asText(j['note'] ?? j['text']) ?? '',
        createdAt = asText(j['created_at']),
        by = asText(j['user'] is Map ? j['user']['name'] : j['created_by'] ?? j['by']);
}
