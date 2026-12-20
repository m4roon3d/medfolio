// Data model: reports, results and the per-marker view built across reports.

const kCats = [
  'Diabetes',
  'Lipids',
  'Heart risk',
  'Kidney',
  'Electrolytes & minerals',
  'Liver & pancreas',
  'Thyroid',
  'Hormones',
  'Vitamins',
  'Iron',
  'Blood count',
  'Immune',
  'Heavy metals',
  'Other',
];

double? _num(dynamic v) {
  if (v == null || v == '') return null;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString());
}

class LabResult {
  final String name;
  final String cat;
  final String unit;
  final double? lo;
  final double? hi;
  final double value;
  final String text;

  LabResult({
    required this.name,
    required this.cat,
    required this.unit,
    required this.lo,
    required this.hi,
    required this.value,
    this.text = '',
  });

  static LabResult? fromJson(Map<String, dynamic> j) {
    final v = _num(j['value']);
    final n = j['name']?.toString().trim() ?? '';
    if (v == null || n.isEmpty) return null;
    final c = j['cat']?.toString() ?? 'Other';
    return LabResult(
      name: n.length > 80 ? n.substring(0, 80) : n,
      cat: kCats.contains(c) ? c : 'Other',
      unit: j['unit']?.toString() ?? '',
      lo: _num(j['lo']),
      hi: _num(j['hi']),
      value: v,
      text: j['text']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'cat': cat,
        'unit': unit,
        'lo': lo,
        'hi': hi,
        'value': value,
        if (text.isNotEmpty) 'text': text,
      };

  String get display => text.isNotEmpty ? text : fmtNum(value);
  Status get status => statusOf(value, lo, hi);
}

/// One uploaded record: a lab test (numeric results) or a scan / other report (findings text).
class Report {
  final String id;
  String date; // YYYY-MM-DD
  String lab; // lab, hospital or clinic
  String patient;
  final String kind; // 'lab' | 'scan' | 'other'
  String title;
  final String modality;
  final String bodyPart;
  final List<LabResult> results;
  final List<String> findings;
  final String impression;
  final String summary;
  final List<String> flags;
  final List<String> followUp;
  final int added;

  Report({
    required this.id,
    required this.date,
    required this.lab,
    required this.patient,
    required this.results,
    required this.added,
    this.kind = 'lab',
    this.title = '',
    this.modality = '',
    this.bodyPart = '',
    this.findings = const [],
    this.impression = '',
    this.summary = '',
    this.flags = const [],
    this.followUp = const [],
  });

  static List<String> _strs(dynamic v) =>
      v is List ? v.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList() : <String>[];

  factory Report.fromJson(Map<String, dynamic> j) {
    final results = ((j['results'] as List?) ?? [])
        .whereType<Map>()
        .map((e) => LabResult.fromJson(Map<String, dynamic>.from(e)))
        .whereType<LabResult>()
        .toList();
    var kind = j['kind']?.toString() ?? '';
    if (!const ['lab', 'scan', 'other'].contains(kind)) kind = results.isNotEmpty ? 'lab' : 'other';
    return Report(
      id: j['id']?.toString() ?? '${j['date']}-${DateTime.now().microsecondsSinceEpoch}',
      date: j['date']?.toString() ?? '',
      lab: j['lab']?.toString() ?? '',
      patient: j['patient']?.toString() ?? '',
      kind: kind,
      title: j['title']?.toString() ?? '',
      modality: j['modality']?.toString() ?? '',
      bodyPart: j['bodyPart']?.toString() ?? '',
      results: results,
      findings: _strs(j['findings']),
      impression: j['impression']?.toString() ?? '',
      summary: j['summary']?.toString() ?? '',
      flags: _strs(j['flags']),
      followUp: _strs(j['followUp']),
      added: (j['added'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date,
        'lab': lab,
        'patient': patient,
        'kind': kind,
        if (title.isNotEmpty) 'title': title,
        if (modality.isNotEmpty) 'modality': modality,
        if (bodyPart.isNotEmpty) 'bodyPart': bodyPart,
        'added': added,
        'results': results.map((r) => r.toJson()).toList(),
        if (findings.isNotEmpty) 'findings': findings,
        if (impression.isNotEmpty) 'impression': impression,
        if (summary.isNotEmpty) 'summary': summary,
        if (flags.isNotEmpty) 'flags': flags,
        if (followUp.isNotEmpty) 'followUp': followUp,
      };

  bool get isLab => kind == 'lab' && results.isNotEmpty;
  bool get hasContent => results.isNotEmpty || findings.isNotEmpty || impression.isNotEmpty || summary.isNotEmpty;
  int get flagged => isLab ? results.where((r) => r.status.isOut).length : flags.length;
  String get displayTitle {
    if (title.isNotEmpty) return title;
    if (isLab) return 'Lab tests';
    final t = [modality, bodyPart].where((s) => s.isNotEmpty).join(' · ');
    return t.isEmpty ? 'Medical report' : t;
  }
}

enum Status { ok, high, low, na }

extension StatusX on Status {
  bool get isOut => this == Status.high || this == Status.low;
  String get label => switch (this) {
        Status.high => 'High',
        Status.low => 'Low',
        Status.ok => 'In range',
        Status.na => '—',
      };
}

enum Trend { better, worse, same, isNew, missing }

extension TrendX on Trend {
  String get label => switch (this) {
        Trend.better => 'Better',
        Trend.worse => 'Worse',
        Trend.same => 'Steady',
        Trend.isNew => 'New',
        Trend.missing => 'Not in latest',
      };
}

Status statusOf(double? v, double? lo, double? hi) {
  if (v == null || v.isNaN) return Status.na;
  if (hi != null && v > hi) return Status.high;
  if (lo != null && v < lo) return Status.low;
  return Status.ok;
}

/// How far outside the range a value is, as a fraction of the range width. 0 when inside.
double distOut(double v, double? lo, double? hi) {
  double span = (lo != null && hi != null) ? hi - lo : (hi ?? lo ?? 1.0).abs();
  if (span == 0) span = 1;
  if (hi != null && v > hi) return (v - hi) / span;
  if (lo != null && v < lo) return (lo - v) / span;
  return 0;
}

String fmtNum(double? v) {
  if (v == null || v.isNaN) return '—';
  final a = v.abs();
  String s;
  if (a >= 1000) {
    s = v.round().toString();
  } else if (a >= 100) {
    s = v.toStringAsFixed(1);
  } else {
    s = v.toStringAsFixed(2);
  }
  if (s.contains('.')) {
    s = s.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
  }
  return s;
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

DateTime? parseDate(String d) {
  final p = d.split('-').map(int.tryParse).toList();
  if (p.length != 3 || p.contains(null)) return null;
  return DateTime(p[0]!, p[1]!, p[2]!);
}

String fmtDate(String d) {
  final t = parseDate(d);
  if (t == null) return d;
  return '${t.day} ${_months[t.month - 1]} ${t.year}';
}

String shortDate(String d) {
  final t = parseDate(d);
  if (t == null) return d;
  return "${_months[t.month - 1]} '${(t.year % 100).toString().padLeft(2, '0')}";
}

String rangeText(double? lo, double? hi) {
  if (lo != null && hi != null) return '${fmtNum(lo)}–${fmtNum(hi)}';
  if (hi != null) return '< ${fmtNum(hi)}';
  if (lo != null) return '≥ ${fmtNum(lo)}';
  return '—';
}

String markerKey(String name) =>
    name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-|-$'), '');

class Point {
  final int ri;
  final String date;
  final double v;
  final String t;
  Point(this.ri, this.date, this.v, this.t);
  String get display => t.isNotEmpty ? t : fmtNum(v);
}

class Marker {
  final String key;
  final String name;
  String cat;
  String unit;
  double? lo;
  double? hi;
  final List<Point> pts = [];
  Point? cur;
  Point? prev;
  Status st = Status.na;
  Trend trend = Trend.missing;
  double dd = 0;
  double pct = 0;

  Marker(this.key, this.name, this.cat, this.unit);

  String get range => rangeText(lo, hi);
  double get outBy => cur == null ? 0 : distOut(cur!.v, lo, hi);
}

/// Builds one marker per test name across all reports (oldest first).
List<Marker> buildMarkers(List<Report> reports) {
  final map = <String, Marker>{};
  for (var ri = 0; ri < reports.length; ri++) {
    final r = reports[ri];
    for (final x in r.results) {
      final k = markerKey(x.name);
      final m = map.putIfAbsent(k, () => Marker(k, x.name, x.cat, x.unit));
      if (x.lo != null || x.hi != null) {
        m.lo = x.lo;
        m.hi = x.hi;
      }
      if (x.unit.isNotEmpty) m.unit = x.unit;
      m.cat = x.cat;
      m.pts.add(Point(ri, r.date, x.value, x.text));
    }
  }
  final last = reports.length - 1;
  final list = map.values.toList();
  for (final m in list) {
    m.cur = m.pts.where((p) => p.ri == last).firstOrNull;
    m.prev = m.pts.where((p) => p.ri < last).lastOrNull;
    m.st = m.cur == null ? Status.na : statusOf(m.cur!.v, m.lo, m.hi);
    if (m.cur != null && m.prev != null) {
      final a = distOut(m.prev!.v, m.lo, m.hi), b = distOut(m.cur!.v, m.lo, m.hi);
      m.dd = b - a;
      m.trend = b < a - 1e-9
          ? Trend.better
          : b > a + 1e-9
              ? Trend.worse
              : Trend.same;
      m.pct = m.prev!.v == 0 ? 0 : (m.cur!.v - m.prev!.v) / m.prev!.v.abs() * 100;
    } else {
      m.trend = m.cur == null ? Trend.missing : Trend.isNew;
    }
  }
  list.sort((a, b) {
    final c = kCats.indexOf(a.cat).compareTo(kCats.indexOf(b.cat));
    return c != 0 ? c : a.name.toLowerCase().compareTo(b.name.toLowerCase());
  });
  return list;
}
