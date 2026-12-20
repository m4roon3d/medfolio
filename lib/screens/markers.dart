import 'package:flutter/material.dart';

import '../main.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'marker_detail.dart';

class MarkersScreen extends StatefulWidget {
  const MarkersScreen({super.key});
  @override
  State<MarkersScreen> createState() => _MarkersScreenState();
}

class _MarkersScreenState extends State<MarkersScreen> {
  final q = TextEditingController();
  bool only = false;

  @override
  void dispose() {
    q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([store, Nav.cat, q]),
        builder: (context, _) {
          final b = context.bw;
          final cat = Nav.cat.value;
          final s = q.text.trim().toLowerCase();
          final rows = store.markers
              .where((m) =>
                  (cat == 'All' || m.cat == cat) &&
                  (!only || m.st.isOut) &&
                  (s.isEmpty || m.name.toLowerCase().contains(s) || m.cat.toLowerCase().contains(s)))
              .toList();
          final cats = kCats.where((c) => store.markers.any((m) => m.cat == c)).toList();
          final items = <Widget>[];
          String last = '';
          for (final m in rows) {
            if (m.cat != last) {
              last = m.cat;
              items.add(Container(
                color: b.panel,
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                child: Text(m.cat, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              ));
            }
            items.add(_Row(m));
          }
          return ListView(children: [
            Wrap1240(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const SectionHead('All markers',
                    sub: 'Every test across your reports. Tap a row for its trend chart and an AI explanation.'),
                Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  SizedBox(
                    width: 320,
                    child: TextField(
                      controller: q,
                      decoration: const InputDecoration(
                        hintText: 'Search markers, e.g. LDL, vitamin',
                        prefixIcon: Icon(Icons.search),
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                        border: Border.all(color: b.line, width: 2), borderRadius: BorderRadius.circular(12)),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: cats.contains(cat) ? cat : 'All',
                        items: [
                          const DropdownMenuItem(value: 'All', child: Text('All systems')),
                          for (final c in cats) DropdownMenuItem(value: c, child: Text(c)),
                        ],
                        onChanged: (v) => Nav.cat.value = v ?? 'All',
                      ),
                    ),
                  ),
                  FilterChip(
                    label: const Text('Only out of range'),
                    selected: only,
                    onSelected: (v) => setState(() => only = v),
                  ),
                ]),
                const SizedBox(height: 18),
                if (store.labs.isEmpty)
                  const EmptyState(title: 'No markers yet', body: 'Add a report to see your markers here.')
                else
                  Container(
                    decoration: BoxDecoration(
                        border: Border.all(color: b.line, width: 2), borderRadius: BorderRadius.circular(16)),
                    clipBehavior: Clip.antiAlias,
                    child: items.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text('No markers match.', style: TextStyle(color: b.mute)))
                        : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: items),
                  ),
              ]),
            ),
          ]);
        },
      );
}

class _Row extends StatelessWidget {
  final Marker m;
  const _Row(this.m);
  @override
  Widget build(BuildContext context) {
    final b = context.bw;
    final wide = MediaQuery.sizeOf(context).width >= 700;
    final value = Text(
      '${m.cur?.display ?? '—'}',
      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: m.st.isOut ? b.bad : null),
    );
    final change = m.prev != null && m.cur != null
        ? Row(mainAxisSize: MainAxisSize.min, children: [
            TrendChip(m.trend),
            const SizedBox(width: 6),
            Text('${m.pct > 0 ? '+' : ''}${m.pct.round()}%', style: TextStyle(color: b.mute, fontSize: 13)),
          ])
        : TrendChip(m.trend);
    return InkWell(
      onTap: () => MarkerDetail.open(context, m.key),
      child: Container(
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: b.soft))),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: wide
            ? Row(children: [
                Expanded(
                  flex: 5,
                  child: Text.rich(TextSpan(children: [
                    TextSpan(text: m.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                    TextSpan(text: '  ${m.unit}', style: TextStyle(color: b.mute, fontSize: 13)),
                  ])),
                ),
                Expanded(
                    flex: 3,
                    child: Row(children: [value, if (m.st.isOut) ...[const SizedBox(width: 8), StatusChip(m.st)]])),
                Expanded(flex: 2, child: Text(m.range, style: TextStyle(color: b.mute))),
                Expanded(flex: 3, child: Align(alignment: Alignment.centerLeft, child: change)),
                Sparkline(m),
              ])
            : Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(m.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                    const SizedBox(height: 2),
                    Text('${m.unit} · range ${m.range}', style: TextStyle(color: b.mute, fontSize: 13)),
                    const SizedBox(height: 6),
                    change,
                  ]),
                ),
                const SizedBox(width: 10),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  value,
                  const SizedBox(height: 6),
                  Sparkline(m, width: 70, height: 22),
                ]),
              ]),
      ),
    );
  }
}
