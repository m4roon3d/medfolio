import 'package:flutter/material.dart';

import '../main.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'scan_detail.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});
  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  String filter = 'all'; // all | lab | scan

  Future<void> _delete(BuildContext context, Report r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete this record?'),
        content: Text(
            '${r.displayTitle} from ${fmtDate(r.date)} will be removed${r.isLab ? ', along with its ${r.results.length} results in every trend' : ''}. '
            'This can\'t be undone unless you have a backup.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true) await store.deleteReport(r.id);
  }

  Widget _labCard(BuildContext context, Report r) {
    final b = context.bw;
    return BCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: b.panel, borderRadius: BorderRadius.circular(12)),
            child: Icon(Icons.science_outlined, color: b.bad),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(fmtDate(r.date), style: context.tt.titleMedium),
              Text(r.lab.isEmpty ? 'Lab tests' : r.lab,
                  style: TextStyle(color: b.mute, fontSize: 13), maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        Text.rich(TextSpan(children: [
          TextSpan(text: '${r.results.length} markers · '),
          TextSpan(text: '${r.flagged} out of range', style: TextStyle(color: b.bad, fontWeight: FontWeight.w800)),
        ])),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          OutlinedButton(onPressed: () => Nav.go(2), child: const Text('View markers')),
          IconButton(
              tooltip: 'Delete record', onPressed: () => _delete(context, r), icon: Icon(Icons.delete_outline, color: b.bad)),
        ]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final b = context.bw;
          final all = store.reports.reversed.toList();
          final reps = all.where((r) => filter == 'all' || (filter == 'lab') == r.isLab).toList();
          final nLab = all.where((r) => r.isLab).length;
          return ListView(children: [
            Wrap1240(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SectionHead(
                  'Records',
                  sub: 'Blood tests, scans, ECGs and other reports. Stored only on this device; use Settings → Export backup to move them.',
                  action: FilledButton.icon(
                      onPressed: () => Shell.openAdd(context), icon: const Icon(Icons.add), label: const Text('Add record')),
                ),
                if (all.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final f in [
                        ('all', 'All (${all.length})'),
                        ('lab', 'Lab tests ($nLab)'),
                        ('scan', 'Scans & other (${all.length - nLab})'),
                      ])
                        ChoiceChip(
                          label: Text(f.$2),
                          selected: filter == f.$1,
                          onSelected: (_) => setState(() => filter = f.$1),
                        ),
                    ]),
                  ),
                if (all.isEmpty)
                  EmptyState(
                    title: 'No records yet',
                    body: 'Add a blood test, scan, ECG or any medical report as a PDF or photo, paste its text, or import a backup.',
                    action: Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, children: [
                      FilledButton(onPressed: () => Shell.openAdd(context), child: const Text('Add record')),
                      OutlinedButton(onPressed: () => Shell.openSettings(context), child: const Text('Import backup')),
                    ]),
                  )
                else if (reps.isEmpty)
                  Text('Nothing here yet.', style: TextStyle(color: b.mute))
                else
                  LayoutBuilder(builder: (context, c) {
                    final cols = (c.maxWidth / 280).floor().clamp(1, 4);
                    const gap = 16.0;
                    final w = (c.maxWidth - gap * (cols - 1)) / cols;
                    return Wrap(spacing: gap, runSpacing: gap, children: [
                      for (final r in reps) SizedBox(width: w, child: r.isLab ? _labCard(context, r) : ScanCard(r)),
                    ]);
                  }),
              ]),
            ),
          ]);
        },
      );
}
