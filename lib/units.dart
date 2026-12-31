// Unit conversion for lab results, so a marker reported in different units by different labs
// (for example glucose in mg/dL and mmol/L) lines up on one trend.

/// Normalises a unit string for comparison: lower case, no spaces, µ/μ/mc written as u.
String normUnit(String u) {
  var s = u.trim().toLowerCase();
  s = s.replaceAll('μ', 'u').replaceAll('µ', 'u').replaceAll(RegExp(r'\s+'), '');
  s = s.replaceAll('mcg', 'ug').replaceAll('mcmol', 'umol').replaceAll('mciu', 'uiu');
  s = s.replaceAll('cumm', 'ul').replaceAll('mm3', 'ul').replaceAll('cmm', 'ul');
  s = s.replaceAll('litre', 'l').replaceAll('liter', 'l');
  s = s.replaceAll('×', 'x').replaceAll('*', 'x').replaceAll('^', '');
  s = s.replaceAll('iu/l', 'u/l'); // enzyme activity: IU/L and U/L are the same
  return s;
}

/// Scale factors between units that are the same whatever the test (to = from × factor).
const Map<String, Map<String, double>> _generic = {
  'g/dl': {'g/l': 10, 'mg/dl': 1000},
  'g/l': {'g/dl': 0.1},
  'mg/dl': {'mg/l': 10, 'g/dl': 0.001},
  'mg/l': {'mg/dl': 0.1},
  'ng/ml': {'ug/l': 1, 'ng/dl': 100},
  'ug/l': {'ng/ml': 1},
  'ng/dl': {'ng/ml': 0.01},
  'pg/ml': {'ng/l': 1},
  'ng/l': {'pg/ml': 1},
  'miu/l': {'uiu/ml': 1, 'mu/l': 1},
  'uiu/ml': {'miu/l': 1, 'mu/l': 1},
  'mu/l': {'miu/l': 1, 'uiu/ml': 1},
  'ug/dl': {'ug/l': 10},
};

/// Count units that all mean "thousands per microlitre" once scaled.
const Map<String, double> _perThousandUl = {
  'x103/ul': 1,
  '103/ul': 1,
  '10e3/ul': 1,
  'x109/l': 1,
  '109/l': 1,
  'thou/ul': 1,
  'k/ul': 1,
  'lakhs/ul': 100,
  'lakh/ul': 100,
  'cells/ul': 0.001,
  '/ul': 0.001,
};

/// Count units that all mean "millions per microlitre" once scaled.
const Map<String, double> _perMillionUl = {
  'x106/ul': 1,
  '106/ul': 1,
  'x1012/l': 1,
  '1012/l': 1,
  'million/ul': 1,
  'millions/ul': 1,
  'mill/ul': 1,
};

/// Test-specific (molar) conversions: [name pattern, mass unit, molar unit, molar = mass × factor].
const _molar = <(String, String, String, double)>[
  (r'glucose|sugar|fbs|ppbs|rbs', 'mg/dl', 'mmol/l', 1 / 18.016),
  (r'cholesterol|hdl|ldl|vldl', 'mg/dl', 'mmol/l', 1 / 38.67),
  (r'triglyceride', 'mg/dl', 'mmol/l', 1 / 88.57),
  (r'creatinine', 'mg/dl', 'umol/l', 88.42),
  (r'^bun$|blood urea nitrogen|urea nitrogen', 'mg/dl', 'mmol/l', 1 / 2.801),
  (r'urea', 'mg/dl', 'mmol/l', 1 / 6.006),
  (r'uric acid|urate', 'mg/dl', 'umol/l', 59.48),
  (r'calcium', 'mg/dl', 'mmol/l', 1 / 4.008),
  (r'magnesium', 'mg/dl', 'mmol/l', 0.4114),
  (r'phosph', 'mg/dl', 'mmol/l', 0.3229),
  (r'bilirubin', 'mg/dl', 'umol/l', 17.1),
  (r'vitamin d|vit d|25.?oh|calcidiol|cholecalciferol', 'ng/ml', 'nmol/l', 2.496),
  (r'b12|cobalamin', 'pg/ml', 'pmol/l', 0.7378),
  (r'folate|folic', 'ng/ml', 'nmol/l', 2.266),
  (r'^iron$|serum iron|iron,? serum|^fe$', 'ug/dl', 'umol/l', 0.1791),
  (r'testosterone', 'ng/dl', 'nmol/l', 0.03467),
  (r'cortisol', 'ug/dl', 'nmol/l', 27.59),
  (r'free t4|ft4|free thyroxine', 'ng/dl', 'pmol/l', 12.87),
  (r'free t3|ft3|free triiodothyronine', 'pg/ml', 'pmol/l', 1.536),
  (r'^t3$|total t3|triiodothyronine', 'ng/dl', 'nmol/l', 0.01536),
  (r'^t4$|total t4|thyroxine', 'ug/dl', 'nmol/l', 12.87),
  (r'haemoglobin|hemoglobin|^hb$|^hgb$', 'g/dl', 'mmol/l', 0.6206),
];

bool _isA1c(String name) => RegExp(r'a1c|glycated|glycosylated|hba1c', caseSensitive: false).hasMatch(name);

/// Converts [v] from unit [from] to unit [to] for the test called [name].
/// Returns null when the two units can't be converted reliably.
double? convertUnit(String name, double v, String from, String to) {
  final f = normUnit(from), t = normUnit(to);
  if (f == t || f.isEmpty || t.isEmpty) return v;
  final n = name.toLowerCase();

  // HbA1c: % (NGSP) <-> mmol/mol (IFCC).
  if (_isA1c(n)) {
    if (f == '%' && t == 'mmol/mol') return 10.929 * (v - 2.15);
    if (f == 'mmol/mol' && t == '%') return v / 10.929 + 2.15;
  }

  final g = _generic[f]?[t];
  if (g != null) return v * g;
  final a = _perThousandUl[f], b = _perThousandUl[t];
  if (a != null && b != null) return v * a / b;
  final c = _perMillionUl[f], d = _perMillionUl[t];
  if (c != null && d != null) return v * c / d;

  for (final (pat, mass, mol, k) in _molar) {
    if (!RegExp(pat).hasMatch(n)) continue;
    // Allow g/dL ↔ mg/dL style steps around the mass unit.
    double? toMass(String u, double x) => u == mass ? x : (_generic[u]?[mass] != null ? x * _generic[u]![mass]! : null);
    double? fromMass(String u, double x) => u == mass ? x : (_generic[mass]?[u] != null ? x * _generic[mass]![u]! : null);
    if (t == mol) {
      final m = toMass(f, v);
      if (m != null) return m * k;
    }
    if (f == mol) {
      final r = fromMass(t, v / k);
      if (r != null) return r;
    }
    break;
  }
  return null;
}

/// Places [v] at the same position within [lo2, hi2] as it holds within its own range [lo, hi].
/// Used only when units can't be converted but both reports give a full reference range.
double? rescaleByRange(double v, double? lo, double? hi, double? lo2, double? hi2) {
  if (lo == null || hi == null || lo2 == null || hi2 == null || hi <= lo || hi2 <= lo2) return null;
  return lo2 + (v - lo) / (hi - lo) * (hi2 - lo2);
}
