import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:medfolio/models.dart';
import 'package:medfolio/store.dart';
import 'package:medfolio/summary.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('doctor summary PDF builds with results, scans and odd characters', () async {
    SharedPreferences.setMockInitialValues({});
    final s = Store();
    await s.load();
    await s.addReport(Report(id: 'a', date: '2026-06-01', lab: 'Lab – One', patient: '', added: 1, results: [
      LabResult(name: 'Vitamin D', cat: 'Vitamins', unit: 'ng/mL', lo: 30, hi: 100, value: 18),
      LabResult(name: 'TSH', cat: 'Thyroid', unit: 'µIU/mL', lo: 0.4, hi: 4.5, value: 2.2),
    ], followUp: ['Repeat vitamin D after 3 months']));
    await s.addReport(Report(id: 'b', date: '2026-11-01', lab: 'Lab', patient: '', added: 2, results: [
      LabResult(name: 'Vitamin D', cat: 'Vitamins', unit: 'ng/mL', lo: 30, hi: 100, value: 24, text: '≈24'),
    ]));
    await s.addReport(Report(id: 'c', date: '2026-10-01', lab: 'Scan centre', patient: '', added: 3, results: [],
        kind: 'scan', title: 'Ultrasound abdomen → liver', impression: 'Grade I fatty liver', flags: ['Mild fatty liver']));
    final pdf = await buildSummaryPdf(s, now: DateTime(2026, 12, 31));
    expect(pdf.length, greaterThan(1500));
    if (const bool.fromEnvironment('SAVE_PDF')) await File('/tmp/summary.pdf').writeAsBytes(pdf);
    expect(String.fromCharCodes(pdf.sublist(0, 5)), '%PDF-');
    expect(summaryQuestions(s), isNotEmpty);
    expect(summaryFileName(s, DateTime(2026, 12, 31)), 'medfolio-summary-me-2026-12-31.pdf');
  });
}
