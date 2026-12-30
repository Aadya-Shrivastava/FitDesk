import 'package:gymadmin/Model/staffmodel.dart';
import 'parse_utils.dart';

/// Answer of POST /check-in/scan.
class CheckInResult {
  /// "checked_in", "checked_out" or "ignored" (scanned again too soon).
  final String action;
  final String message;
  final String branch;
  final WorkDay? attendance;

  CheckInResult.fromJson(Map<String, dynamic> body)
      : this._(dataOf(body), asText(body['message']) ?? '');

  CheckInResult._(Map<String, dynamic> d, this.message)
      : action = asText(d['action']) ?? 'ignored',
        branch = asText(asMap(d['branch'])?['name'] ??
                asMap(d['branch'])?['title'] ??
                (d['branch'] is String ? d['branch'] : null)) ??
            '',
        attendance = asMap(d['attendance']) == null
            ? null
            : WorkDay.fromJson(asMap(d['attendance'])!);

  bool get isIn => action == 'checked_in';
  bool get isOut => action == 'checked_out';

  String? get time => isOut ? attendance?.outTime : attendance?.inTime;
}
