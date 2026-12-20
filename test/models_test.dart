import 'package:medfolio/models.dart';
import 'package:flutter_test/flutter_test.dart';

Report rep(String id, String date, List<List<dynamic>> rows) => Report(
      id: id,
      date: date,
      lab: 'Lab',
      patient: '',
      added: 0,
      results: [
        for (final r in rows)
          LabResult(name: r[0] as String, cat: r[1] as String, unit: 'mg/dL', lo: r[2] as double?, hi: r[3] as double?, value: (r[4] as num).toDouble()),
      ],
    );

void main() {
  test('status and distance', () {
    expect(statusOf(120, 70, 100), Status.high);
    expect(statusOf(60, 70, 100), Status.low);
    expect(statusOf(80, 70, 100), Status.ok);
    expect(statusOf(0.28, 0.4, null), Status.low);
    expect(distOut(80, 70, 100), 0);
    expect(distOut(130, 70, 100), closeTo(1.0, 1e-9));
  });

  test('markers track trends across reports', () {
    final ms = buildMarkers([
      rep('a', '2026-08-11', [
        ['Fasting glucose', 'Diabetes', 70.0, 100.0, 130],
        ['LDL cholesterol', 'Lipids', null, 100.0, 120],
        ['Magnesium', 'Electrolytes & minerals', 1.9, 3.1, 1.7],
      ]),
      rep('b', '2026-12-19', [
        ['Fasting glucose', 'Diabetes', 70.0, 100.0, 105],
        ['LDL cholesterol', 'Lipids', null, 100.0, 140],
        ['Magnesium', 'Electrolytes & minerals', 1.9, 3.1, 2.0],
        ['Potassium', 'Electrolytes & minerals', 3.5, 5.1, 5.4],
      ]),
    ]);
    Marker m(String n) => ms.firstWhere((x) => x.name == n);
    expect(m('Fasting glucose').trend, Trend.better);
    expect(m('LDL cholesterol').trend, Trend.worse);
    expect(m('Magnesium').st, Status.ok);
    expect(m('Magnesium').trend, Trend.better);
    expect(m('Potassium').trend, Trend.isNew);
    expect(m('Potassium').st, Status.high);
    expect(ms.first.cat, 'Diabetes');
  });

  test('formatting', () {
    expect(fmtNum(105.5), '105.5');
    expect(fmtNum(5.0), '5');
    expect(fmtNum(1234.6), '1235');
    expect(fmtDate('2026-03-05'), '5 Mar 2026');
    expect(rangeText(null, 100), '< 100');
    expect(markerKey('Vitamin B9 (folate)'), 'vitamin-b9-folate');
  });

  test('report json round trip', () {
    final r = Report.fromJson({
      'id': 'x',
      'date': '2026-03-05',
      'results': [
        {'name': 'Folate', 'cat': 'Vitamins', 'unit': 'ng/mL', 'lo': 0.2, 'hi': 20, 'value': 25, 'text': '>25'},
        {'name': 'Bad row', 'value': 'n/a'},
      ],
    });
    expect(r.results.length, 1);
    expect(r.results.first.display, '>25');
    expect(Report.fromJson(r.toJson()).results.first.hi, 20);
  });

  test('scan records keep findings and stay out of lab markers', () {
    final scan = Report.fromJson({
      'id': 's1',
      'date': '2026-12-01',
      'kind': 'scan',
      'title': 'Ultrasound abdomen',
      'modality': 'Ultrasound',
      'findings': ['Small simple cyst in right kidney', ''],
      'impression': 'Simple renal cyst.',
      'flags': ['Small fluid-filled cyst in the kidney'],
      'results': [],
    });
    expect(scan.isLab, false);
    expect(scan.hasContent, true);
    expect(scan.findings, ['Small simple cyst in right kidney']);
    expect(scan.flagged, 1);
    expect(Report.fromJson(scan.toJson()).impression, 'Simple renal cyst.');
    final legacy = Report.fromJson({'id': 'x', 'date': '2026-01-01', 'results': [
      {'name': 'TSH', 'cat': 'Thyroid', 'unit': 'uIU/mL', 'lo': 0.5, 'hi': 5, 'value': 2}
    ]});
    expect(legacy.kind, 'lab');
    expect(legacy.displayTitle, 'Lab tests');
  });
}
