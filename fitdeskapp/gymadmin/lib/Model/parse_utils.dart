/// Safely reads a JSON value that should be an int, even when the backend
/// sends it as a numeric string (a common Laravel quirk — e.g. `"amount":
/// "500"` instead of `"amount": 500`). Assigning such a value directly to an
/// `int?` field crashes at runtime with "type 'String' is not a subtype of
/// type 'int'", so every int field parsed from the API should go through
/// this instead of a raw `json['field']` assignment.
int? asInt(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is double) return value.toInt();
  if (value is String) return int.tryParse(value) ?? double.tryParse(value)?.toInt();
  return null;
}

/// Same idea as [asInt] but for a JSON list — used for numeric arrays such
/// as the dashboard's month-by-month income/expense figures.
List<int> asIntList(dynamic value) {
  if (value is! List) return <int>[];
  return value.map((e) => asInt(e) ?? 0).toList();
}

double? asDouble(dynamic v) {
  if (v is num) return v.toDouble();
  return v == null ? null : double.tryParse(v.toString().trim());
}

String? asStr(dynamic v) => v?.toString();

/// Like [asStr], but blank text counts as missing.
String? asText(dynamic v) {
  final s = v?.toString().trim() ?? '';
  return s.isEmpty ? null : s;
}

bool? asBool(dynamic v) {
  if (v == null || v is bool) return v;
  if (v is num) return v != 0;
  return switch (v.toString().trim().toLowerCase()) {
    'true' || '1' || 'yes' => true,
    'false' || '0' || 'no' => false,
    _ => null,
  };
}

/// Null for anything that is not a map; empty maps can arrive as `[]`.
Map<String, dynamic>? asMap(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : null;

List<dynamic> asList(dynamic v) => v is List ? v : const [];

List<Map<String, dynamic>> asMaps(dynamic v) => asList(v).map(asMap).nonNulls.toList();

/// The `data` part of an answer as a map.
Map<String, dynamic> dataOf(dynamic body) => asMap(asMap(body)?['data']) ?? {};
