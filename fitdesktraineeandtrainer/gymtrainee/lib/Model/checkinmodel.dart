import 'package:gymtrainee/Model/json_utils.dart';
import 'package:gymtrainee/Model/membershipmodel.dart';
import 'package:gymtrainee/Model/viewattendacnemodel.dart';

/// Answer of POST /check-in/scan.
class CheckInResult {
  /// "checked_in", "checked_out" or "ignored" (scanned again too soon).
  final String action;
  final String message;
  final String branch;
  final Attendance? attendance;
  final MembershipInfo? membership;
  final bool feePending;
  final double? feeAmount; // null when the server only says that something is due

  CheckInResult.fromJson(Map<String, dynamic> body)
      : this._(asMap(body['data']) ?? const {}, asStr(body['message']) ?? '');

  CheckInResult._(Map<String, dynamic> d, this.message)
      : action = asStr(d['action']) ?? 'ignored',
        branch = asStr(asMap(d['branch'])?['name'] ??
                asMap(d['branch'])?['title'] ??
                (d['branch'] is String ? d['branch'] : null)) ??
            '',
        attendance = asMap(d['attendance']) == null
            ? null
            : Attendance.fromJson(asMap(d['attendance'])!),
        membership = asMap(d['membership']) == null
            ? null
            : MembershipInfo.fromJson(asMap(d['membership'])!),
        feePending = _isPending(d['fee_pending']),
        feeAmount = _amount(d['fee_pending']);

  // fee_pending can be a flag, an amount, a count-less object or a list.
  static bool _isPending(dynamic v) {
    if (v == null) return false;
    if (v is Map || v is List) {
      return v.isNotEmpty && (_amount(v) == null || _amount(v)! > 0);
    }
    return asBool(v) ?? (asDouble(v) ?? 1) > 0;
  }

  static double? _amount(dynamic v) {
    if (v is Map) {
      return asDouble(v['balance_amount'] ?? v['pending'] ?? v['total'] ?? v['amount']);
    }
    if (v is bool || v is List) return null;
    return asDouble(v);
  }

  bool get isIn => action == 'checked_in';
  bool get isOut => action == 'checked_out';

  String? get time => isOut ? attendance?.checkedOutTime : attendance?.checkedInTime;
}
