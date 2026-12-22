import 'package:medfolio/models.dart';
import 'package:medfolio/store.dart';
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

  test('categories are guessed for older records', () {
    expect(guessCategory('lab', '', 'Lipid profile'), 'Blood tests');
    expect(guessCategory('scan', 'MRI', 'MRI brain'), 'Imaging');
    expect(guessCategory('scan', 'Echo', '2D Echo'), 'Heart');
    expect(guessCategory('other', 'Pathology', 'Skin biopsy'), 'Pathology & biopsy');
    expect(guessCategory('other', '', 'Discharge summary'), 'Doctor notes');
    expect(guessCategory('lab', '', 'Urine routine'), 'Urine & stool');
    // "ct" must not match inside other words.
    expect(guessCategory('other', '', 'Doctor letter'), 'Other');
    final r = Report.fromJson({'id': 'x', 'date': '2026-01-01', 'kind': 'scan', 'modality': 'Ultrasound', 'title': 'USG abdomen'});
    expect(r.category, 'Imaging');
    expect(r.personId, 'me');
  });

  test('person and category survive json', () {
    final r = rep('a', '2026-01-01', [
      ['Hb', 'Blood count', 12.0, 16.0, 13]
    ])
      ..personId = 'p1'
      ..category = 'Blood tests';
    final back = Report.fromJson(r.toJson());
    expect(back.personId, 'p1');
    expect(back.category, 'Blood tests');
    final p = Person(id: 'p1', name: 'Alex Doe', relation: 'Parent', sex: 'female', birthYear: DateTime.now().year - 60);
    final q = Person.fromJson(p.toJson());
    expect(q.name, 'Alex Doe');
    expect(q.age, 60);
    expect(q.describe(), contains('Alex Doe (parent)'));
  });

  test('records are kept per person and names on reports are matched', () {
    final s = Store();
    s.people.add(Person(id: 'p1', name: 'Alex Doe', relation: 'Parent'));
    s.allReports.add(rep('a', '2026-01-01', [
      ['Hb', 'Blood count', 12.0, 16.0, 13]
    ]));
    s.allReports.add(rep('b', '2026-02-01', [
      ['Hb', 'Blood count', 12.0, 16.0, 11]
    ])
      ..personId = 'p1');
    expect(s.reports.map((r) => r.id), ['a']);
    s.activeId = 'p1';
    expect(s.reports.map((r) => r.id), ['b']);
    expect(s.findPerson('Mrs. ALEX DOE')?.id, 'p1');
    expect(s.findPerson('Alex'), isNotNull);
    expect(s.findPerson('Sam Roe'), isNull);
    expect(s.matchPerson('').id, 'p1');
  });

  test('earlier scans of the same area are offered for comparison first', () {
    Report scan(String id, String date, String mod, String part) => Report(
        id: id, date: date, lab: '', patient: '', results: const [], added: 0,
        kind: 'scan', modality: mod, bodyPart: part, title: '$mod $part', impression: 'x', category: 'Imaging');
    final s = Store();
    final now = scan('c', '2026-06-01', 'MRI', 'Lumbar spine');
    s.allReports.addAll([
      scan('a', '2025-01-01', 'MRI', 'Lumbar spine'),
      scan('b', '2026-01-01', 'X-ray', 'Chest'),
      now,
    ]);
    final list = s.comparableBefore(now);
    expect(list.map((r) => r.id), ['a', 'b']);
    expect(s.isSameStudy(now, list.first), isTrue);
    expect(s.isSameStudy(now, list.last), isFalse);
  });
}
