// Doctor visit summary: a printable PDF of what needs attention, recent trends, scan findings,
// tests due and questions to ask. Built on the device; nothing is uploaded.
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'models.dart';
import 'store.dart';

/// The built-in PDF font covers Latin-1 only, so swap the few symbols the app uses.
String _s(String t) {
  const swap = {
    '–': '-', '—': '-', '→': '->', '≈': '~', '≥': '>=', '≤': '<=', '‘': "'", '’': "'", '“': '"', '”': '"',
    '…': '...', '•': '-', '₹': 'Rs ', '\u00a0': ' ',
  };
  final b = StringBuffer();
  for (final r in t.runes) {
    final c = String.fromCharCode(r);
    final w = swap[c];
    if (w != null) {
      b.write(w);
    } else if (r <= 0xff) {
      b.write(c);
    }
  }
  return b.toString();
}

String _ymd(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Questions to ask, from the AI health brief and marker explanations already on the device.
List<String> summaryQuestions(Store s) {
  final q = <String>[];
  void add(dynamic v) {
    if (v is List) {
      for (final e in v) {
        final t = e.toString().trim();
        if (t.isNotEmpty && !q.any((x) => x.toLowerCase() == t.toLowerCase())) q.add(t);
      }
    }
  }

  add(s.brief?['doctor']);
  for (final m in s.flagged) {
    add(s.insights[s.markerInsightId(m)]?['doctor']);
  }
  if (q.isEmpty) {
    for (final m in s.flagged.take(5)) {
      q.add('My ${m.name} is ${m.cur!.display} ${m.unit} (range ${m.range}). What could explain it, and what should I do?');
    }
  }
  return q.take(8).toList();
}

Future<Uint8List> buildSummaryPdf(Store s, {DateTime? now}) async {
  final today = now ?? DateTime.now();
  final p = s.active;
  final latest = s.latest, prev = s.previous;
  final flagged = s.flagged;
  final inRange = s.current.where((m) => !m.st.isOut).toList();
  final cutoff = _ymd(DateTime(today.year - 1, today.month, today.day));
  final scans = s.scans.where((r) => r.date.compareTo(cutoff) >= 0).take(6).toList();
  final due = s.due.where((d) => d.due.isEmpty || d.daysLeft(today) <= 90).take(8).toList();
  final questions = summaryQuestions(s);
  final retest = s.brief?['retest']?.toString() ?? '';

  const ink = PdfColor.fromInt(0xff111111);
  const mute = PdfColor.fromInt(0xff666666);
  const bad = PdfColor.fromInt(0xffc62828);
  const line = PdfColor.fromInt(0xffdddddd);
  const green = PdfColor.fromInt(0xff00a86b);

  pw.Widget h(String t) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 16, bottom: 6),
        child: pw.Text(_s(t), style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: ink)),
      );
  pw.Widget note(String t) => pw.Text(_s(t), style: const pw.TextStyle(fontSize: 9, color: mute));
  pw.Widget bullet(String t) => pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 3),
        child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.SizedBox(width: 10, child: pw.Text('-', style: const pw.TextStyle(fontSize: 10))),
          pw.Expanded(child: pw.Text(_s(t), style: const pw.TextStyle(fontSize: 10))),
        ]),
      );

  String change(Marker m) {
    if (m.prev == null) return 'New';
    final arrow = m.cur!.v > m.prev!.v ? 'up' : (m.cur!.v < m.prev!.v ? 'down' : 'same');
    return '${m.trend.label} ($arrow from ${m.prev!.display}, ${shortDate(m.prev!.date)})';
  }

  pw.Widget table(List<String> head, List<List<String>> rows, {Set<int> redRows = const {}}) => pw.TableHelper.fromTextArray(
        headers: head.map(_s).toList(),
        data: rows.map((r) => r.map(_s).toList()).toList(),
        border: const pw.TableBorder(horizontalInside: pw.BorderSide(color: line, width: .5), bottom: pw.BorderSide(color: line, width: .5)),
        headerStyle: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: mute),
        cellStyle: const pw.TextStyle(fontSize: 9.5),
        headerDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xfff3f3f3)),
        cellPadding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
        cellAlignments: {for (var i = 0; i < head.length; i++) i: pw.Alignment.centerLeft},
        textStyleBuilder: (col, data, row) =>
            redRows.contains(row - 1) && col == 1 ? pw.TextStyle(fontSize: 9.5, color: bad, fontWeight: pw.FontWeight.bold) : null,
      );

  final doc = pw.Document(title: 'Health summary for ${p.name}', author: 'medfolio');
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(36, 36, 36, 40),
    footer: (c) => pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
      note('Made with medfolio on ${fmtDate(_ymd(today))}. For discussion with a doctor; not a diagnosis.'),
      note('Page ${c.pageNumber} of ${c.pagesCount}'),
    ]),
    build: (c) => [
      pw.Container(height: 4, color: green),
      pw.SizedBox(height: 10),
      pw.Text(_s('Health summary for ${p.name}'), style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
      pw.SizedBox(height: 4),
      pw.Text(
          _s([
            p.describe(),
            if (latest != null) 'Latest lab report ${fmtDate(latest.date)}${latest.lab.isNotEmpty ? ' (${latest.lab})' : ''}',
            if (prev != null) 'compared with ${fmtDate(prev.date)}',
          ].join(' - ')),
          style: const pw.TextStyle(fontSize: 10, color: mute)),
      if (s.brief?['summary'] != null) ...[
        h('Overview'),
        pw.Text(_s(s.brief!['summary'].toString()), style: const pw.TextStyle(fontSize: 10, lineSpacing: 2)),
        note('Written by AI from the results below. Not a diagnosis.'),
      ],
      if (latest != null) ...[
        h(flagged.isEmpty ? 'Results outside range: none' : 'Results outside range (${flagged.length})'),
        if (flagged.isNotEmpty)
          table(
            ['Test', 'Latest', 'Range', 'Change'],
            [for (final m in flagged) [m.name, '${m.cur!.display} ${m.unit}  ${m.st.label}', m.range, change(m)]],
            redRows: {for (var i = 0; i < flagged.length; i++) i},
          ),
        if (inRange.isNotEmpty) ...[
          h('Results in range (${inRange.length})'),
          table(
            ['Test', 'Latest', 'Range', 'Change'],
            [for (final m in inRange) [m.name, '${m.cur!.display} ${m.unit}', m.range, change(m)]],
          ),
        ],
      ],
      if (scans.isNotEmpty) ...[
        h('Scans and other reports, last 12 months'),
        for (final r in scans)
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 8),
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Text(_s('${fmtDate(r.date)} - ${r.displayTitle}${r.lab.isNotEmpty ? ' (${r.lab})' : ''}'),
                  style: pw.TextStyle(fontSize: 10.5, fontWeight: pw.FontWeight.bold)),
              if (r.impression.isNotEmpty) pw.Text(_s('Impression: ${r.impression}'), style: const pw.TextStyle(fontSize: 10)),
              for (final f in r.flags) bullet(f),
            ]),
          ),
      ],
      if (due.isNotEmpty || retest.isNotEmpty) ...[
        h('Tests due'),
        for (final d in due)
          bullet('${d.title}: ${d.due.isEmpty ? 'mentioned in a report' : 'due ${fmtDate(d.due)}'}. ${d.why}.'),
        if (retest.isNotEmpty) bullet('AI suggestion: $retest'),
        note('Common recheck gaps and report advice; your doctor may suggest other timing.'),
      ],
      if (questions.isNotEmpty) ...[
        h('Questions to ask'),
        for (final q in questions) bullet(q),
      ],
      h('Notes from the visit'),
      for (var i = 0; i < 5; i++)
        pw.Container(height: 22, decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: line)))),
    ],
  ));
  return doc.save();
}

/// File name for the summary, e.g. medfolio-summary-asha-2026-12-31.pdf.
String summaryFileName(Store s, [DateTime? now]) {
  final n = s.active.name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-|-$'), '');
  return 'medfolio-summary-${n.isEmpty ? 'me' : n}-${_ymd(now ?? DateTime.now())}.pdf';
}
