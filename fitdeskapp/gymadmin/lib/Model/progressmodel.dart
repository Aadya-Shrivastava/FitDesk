import 'package:gymadmin/Model/parse_utils.dart';
import 'package:gymadmin/widgets/date_calc.dart';

/// Everything the API can store, with its unit and the highest sane value.
const measurementTypes = <String, (String unit, double max)>{
  'Weight': ('kg', 400),
  'Height': ('cm', 260),
  'Waist': ('cm', 300),
  'Chest': ('cm', 300),
  'Thigh': ('cm', 200),
  'Arms': ('cm', 150),
  'Fat': ('%', 100),
};

/// 78.5 -> "78.5", 82.0 -> "82"
String fmtValue(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

String withUnit(String type, double v) {
  final unit = measurementTypes[type]?.$1 ?? '';
  return unit == '%' ? '${fmtValue(v)}%' : '${fmtValue(v)} $unit'.trim();
}

class ProgressPoint {
  final DateTime date;
  final double value;
  const ProgressPoint(this.date, this.value);
}

class ProgressPhoto {
  final int id;
  final String? takenOn;
  final String pose;
  final String url;

  ProgressPhoto.fromJson(Map<String, dynamic> j)
      : id = asInt(j['id']) ?? 0,
        takenOn = asStr(j['taken_on']),
        pose = (asStr(j['pose']) ?? 'front').toLowerCase(),
        url = asStr(j['url']) ?? '';
}

/// GET /staff/members/{id}/progress
class ProgressData {
  final Map<String, List<ProgressPoint>> series;
  final Map<String, double> change;
  final double? bmi;
  final List<ProgressPhoto> photos; // newest first

  ProgressData._(this.series, this.change, this.bmi, this.photos);

  factory ProgressData.fromJson(Map<String, dynamic> j) {
    // Empty maps arrive as [], which asMap turns into null.
    final series = <String, List<ProgressPoint>>{};
    (asMap(j['series']) ?? {}).forEach((type, rows) {
      // One value per day keeps the line readable; the last one wins.
      final byDay = <DateTime, double>{};
      for (final r in asList(rows).map(asMap).nonNulls) {
        final d = DateCalc.parse(asStr(r['date'])), v = asDouble(r['value']);
        if (d != null && v != null) byDay[DateTime(d.year, d.month, d.day)] = v;
      }
      if (byDay.isEmpty) return;
      series[type] = [for (final e in byDay.entries) ProgressPoint(e.key, e.value)]
        ..sort((a, b) => a.date.compareTo(b.date));
    });

    final change = <String, double>{};
    (asMap(j['change']) ?? {}).forEach((type, v) {
      final d = asDouble(v);
      if (d != null) change[type] = d;
    });

    final photos = asList(j['photos']).map(asMap).nonNulls.map(ProgressPhoto.fromJson).toList()
      ..sort((a, b) => (b.takenOn ?? '').compareTo(a.takenOn ?? ''));
    return ProgressData._(series, change, asDouble(j['bmi']), photos);
  }

  bool get isEmpty => series.isEmpty && photos.isEmpty;

  /// Types with values, in the usual order, unknown ones last.
  List<String> get types => [
        ...measurementTypes.keys.where(series.containsKey),
        ...series.keys.where((t) => !measurementTypes.containsKey(t)),
      ];

  /// Change since the first value; null while there is only one.
  double? changeOf(String type) {
    final s = series[type] ?? const [];
    return s.length < 2 ? null : change[type] ?? s.last.value - s.first.value;
  }
}
