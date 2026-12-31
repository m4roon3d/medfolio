import 'package:flutter/material.dart';

import '../main.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'marker_detail.dart';
import 'scan_detail.dart';
import 'summary_sheet.dart';

class AttentionScreen extends StatelessWidget {
  const AttentionScreen({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final flag = store.flagged;
          return ListView(children: [
            Wrap1240(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SectionHead(
                  store.labs.isEmpty
                      ? 'What needs attention'
                      : flag.isEmpty
                          ? 'Everything is in range'
                          : '${flag.length} markers need attention',
                  sub: 'Markers outside the lab\'s reference range in your latest report, worst first.',
                  action: store.reports.isEmpty
                      ? null
                      : OutlinedButton.icon(
                          onPressed: () => openSummary(context),
                          icon: const Icon(Icons.description_outlined, size: 18),
                          label: const Text('Doctor visit summary')),
                ),
                if (store.labs.isEmpty)
                  EmptyState(
                    title: 'Nothing to show yet',
                    body: 'Add your first report and the markers that need attention appear here.',
                    action: FilledButton(onPressed: () => Shell.openAdd(context), child: const Text('Add report')),
                  )
                else
                  LayoutBuilder(builder: (context, c) {
                    final cols = (c.maxWidth / 300).floor().clamp(1, 4);
                    const gap = 16.0;
                    final w = (c.maxWidth - gap * (cols - 1)) / cols;
                    return Wrap(spacing: gap, runSpacing: gap, children: [
                      for (final m in flag) SizedBox(width: w, child: _FlagCard(m)),
                    ]);
                  }),
                if (store.scans.any((r) => r.flags.isNotEmpty)) ...[
                  const SizedBox(height: 32),
                  const SectionHead('Scans and reports with findings',
                      sub: 'Notable findings from your scans and other reports to discuss with your doctor.'),
                  LayoutBuilder(builder: (context, c) {
                    final cols = (c.maxWidth / 300).floor().clamp(1, 3);
                    const gap = 16.0;
                    final w = (c.maxWidth - gap * (cols - 1)) / cols;
                    return Wrap(spacing: gap, runSpacing: gap, children: [
                      for (final r in store.scans.where((r) => r.flags.isNotEmpty)) SizedBox(width: w, child: ScanCard(r)),
                    ]);
                  }),
                ],
              ]),
            ),
          ]);
        },
      );
}

class _FlagCard extends StatelessWidget {
  final Marker m;
  const _FlagCard(this.m);
  @override
  Widget build(BuildContext context) {
    final b = context.bw;
    return BCard(
      onTap: () => MarkerDetail.open(context, m.key),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(m.name, style: context.tt.titleMedium),
              Text(m.cat, style: TextStyle(color: b.mute, fontSize: 13)),
            ]),
          ),
          StatusChip(m.st),
        ]),
        const SizedBox(height: 10),
        Text.rich(TextSpan(children: [
          TextSpan(text: m.cur!.display, style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, height: 1)),
          TextSpan(text: '  ${m.unit}', style: TextStyle(fontSize: 15, color: b.mute, fontWeight: FontWeight.w600)),
        ])),
        const SizedBox(height: 10),
        RangeBar(m),
        const SizedBox(height: 4),
        Text(
          'Range ${m.range}${m.prev != null ? ' · was ${m.prev!.display} on ${fmtDate(m.prev!.date)}' : ''}',
          style: TextStyle(color: b.mute, fontSize: 14),
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          FilledButton(
            onPressed: () => MarkerDetail.open(context, m.key, explain: true),
            child: const Text('Why & fixes'),
          ),
          OutlinedButton(onPressed: () => MarkerDetail.open(context, m.key), child: const Text('Trend')),
        ]),
      ]),
    );
  }
}
