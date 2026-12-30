import 'package:gymtrainee/Model/json_utils.dart';
import 'package:gymtrainee/widgets/date_calc.dart';

/// GET /trainee/membership, also embedded in the check-in answer.
class MembershipInfo {
  /// "active", "frozen", "expired" or "none".
  final String status;
  final String? planTitle; // null when the gym set no plan
  final String? package;
  final String? startDate;
  final String? expiryDate; // null = lifetime
  final List<MembershipPeriod> freezes;
  final List<MembershipPeriod> history;

  MembershipInfo.fromJson(Map<String, dynamic> j)
      : status = (asStr(j['status']) ?? 'none').toLowerCase(),
        planTitle = _text(asMap(j['plan'])?['title'] ?? asMap(j['plan'])?['name']),
        package = _text(asMap(j['plan'])?['package']),
        startDate = _text(j['start_date']),
        expiryDate = _text(j['expiry_date']),
        freezes = _periods(j['freezes']),
        history = _periods(j['history']);

  static String? _text(dynamic v) {
    final s = asStr(v)?.trim() ?? '';
    return s.isEmpty ? null : s;
  }

  static List<MembershipPeriod> _periods(dynamic v) =>
      asList(v).map(asMap).nonNulls.map(MembershipPeriod.fromJson).toList();

  bool get isNone => status == 'none';
  bool get isFrozen => status == 'frozen';
  bool get isLifetime => !isNone && expiryDate == null;

  /// Days until the last day, negative once it has passed, null for lifetime.
  int? get daysLeft => DateCalc.daysUntil(DateCalc.parse(expiryDate));

  bool get isExpired =>
      status == 'expired' || (status == 'active' && (daysLeft ?? 0) < 0);

  bool get endsSoon => status == 'active' && !isExpired && (daysLeft ?? 99) <= 7;

  bool get canRenew => isExpired || endsSoon;

  /// "12 days left", "Lifetime", "Frozen"...
  String get summary {
    if (isNone) return 'No membership';
    if (isFrozen) return 'Frozen';
    if (isLifetime && !isExpired) return 'Lifetime';
    if (isExpired && (daysLeft ?? 0) >= 0) return 'Expired';
    return DateCalc.daysLeftLabel(DateCalc.parse(expiryDate));
  }

  /// 0..1 share of the period already used, null when it can't be worked out.
  double? get progress {
    final s = DateCalc.parse(startDate), e = DateCalc.parse(expiryDate);
    if (s == null || e == null || !e.isAfter(s)) return null;
    return (DateTime.now().difference(s).inMinutes / e.difference(s).inMinutes)
        .clamp(0.0, 1.0);
  }
}

/// One freeze or one past membership; the two lists look alike.
class MembershipPeriod {
  final String? title;
  final String? from;
  final String? to;
  final String? status;
  final String? note;

  MembershipPeriod.fromJson(Map<String, dynamic> j)
      : title = MembershipInfo._text(asMap(j['plan'])?['title'] ??
            asMap(j['plan'])?['name'] ??
            j['plan_title'] ??
            j['title'] ??
            (j['plan'] is String ? j['plan'] : null)),
        from = MembershipInfo._text(
            j['start_date'] ?? j['from'] ?? j['from_date'] ?? j['freeze_start'] ?? j['frozen_from']),
        to = MembershipInfo._text(j['expiry_date'] ??
            j['end_date'] ??
            j['to'] ??
            j['to_date'] ??
            j['freeze_end'] ??
            j['frozen_to']),
        status = MembershipInfo._text(j['status'] ?? j['action']),
        note = MembershipInfo._text(j['reason'] ?? j['note'] ?? j['notes']);
}
