import 'package:flutter_test/flutter_test.dart';
import 'package:medfolio/models.dart';
import 'package:medfolio/units.dart';

Report one(String id, String date, String name, double v, String unit, double? lo, double? hi) => Report(
      id: id,
      date: date,
      lab: 'Lab',
      patient: '',
      added: 0,
      results: [LabResult(name: name, cat: 'Other', unit: unit, lo: lo, hi: hi, value: v)],
    );

void main() {
  test('common conversions', () {
    expect(convertUnit('Fasting glucose', 5.6, 'mmol/L', 'mg/dL'), closeTo(100.9, 0.1));
    expect(convertUnit('Vitamin D (25-OH)', 75, 'nmol/L', 'ng/mL'), closeTo(30.0, 0.1));
    expect(convertUnit('HbA1c', 6.5, '%', 'mmol/mol'), closeTo(47.5, 0.1));
    expect(convertUnit('Creatinine', 88.42, 'µmol/L', 'mg/dL'), closeTo(1.0, 0.01));
    expect(convertUnit('Haemoglobin', 135, 'g/L', 'g/dL'), closeTo(13.5, 1e-9));
    expect(convertUnit('Platelet count', 2.5, 'lakhs/cumm', '10^3/µL'), closeTo(250, 1e-9));
    expect(convertUnit('TSH', 2.1, 'µIU/mL', 'mIU/L'), 2.1);
    expect(convertUnit('ALT', 30, 'IU/L', 'U/L'), 30);
    expect(convertUnit('Mystery', 3, 'foo', 'bar'), isNull);
  });

  test('older results in other units join the trend in the latest unit', () {
    final ms = buildMarkers([
      one('a', '2026-01-10', 'Fasting glucose', 6.1, 'mmol/L', 3.9, 5.6),
      one('b', '2026-06-10', 'Fasting glucose', 95, 'mg/dL', 70, 100),
    ]);
    final m = ms.single;
    expect(m.unit, 'mg/dL');
    expect(m.lo, 70);
    expect(m.pts.first.v, closeTo(109.9, 0.1));
    expect(m.pts.first.orig, '6.1 mmol/L');
    expect(m.trend, Trend.better);
    expect(m.st, Status.ok);
  });

  test('unknown units fall back to the lab range, or stay apart', () {
    final ms = buildMarkers([
      one('a', '2026-01-10', 'Odd marker', 15, 'odd/u', 10, 20),
      one('b', '2026-02-10', 'Odd marker', 9, 'weird', null, null),
      one('c', '2026-06-10', 'Odd marker', 50, 'new/u', 40, 60),
    ]);
    final m = ms.single;
    expect(m.pts.length, 2);
    expect(m.pts.first.v, closeTo(50, 1e-9));
    expect(m.pts.first.approx, isTrue);
    expect(m.other.single.display, '9');
  });
}
