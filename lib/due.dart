// Which tests are due again: from common recheck gaps per lab group, and from follow-up advice
// printed on the reports themselves. A guide, not medical advice.
import 'models.dart';

/// Common recheck gaps in months: [all in range, something out of range]. 0 = don't suggest.
const kRecheckMonths = <String, (int, int)>{
  'Diabetes': (6, 3),
  'Lipids': (12, 6),
  'Heart risk': (12, 6),
  'Kidney': (12, 6),
  'Electrolytes & minerals': (12, 6),
  'Liver & pancreas': (12, 6),
  'Thyroid': (12, 6),
  'Hormones': (12, 6),
  'Vitamins': (12, 3),
  'Iron': (12, 3),
  'Blood count': (12, 6),
  'Immune': (0, 6),
  'Heavy metals': (0, 6),
  'Other': (0, 0),
};

class DueTest {
  final String title;

  /// YYYY-MM-DD, or empty when the advice gives no time.
  final String due;
  final String lastDate;
  final String why;
  final bool fromReport;
  DueTest(this.title, this.due, this.lastDate, this.why, {this.fromReport = false});

  int daysLeft(DateTime today) {
    final d = parseDate(due);
    if (d == null) return 1 << 30;
    return d.difference(DateTime(today.year, today.month, today.day)).inDays;
  }

  bool overdue(DateTime today) => due.isNotEmpty && daysLeft(today) < 0;
}

String _ymd(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime _addMonths(DateTime d, int m) {
  final y = d.year + (d.month - 1 + m) ~/ 12, mo = (d.month - 1 + m) % 12 + 1;
  final last = DateTime(y, mo + 1, 0).day;
  return DateTime(y, mo, d.day > last ? last : d.day);
}

/// Reads "after 3 months", "in 6 weeks", "repeat after 1 year" and the like.
DateTime? _afterGap(String text, DateTime from) {
  final m = RegExp(r'(\d{1,2})\s*(day|week|wk|month|mo|year|yr)s?', caseSensitive: false).firstMatch(text);
  if (m == null) return null;
  final n = int.parse(m.group(1)!);
  final u = m.group(2)!.toLowerCase();
  if (n == 0) return null;
  if (u.startsWith('d')) return from.add(Duration(days: n));
  if (u.startsWith('w')) return from.add(Duration(days: 7 * n));
  if (u.startsWith('y')) return _addMonths(from, 12 * n);
  return _addMonths(from, n);
}

/// Tests due for one person's records (oldest first), soonest first; undated report advice last.
List<DueTest> dueTests(List<Report> reports, List<Marker> markers) {
  final out = <DueTest>[];

  // 1. Lab groups, by the last date any marker in the group was tested.
  final byCat = <String, List<Marker>>{};
  for (final m in markers) {
    byCat.putIfAbsent(m.cat, () => []).add(m);
  }
  byCat.forEach((cat, ms) {
    final gap = kRecheckMonths[cat] ?? (0, 0);
    String last = '';
    for (final m in ms) {
      final d = m.pts.isEmpty ? '' : m.pts.last.date;
      if (d.compareTo(last) > 0) last = d;
    }
    final lastDay = parseDate(last);
    if (lastDay == null) return;
    // Out of range when the group's most recent value is outside its range.
    final bad = ms.where((m) => m.pts.isNotEmpty && m.pts.last.date == last && statusOf(m.pts.last.v, m.lo, m.hi).isOut).toList();
    final months = bad.isNotEmpty ? gap.$2 : gap.$1;
    if (months == 0) return;
    final names = (bad.isNotEmpty ? bad : ms).map((m) => m.name).take(3).join(', ');
    out.add(DueTest(
      cat,
      _ymd(_addMonths(lastDay, months)),
      last,
      bad.isNotEmpty
          ? '$names out of range on ${fmtDate(last)}; a common recheck gap is $months months'
          : 'Last tested ${fmtDate(last)} ($names); a common recheck gap is $months months',
    ));
  });

  // 2. Follow-up advice from the newest record of each kind.
  final newest = <String, Report>{};
  for (final r in reports) {
    final k = r.isLab ? 'lab' : '${r.category}|${r.displayTitle.toLowerCase()}';
    newest[k] = r;
  }
  for (final r in newest.values) {
    final from = parseDate(r.date);
    if (from == null) continue;
    for (final f in r.followUp) {
      final at = _afterGap(f, from);
      out.add(DueTest(f, at == null ? '' : _ymd(at), r.date, 'From your ${r.displayTitle} on ${fmtDate(r.date)}',
          fromReport: true));
    }
  }

  out.sort((a, b) {
    if (a.due.isEmpty != b.due.isEmpty) return a.due.isEmpty ? 1 : -1;
    return a.due.compareTo(b.due);
  });
  return out;
}
