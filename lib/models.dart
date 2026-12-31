import 'units.dart';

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
/// Record categories. The AI picks one on upload; the person can change it.
const kRecordCats = [
  'Blood tests',
  'Urine & stool',
  'Imaging',
  'Heart',
  'Pathology & biopsy',
  'Endoscopy',
  'Lung & sleep',
  'Eye & ENT',
  'Genetic',
  'Doctor notes',
  'Other',
];

const kRecordCatHints = {
  'Blood tests': 'blood tests: CBC, lipids, sugar, thyroid, liver, kidney, vitamins, hormones',
  'Urine & stool': 'urine and stool tests',
  'Imaging': 'X-ray, CT, MRI, ultrasound, Doppler, mammogram, DEXA, PET scans',
  'Heart': 'ECG, 2D echo, TMT/stress test, Holter, angiography reports',
  'Pathology & biopsy': 'biopsy, histopathology, cytology, Pap smear, FNAC',
  'Endoscopy': 'endoscopy, colonoscopy, bronchoscopy',
  'Lung & sleep': 'pulmonary function test, spirometry, sleep study',
  'Eye & ENT': 'eye tests, audiometry, hearing and ENT reports',
  'Genetic': 'genetic or genomic tests',
  'Doctor notes': 'prescriptions, consultation notes, discharge summaries',
  'Other': 'anything else',
};

/// Best-guess category for records saved before categories existed.
String guessCategory(String kind, String modality, String title) {
  final s = ' ${'$modality $title'.toLowerCase()} ';
  bool word(String pattern) => RegExp(r'\b(' + pattern + r')\b').hasMatch(s);
  if (word('discharge|prescription|consultation|summary')) return 'Doctor notes';
  if (word('ecg|ekg|echo|2d echo|tmt|holter|stress test|angiography|angiogram')) return 'Heart';
  if (word('biopsy|histopathology|pathology|cytology|pap|fnac')) return 'Pathology & biopsy';
  if (word('endoscopy|colonoscopy|bronchoscopy')) return 'Endoscopy';
  if (word('pft|spirometry|pulmonary function|sleep study|polysomnography')) return 'Lung & sleep';
  if (word('x-ray|xray|ct|mri|ultrasound|usg|sonography|doppler|mammogram|mammography|dexa|pet|scan')) return 'Imaging';
  if (word('urine|stool')) return 'Urine & stool';
  if (word('audiometry|eye|vision|ent')) return 'Eye & ENT';
  if (kind == 'lab') return 'Blood tests';
  return 'Other';
}

class Person {
  final String id;
  String name;
  String relation; // Me, Spouse, Parent, Child, Sibling, Other
  String sex; // male, female, other, ''
  int? birthYear;

  Person({required this.id, required this.name, this.relation = 'Other', this.sex = '', this.birthYear});

  static const relations = ['Me', 'Spouse', 'Parent', 'Child', 'Sibling', 'Grandparent', 'Other'];

  factory Person.fromJson(Map<String, dynamic> j) => Person(
        id: j['id']?.toString() ?? 'me',
        name: j['name']?.toString() ?? 'Me',
        relation: j['relation']?.toString() ?? 'Other',
        sex: j['sex']?.toString() ?? '',
        birthYear: (j['birthYear'] as num?)?.toInt(),
      );

  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'relation': relation, 'sex': sex, if (birthYear != null) 'birthYear': birthYear};

  int? get age => birthYear == null ? null : DateTime.now().year - birthYear!;
  String get initial => name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();

  /// Short description for AI context, e.g. "Asha (mother), female, about 62".
  String describe() {
    final bits = <String>[
      if (relation != 'Me' && relation != 'Other') '$name (${relation.toLowerCase()})' else name,
      if (sex.isNotEmpty) sex,
      if (age != null) 'about $age years old',
    ];
    return bits.join(', ');
  }
}

class Report {
  final String id;
  String personId;
  String category;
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
    this.personId = 'me',
    this.category = '',
    this.kind = 'lab',
    this.title = '',
    this.modality = '',
    this.bodyPart = '',
    this.findings = const [],
    this.impression = '',
    this.summary = '',
    this.flags = const [],
    this.followUp = const [],
  }) {
    if (category.isEmpty) category = guessCategory(kind, modality, title);
  }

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
      personId: j['personId']?.toString() ?? 'me',
      category: kRecordCats.contains(j['category'])
          ? j['category'].toString()
          : guessCategory(kind, j['modality']?.toString() ?? '', j['title']?.toString() ?? ''),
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
        'personId': personId,
        'category': category,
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

  /// Value in the marker's unit (converted when the lab used another unit).
  final double v;
  final String t;

  /// What the report itself said, when it differs from [v]: e.g. "5.6 mmol/L".
  final String orig;

  /// True when the value was placed by its own reference range because the units can't be converted.
  final bool approx;
  Point(this.ri, this.date, this.v, this.t, {this.orig = '', this.approx = false});
  String get display {
    if (orig.isEmpty) return t.isNotEmpty ? t : fmtNum(v);
    final sign = RegExp(r'^\s*([<>]=?|≤|≥)').firstMatch(t)?.group(1) ?? '';
    return '${approx ? '≈' : ''}$sign${fmtNum(v)}';
  }
}

/// A result that could not be put on the marker's scale (unknown units and no usable range).
class OtherPoint {
  final String date;
  final String display;
  final String unit;
  final String range;
  OtherPoint(this.date, this.display, this.unit, this.range);
}

class Marker {
  final String key;
  final String name;
  String cat;
  String unit;
  double? lo;
  double? hi;
  final List<Point> pts = [];

  /// Results in units that can't be compared with the rest; shown apart, left out of trends.
  final List<OtherPoint> other = [];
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
/// The marker takes the unit and range of its latest result; older results in other units
/// are converted, or placed by their own range when no conversion is known.
List<Marker> buildMarkers(List<Report> reports) {
  final groups = <String, List<(int, Report, LabResult)>>{};
  for (var ri = 0; ri < reports.length; ri++) {
    final r = reports[ri];
    for (final x in r.results) {
      groups.putIfAbsent(markerKey(x.name), () => []).add((ri, r, x));
    }
  }
  final map = <String, Marker>{};
  groups.forEach((k, rows) {
    final first = rows.first.$3;
    final m = Marker(k, first.name, first.cat, first.unit);
    // Reference unit and range: the latest result that has them.
    for (final (_, _, x) in rows) {
      if (x.unit.isNotEmpty) m.unit = x.unit;
      m.cat = x.cat;
    }
    for (final (_, _, x) in rows) {
      if ((x.lo != null || x.hi != null) && (x.unit.isEmpty || normUnit(x.unit) == normUnit(m.unit))) {
        m.lo = x.lo;
        m.hi = x.hi;
      }
    }
    for (final (ri, r, x) in rows) {
      final same = x.unit.isEmpty || m.unit.isEmpty || normUnit(x.unit) == normUnit(m.unit);
      if (same) {
        m.pts.add(Point(ri, r.date, x.value, x.text));
        continue;
      }
      final orig = '${x.display} ${x.unit}';
      final c = convertUnit(x.name, x.value, x.unit, m.unit);
      if (c != null) {
        m.pts.add(Point(ri, r.date, c, x.text, orig: orig));
        continue;
      }
      final s = rescaleByRange(x.value, x.lo, x.hi, m.lo, m.hi);
      if (s != null) {
        m.pts.add(Point(ri, r.date, s, x.text, orig: orig, approx: true));
      } else {
        m.other.add(OtherPoint(r.date, x.display, x.unit, rangeText(x.lo, x.hi)));
      }
    }
    map[k] = m;
  });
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
