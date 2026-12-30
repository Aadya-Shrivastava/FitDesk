import 'package:gymadmin/widgets/date_calc.dart';
import 'parse_utils.dart';

/// One day of the trainer's own attendance; also inside the check-in answer.
class WorkDay {
  final String? date, inTime, outTime;
  WorkDay.fromJson(Map<String, dynamic> j)
      : date = asText(j['date']),
        inTime = asText(j['checked_in_time']),
        outTime = asText(j['checked_out_time']);

  /// "7h 30m", null while the day is not complete.
  String? get duration {
    int? minutes(String? t) {
      final p = (t ?? '').split(':');
      final h = int.tryParse(p.first), m = p.length > 1 ? int.tryParse(p[1]) : null;
      return h == null || m == null ? null : h * 60 + m;
    }

    final a = minutes(inTime), b = minutes(outTime);
    if (a == null || b == null) return null;
    final d = b >= a ? b - a : b - a + 24 * 60; // a shift past midnight
    return '${d ~/ 60}h ${d % 60}m';
  }
}

/// GET /staff/home
class StaffHome {
  final WorkDay? attendance; // null before check-in
  final Map<String, int> members;
  final List<ClassToday> classes;
  final int aiDrafts;

  StaffHome.fromJson(Map<String, dynamic> j)
      : attendance = asMap(j['my_attendance']) == null || asMap(j['my_attendance'])!.isEmpty
            ? null
            : WorkDay.fromJson(asMap(j['my_attendance'])!),
        members = {
          for (final e in (asMap(j['members']) ?? {}).entries) e.key: asInt(e.value) ?? 0
        },
        classes = asMaps(j['classes_today']).map(ClassToday.fromJson).toList(),
        aiDrafts = asInt(j['ai_drafts']) ?? 0;

  int count(String key) => members[key] ?? 0;
}

class ClassToday {
  final String title;
  final String? start, end;
  final int members;
  ClassToday.fromJson(Map<String, dynamic> j)
      : title = asText(j['title']) ?? 'Class',
        start = asText(j['start_time']),
        end = asText(j['end_time']),
        members = asInt(j['members']) ?? 0;
}

/// GET /staff/members. Anything except id, name and status can be missing.
class StaffMember {
  final int id;
  final String name, status;
  final String? phone, profile, gender, goal, plan, startDate, expiryDate, lastVisit;
  final int? age;

  StaffMember.fromJson(Map<String, dynamic> j)
      : id = asInt(j['id']) ?? 0,
        name = asText(j['name']) ?? 'Member',
        status = (asText(j['status']) ?? '').toLowerCase(),
        phone = asText(j['phone_number']),
        profile = asText(j['profile']),
        age = asInt(j['age']),
        gender = asText(j['gender']),
        goal = asText(j['fitness_goal']),
        plan = asText(j['plan']),
        startDate = asText(j['start_date']),
        expiryDate = asText(j['expiry_date']),
        lastVisit = asText(j['last_visit']);

  int? get daysLeft => DateCalc.daysUntil(DateCalc.parse(expiryDate));
}

/// GET /staff/trainer-pay
class PayRow {
  final String? month, status, paidDate;
  final double salary, collection, commission, bonus, deduction, total;

  PayRow.fromJson(Map<String, dynamic> j)
      : month = asText(j['month']),
        status = asText(j['status']),
        paidDate = asText(j['paid_date']),
        salary = asDouble(j['salary']) ?? 0,
        collection = asDouble(j['collection']) ?? 0,
        commission = asDouble(j['commission']) ?? 0,
        bonus = asDouble(j['bonus']) ?? 0,
        deduction = asDouble(j['deduction']) ?? 0,
        total = asDouble(j['total']) ?? 0;

  bool get isPaid => status?.toLowerCase() == 'paid';

  /// The list can be `data` itself or sit under a key; one row can come alone.
  static List<PayRow> listFrom(dynamic body) {
    final raw = asMap(body)?['data'];
    if (raw is List) return asMaps(raw).map(PayRow.fromJson).toList();
    final data = asMap(raw) ?? {};
    if (data.containsKey('salary')) return [PayRow.fromJson(data)];
    final list = data.values.whereType<List>().firstOrNull;
    return asMaps(list).map(PayRow.fromJson).toList();
  }
}

/// GET /staff/attendance?month=
class WorkMonth {
  final int daysPresent;
  final Map<DateTime, WorkDay> days;

  WorkMonth._(this.daysPresent, this.days);

  factory WorkMonth.fromJson(Map<String, dynamic> j) {
    final days = <DateTime, WorkDay>{};
    for (final m in asMaps(j['attendance'])) {
      final d = DateCalc.parse(asText(m['date']));
      if (d != null) days[DateTime(d.year, d.month, d.day)] = WorkDay.fromJson(m);
    }
    return WorkMonth._(asInt(j['days_present']) ?? days.length, days);
  }
}
