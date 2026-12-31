import 'package:flutter/material.dart';

import '../due.dart';
import '../main.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'marker_detail.dart';
import 'scan_detail.dart';
import 'summary_sheet.dart';

class OverviewScreen extends StatelessWidget {
  const OverviewScreen({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) => ListView(
          padding: EdgeInsets.zero,
          children: [
            const _Hero(),
            if (store.due.isNotEmpty) const _Due(),
            if (store.latest != null) const _Changes(),
            if (store.scans.isNotEmpty) const _Scans(),
            const _Disclaimer(),
          ],
        ),
      );
}

class _Hero extends StatelessWidget {
  const _Hero();
  @override
  Widget build(BuildContext context) {
    final b = context.bw;
    final l = store.latest, p = store.previous;
    final cur = store.current, flag = store.flagged;
    final better = store.markers.where((m) => m.trend == Trend.better).length;
    final worse = store.markers.where((m) => m.trend == Trend.worse).length;
    final headline = store.brief?['headline']?.toString();
    final ink = b.fieldInk;

    final left = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(
        l == null ? (store.reports.isEmpty ? 'No records yet' : 'No lab tests yet') : 'Latest lab report · ${fmtDate(l.date)}${l.lab.isNotEmpty ? ' · ${l.lab}' : ''}',
        style: TextStyle(color: ink.withValues(alpha: .85), fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 12),
      Text(
        l == null
            ? (store.active.relation == 'Me' ? 'Your medical records, in one place' : '${store.active.name}\'s medical records, in one place')
            : (headline?.isNotEmpty == true ? headline! : '${flag.length} of ${cur.length} markers outside range'),
        style: context.tt.headlineLarge?.copyWith(color: ink, fontSize: 40),
      ),
      const SizedBox(height: 14),
      Text(
        l == null
            ? 'Add blood tests, scans and other reports as a PDF or photo. medfolio tracks every lab marker over time, explains scan findings in plain words, and shows what changed and why.'
            : p == null
                ? 'This is your first report. Add the next one to see how each marker changes.'
                : 'Compared with ${fmtDate(p.date)}: $better markers moved towards normal and $worse moved away.',
        style: TextStyle(color: ink, fontSize: 17, height: 1.45),
      ),
      const SizedBox(height: 22),
      if (l != null)
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: ink, width: 2),
            borderRadius: BorderRadius.circular(14),
          ),
          child: IntrinsicHeight(
            child: Row(children: [
              _Stat('${flag.length}', 'Out of range', ink),
              VerticalDivider(color: ink, width: 2, thickness: 2),
              _Stat(p == null ? '–' : '$better', 'Improved', ink),
              VerticalDivider(color: ink, width: 2, thickness: 2),
              _Stat(p == null ? '–' : '$worse', 'Worsened', ink),
            ]),
          ),
        ),
      const SizedBox(height: 22),
      Wrap(spacing: 10, runSpacing: 10, children: [
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: ink, foregroundColor: b.field),
          onPressed: () {
            if (l == null) {
              Shell.openAdd(context);
            } else {
              Nav.go(3);
            }
          },
          child: Text(l == null ? 'Add your first record' : 'Get AI health brief'),
        ),
        OutlinedButton(
          style: OutlinedButton.styleFrom(foregroundColor: ink, side: BorderSide(color: ink, width: 2)),
          onPressed: () => l == null ? Shell.openSettings(context) : Shell.openAdd(context),
          child: Text(l == null ? 'Import a backup' : 'Add a report'),
        ),
        if (store.reports.isNotEmpty)
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: ink, side: BorderSide(color: ink, width: 2)),
            onPressed: () => openSummary(context),
            icon: const Icon(Icons.description_outlined, size: 18),
            label: const Text('Doctor visit summary'),
          ),
      ]),
    ]);

    return Container(
      color: b.field,
      child: Wrap1240(
        padding: const EdgeInsets.fromLTRB(20, 32, 20, 36),
        child: LayoutBuilder(builder: (context, c) {
          final grid = const _SystemGrid();
          if (c.maxWidth >= 860) {
            return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(flex: 10, child: left),
              const SizedBox(width: 40),
              Expanded(flex: 12, child: grid),
            ]);
          }
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [left, const SizedBox(height: 28), grid]);
        }),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String n, label;
  final Color ink;
  const _Stat(this.n, this.label, this.ink);
  @override
  Widget build(BuildContext context) => Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(n, style: TextStyle(color: ink, fontSize: 40, fontWeight: FontWeight.w800, height: 1)),
            const SizedBox(height: 4),
            Text(label, style: TextStyle(color: ink, fontWeight: FontWeight.w600, fontSize: 14)),
          ]),
        ),
      );
}

class _SystemGrid extends StatelessWidget {
  const _SystemGrid();
  @override
  Widget build(BuildContext context) {
    final b = context.bw;
    final cur = store.current;
    final cats = store.labs.isEmpty
        ? kCats.take(12).toList()
        : kCats.where((c) => cur.any((m) => m.cat == c)).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        decoration: BoxDecoration(
          color: b.card,
          border: Border.all(color: b.fieldInk, width: 2),
          borderRadius: BorderRadius.circular(16),
        ),
        clipBehavior: Clip.antiAlias,
        child: LayoutBuilder(builder: (context, c) {
          final cols = (c.maxWidth / 150).floor().clamp(2, 4);
          final w = c.maxWidth / cols;
          return Wrap(children: [
            for (final cat in cats)
              SizedBox(
                width: w,
                child: _Tile(cat: cat, ms: cur.where((m) => m.cat == cat).toList(), empty: store.labs.isEmpty),
              ),
          ]);
        }),
      ),
      const SizedBox(height: 10),
      Text(
        'Each dot is one marker in your latest report. Red dots are outside the lab\'s range. Tap a system to see its markers.',
        style: TextStyle(color: b.fieldInk.withValues(alpha: .9), fontSize: 14),
      ),
    ]);
  }
}

class _Tile extends StatelessWidget {
  final String cat;
  final List<Marker> ms;
  final bool empty;
  const _Tile({required this.cat, required this.ms, required this.empty});
  @override
  Widget build(BuildContext context) {
    final b = context.bw;
    final f = ms.where((m) => m.st.isOut).length;
    return Material(
      color: f > 0 ? b.pink : b.card,
      child: InkWell(
        onTap: empty
            ? null
            : () {
                Nav.cat.value = cat;
                Nav.go(2);
              },
        child: Container(
          constraints: const BoxConstraints(minHeight: 118),
          decoration: BoxDecoration(
            border: Border(right: BorderSide(color: b.line, width: 1), bottom: BorderSide(color: b.line, width: 1)),
          ),
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(cat, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            const SizedBox(height: 4),
            Text(
              empty
                  ? 'No data'
                  : f > 0
                      ? '$f of ${ms.length} out of range'
                      : 'All ${ms.length} in range',
              style: TextStyle(
                  color: f > 0 ? b.bad : b.mute, fontWeight: f > 0 ? FontWeight.w700 : FontWeight.w500, fontSize: 14),
            ),
            const SizedBox(height: 10),
            Wrap(spacing: 4, runSpacing: 4, children: [
              for (final m in (empty ? <Marker>[] : ms))
                Tooltip(
                  message: m.name,
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(color: m.st.isOut ? b.bad : b.ok, shape: BoxShape.circle),
                  ),
                ),
              if (empty)
                for (var i = 0; i < 3; i++)
                  Container(width: 10, height: 10, decoration: BoxDecoration(color: b.soft, shape: BoxShape.circle)),
            ]),
          ]),
        ),
      ),
    );
  }
}

class _Changes extends StatelessWidget {
  const _Changes();
  @override
  Widget build(BuildContext context) {
    final b = context.bw;
    final p = store.previous, l = store.latest!;
    final better = store.markers.where((m) => m.trend == Trend.better).toList()..sort((a, c) => a.dd.compareTo(c.dd));
    final worse = store.markers.where((m) => m.trend == Trend.worse).toList()..sort((a, c) => c.dd.compareTo(a.dd));

    Widget list(String title, Trend t, List<Marker> ms, Color bg) => Container(
          color: bg,
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              TrendChip(t),
              const SizedBox(width: 8),
              Flexible(child: Text(title, style: context.tt.titleMedium)),
            ]),
            const SizedBox(height: 6),
            if (ms.isEmpty) Padding(padding: const EdgeInsets.all(8), child: Text('None', style: TextStyle(color: b.mute))),
            for (final m in ms.take(8))
              InkWell(
                onTap: () => MarkerDetail.open(context, m.key),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(m.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                        Text('${m.unit} · range ${m.range} · ${m.st.label}',
                            style: TextStyle(color: b.mute, fontSize: 13)),
                      ]),
                    ),
                    Text('${m.prev!.display} → ${m.cur!.display}',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontFeatures: [FontFeature.tabularFigures()])),
                  ]),
                ),
              ),
          ]),
        );

    return Wrap1240(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionHead(
          'What changed since your last report',
          sub: p == null
              ? 'Add your next report to see what improved and what slipped.'
              : 'From ${fmtDate(p.date)} to ${fmtDate(l.date)}. Tap any marker for its trend.',
          action: OutlinedButton(onPressed: () => Nav.go(2), child: const Text('See all markers')),
        ),
        if (p != null)
          Container(
            decoration: BoxDecoration(
              border: Border.all(color: b.line, width: 2),
              borderRadius: BorderRadius.circular(16),
            ),
            clipBehavior: Clip.antiAlias,
            child: LayoutBuilder(builder: (context, c) {
              final a = list('Moved towards normal', Trend.better, better, b.card);
              final z = list('Moved away from normal', Trend.worse, worse, b.pinkSoft);
              if (c.maxWidth >= 700) {
                return IntrinsicHeight(
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Expanded(child: a),
                    VerticalDivider(color: b.line, width: 2, thickness: 2),
                    Expanded(child: z),
                  ]),
                );
              }
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [a, Divider(color: b.line, height: 2, thickness: 2), z]);
            }),
          ),
      ]),
    );
  }
}

class _Due extends StatefulWidget {
  const _Due();
  @override
  State<_Due> createState() => _DueState();
}

class _DueState extends State<_Due> {
  bool all = false;

  @override
  Widget build(BuildContext context) {
    final b = context.bw;
    final today = DateTime.now();
    final list = store.due;
    final dated = list.where((d) => d.due.isNotEmpty).toList();
    final undated = list.where((d) => d.due.isEmpty).toList();
    final soon = dated.where((d) => d.daysLeft(today) <= 60).toList();
    final shown = all ? dated : (soon.isNotEmpty ? soon : dated.take(2).toList());
    final nOver = dated.where((d) => d.overdue(today)).length;

    String when(DueTest d) {
      final n = d.daysLeft(today);
      if (n < 0) return 'Due ${fmtDate(d.due)} · ${-n} day${n == -1 ? '' : 's'} ago';
      if (n == 0) return 'Due today';
      if (n <= 60) return 'Due ${fmtDate(d.due)} · in $n day${n == 1 ? '' : 's'}';
      return 'Due ${fmtDate(d.due)}';
    }

    Widget row(DueTest d) {
      final over = d.overdue(today);
      return Container(
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: b.soft))),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(over ? Icons.event_busy : Icons.event_outlined, color: over ? b.bad : b.mute, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(d.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              if (d.due.isNotEmpty)
                Text(when(d), style: TextStyle(color: over ? b.bad : null, fontWeight: FontWeight.w600, fontSize: 14)),
              Text(d.why, style: TextStyle(color: b.mute, fontSize: 13)),
            ]),
          ),
        ]),
      );
    }

    return Wrap1240(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionHead(
          'Tests due',
          sub: nOver > 0
              ? '$nOver overdue. Based on when each group was last tested and advice in your reports; your doctor may suggest other timing.'
              : 'Based on when each group was last tested and advice in your reports; your doctor may suggest other timing.',
          action: dated.length > shown.length || all
              ? OutlinedButton(
                  onPressed: () => setState(() => all = !all), child: Text(all ? 'Show fewer' : 'Show all ${dated.length}'))
              : null,
        ),
        Container(
          decoration: BoxDecoration(border: Border.all(color: b.line, width: 2), borderRadius: BorderRadius.circular(16)),
          clipBehavior: Clip.antiAlias,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final d in shown) row(d),
            if (undated.isNotEmpty && (all || shown.isEmpty)) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Text('Your reports also mention', style: context.tt.titleSmall),
              ),
              for (final d in undated) row(d),
            ] else if (undated.isNotEmpty)
              TextButton(
                onPressed: () => setState(() => all = true),
                child: Text('${undated.length} more from your reports\' advice'),
              ),
          ]),
        ),
      ]),
    );
  }
}

class _Scans extends StatelessWidget {
  const _Scans();
  @override
  Widget build(BuildContext context) {
    final sc = store.scans.take(6).toList();
    return Wrap1240(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionHead('Scans and other reports',
            sub: 'Imaging, ECGs and other reports, explained in plain words.',
            action: OutlinedButton(onPressed: () => Nav.go(4), child: const Text('See all records'))),
        LayoutBuilder(builder: (context, c) {
          final cols = (c.maxWidth / 300).floor().clamp(1, 3);
          const gap = 16.0;
          final w = (c.maxWidth - gap * (cols - 1)) / cols;
          return Wrap(spacing: gap, runSpacing: gap, children: [
            for (final r in sc) SizedBox(width: w, child: ScanCard(r)),
          ]);
        }),
      ]),
    );
  }
}

class _Disclaimer extends StatelessWidget {
  const _Disclaimer();
  @override
  Widget build(BuildContext context) => Container(
        color: context.cs.onSurface,
        child: Wrap1240(
          child: Text(
            'medfolio is for understanding your results, not for diagnosis. AI explanations can be wrong. '
            'Always confirm with your doctor before changing medicines, supplements or treatment. '
            'If a result is far outside range or you feel unwell, seek medical care promptly.',
            style: TextStyle(color: context.cs.surface, fontSize: 14, height: 1.5),
          ),
        ),
      );
}
