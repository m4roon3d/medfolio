import 'package:flutter_test/flutter_test.dart';
import 'package:medfolio/due.dart';
import 'package:medfolio/models.dart';

void main() {
  test('groups get a recheck date; out of range comes sooner; report advice is read', () {
    final reps = [
      Report(id: 'a', date: '2026-06-15', lab: 'L', patient: '', added: 0, results: [
        LabResult(name: 'HbA1c', cat: 'Diabetes', unit: '%', lo: 4, hi: 5.7, value: 6.1),
        LabResult(name: 'TSH', cat: 'Thyroid', unit: 'mIU/L', lo: 0.4, hi: 4.5, value: 2),
      ], followUp: [
        'Repeat HbA1c after 3 months',
        'Consult a physician',
      ]),
    ];
    final d = dueTests(reps, buildMarkers(reps));
    final dia = d.firstWhere((x) => x.title == 'Diabetes');
    expect(dia.due, '2026-09-15');
    expect(d.firstWhere((x) => x.title == 'Thyroid').due, '2027-06-15');
    expect(d.firstWhere((x) => x.title.startsWith('Repeat')).due, '2026-09-15');
    expect(d.last.due, '');
    expect(dia.overdue(DateTime(2026, 12, 31)), isTrue);
  });
}
