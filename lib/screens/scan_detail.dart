import 'package:flutter/material.dart';

import '../ai.dart';
import '../main.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

IconData modalityIcon(String m) {
  final s = m.toLowerCase();
  if (s.contains('ecg') || s.contains('echo') || s.contains('tmt') || s.contains('holter')) return Icons.monitor_heart_outlined;
  if (s.contains('x-ray') || s.contains('xray') || s.contains('ct') || s.contains('mri') || s.contains('dexa')) {
    return Icons.radio_button_checked;
  }
  if (s.contains('ultra') || s.contains('usg') || s.contains('doppler')) return Icons.waves;
  if (s.contains('patho') || s.contains('biopsy') || s.contains('cyto')) return Icons.biotech_outlined;
  if (s.contains('endo') || s.contains('colono')) return Icons.visibility_outlined;
  return Icons.description_outlined;
}

/// Card for a scan or other non-lab record.
class ScanCard extends StatelessWidget {
  final Report r;
  const ScanCard(this.r, {super.key});
  @override
  Widget build(BuildContext context) {
    final b = context.bw;
    return BCard(
      onTap: () => ScanDetail.open(context, r.id),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: b.panel, borderRadius: BorderRadius.circular(12)),
            child: Icon(modalityIcon(r.modality), color: b.bad),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r.displayTitle, style: context.tt.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
              Text(fmtDate(r.date), style: TextStyle(color: b.mute, fontSize: 13)),
            ]),
          ),
        ]),
        if (r.impression.isNotEmpty || r.summary.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(r.summary.isNotEmpty ? r.summary : r.impression,
              maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, height: 1.4)),
        ],
        const SizedBox(height: 10),
        r.flags.isEmpty
            ? Pill('Nothing flagged', bg: b.field.withValues(alpha: .2), fg: b.ok)
            : Pill('${r.flags.length} finding${r.flags.length == 1 ? '' : 's'} to discuss', bg: b.pink, fg: b.bad),
      ]),
    );
  }
}

class ScanDetail extends StatefulWidget {
  final String id;
  const ScanDetail({super.key, required this.id});
  static Future<void> open(BuildContext c, String id) =>
      Navigator.of(c).push(MaterialPageRoute(builder: (_) => ScanDetail(id: id)));
  @override
  State<ScanDetail> createState() => _ScanDetailState();
}

class _ScanDetailState extends State<ScanDetail> {
  bool busy = false;
  String? error;

  Report? get r => store.reports.where((x) => x.id == widget.id).firstOrNull;

  Future<void> explain() async {
    final rep = r;
    if (rep == null || busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final res = await store.ai.json(
        '$kRules\n\nThe person\'s records (lab results and other reports):\n${store.context()}\n\n'
        'Focus report: ${rep.displayTitle} on ${rep.date}${rep.lab.isNotEmpty ? ' at ${rep.lab}' : ''}.\n'
        'Findings: ${rep.findings.join('; ')}\nImpression: ${rep.impression}\n'
        '${rep.results.isNotEmpty ? 'Measurements: ${rep.results.map((x) => '${x.name} ${x.display} ${x.unit} (ref ${rangeText(x.lo, x.hi)})').join(', ')}\n' : ''}'
        'Explain this report to them. Return JSON only: '
        '{"plain":"3-5 sentences explaining what the report says in everyday words, defining any medical terms",'
        '"terms":[{"term":"medical word from the report","meaning":"short plain meaning"}],'
        '"matters":["2-5 points on what matters most and why, linking to their lab results where relevant"],'
        '"causes":["common reasons for the abnormal findings, as possibilities"],'
        '"helps":["practical steps that can help, if any"],'
        '"doctor":["3-5 questions to ask their doctor"],'
        '"urgency":"routine|soon|urgent"}',
        maxTokens: 6000,
      );
      await store.putInsight(store.scanInsightId(rep), res);
    } catch (e) {
      error = e.toString();
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final rep = r;
    final b = context.bw;
    if (rep == null) {
      return Scaffold(appBar: AppBar(), body: const Center(child: Text('This record was deleted.')));
    }
    final ins = store.insights[store.scanInsightId(rep)];
    Widget block(String t, Widget child) => Padding(
          padding: const EdgeInsets.only(top: 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t, style: context.tt.titleLarge),
            const SizedBox(height: 8),
            child,
          ]),
        );
    return Scaffold(
      appBar: AppBar(title: Text(rep.displayTitle), actions: [
        IconButton(
          tooltip: 'Delete record',
          icon: const Icon(Icons.delete_outline),
          onPressed: () async {
            final ok = await showDialog<bool>(
              context: context,
              builder: (c) => AlertDialog(
                title: const Text('Delete this record?'),
                content: Text('${rep.displayTitle} from ${fmtDate(rep.date)} will be removed from this device.'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
                  FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
                ],
              ),
            );
            if (ok == true) {
              await store.deleteReport(rep.id);
              if (context.mounted) Navigator.pop(context);
            }
          },
        ),
      ]),
      body: ListView(children: [
        Wrap1240(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 10, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text(fmtDate(rep.date), style: const TextStyle(fontWeight: FontWeight.w700)),
                if (rep.modality.isNotEmpty) Pill(rep.modality, bg: b.panel, fg: context.cs.onSurface),
                if (rep.bodyPart.isNotEmpty) Pill(rep.bodyPart, bg: b.panel, fg: context.cs.onSurface),
                if (rep.lab.isNotEmpty) Text(rep.lab, style: TextStyle(color: b.mute)),
              ]),
              if (rep.summary.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 18),
                  child: BCard(
                    color: b.field,
                    padding: const EdgeInsets.all(18),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('In plain words', style: context.tt.titleMedium?.copyWith(color: b.fieldInk)),
                      const SizedBox(height: 6),
                      Text(rep.summary, style: TextStyle(color: b.fieldInk, fontSize: 17, height: 1.45)),
                    ]),
                  ),
                ),
              if (rep.flags.isNotEmpty)
                block(
                    'To discuss with your doctor',
                    BCard(
                      color: b.pinkSoft,
                      child: Bullets('', rep.flags),
                    )),
              if (rep.impression.isNotEmpty)
                block('Impression', Text(rep.impression, style: const TextStyle(fontSize: 16, height: 1.5))),
              if (rep.findings.isNotEmpty) block('Findings', Bullets('', rep.findings)),
              if (rep.results.isNotEmpty)
                block(
                  'Measurements',
                  Column(children: [
                    for (final x in rep.results)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(children: [
                          Expanded(child: Text(x.name, style: const TextStyle(fontWeight: FontWeight.w600))),
                          Text('${x.display} ${x.unit}',
                              style: TextStyle(fontWeight: FontWeight.w800, color: x.status.isOut ? b.bad : null)),
                          const SizedBox(width: 10),
                          Text(rangeText(x.lo, x.hi), style: TextStyle(color: b.mute, fontSize: 13)),
                        ]),
                      ),
                  ]),
                ),
              if (rep.followUp.isNotEmpty) block('Follow-up mentioned', Bullets('', rep.followUp)),
              const SizedBox(height: 22),
              BCard(
                color: b.panel,
                padding: const EdgeInsets.all(18),
                child: ins == null
                    ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Explain this report', style: context.tt.titleMedium),
                        const SizedBox(height: 6),
                        Text('${store.aiConfig.label} explains the medical terms, what matters, and what to ask your doctor.',
                            style: TextStyle(color: b.mute)),
                        const SizedBox(height: 12),
                        if (busy)
                          Spinner('${store.aiConfig.label} is reading this report…')
                        else
                          FilledButton.icon(
                              onPressed: explain,
                              icon: const Icon(Icons.auto_awesome, size: 18),
                              label: const Text('Explain with AI')),
                        if (error != null) ...[const SizedBox(height: 10), ErrorText(error!)],
                      ])
                    : _ScanInsight(ins, busy: busy, onRegen: explain),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => Shell.openChat(context, 'Explain my ${rep.displayTitle} from ${fmtDate(rep.date)} in simple words.'),
                icon: const Icon(Icons.chat_bubble_outline, size: 18),
                label: const Text('Ask a question about it'),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _ScanInsight extends StatelessWidget {
  final Map<String, dynamic> r;
  final bool busy;
  final VoidCallback onRegen;
  const _ScanInsight(this.r, {required this.busy, required this.onRegen});
  @override
  Widget build(BuildContext context) {
    final b = context.bw;
    final urg = r['urgency']?.toString() ?? '';
    final urgText = {
      'routine': 'Routine follow-up',
      'soon': 'Discuss with your doctor soon',
      'urgent': 'Seek medical advice promptly',
    }[urg];
    final terms = (r['terms'] is List ? r['terms'] as List : const []).whereType<Map>().toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (urgText != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: urg == 'routine'
              ? Pill(urgText, bg: b.field.withValues(alpha: .2), fg: b.ok)
              : Pill(urgText, bg: b.pink, fg: b.bad),
        ),
      Text('What it says', style: context.tt.titleMedium),
      const SizedBox(height: 4),
      Text(r['plain']?.toString() ?? '', style: const TextStyle(fontSize: 16, height: 1.5)),
      if (terms.isNotEmpty) ...[
        const SizedBox(height: 14),
        Text('Medical terms', style: context.tt.titleMedium),
        const SizedBox(height: 4),
        for (final t in terms)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Text.rich(TextSpan(style: const TextStyle(fontSize: 15, height: 1.4), children: [
              TextSpan(text: '${t['term']}: ', style: const TextStyle(fontWeight: FontWeight.w800)),
              TextSpan(text: t['meaning']?.toString() ?? ''),
            ])),
          ),
      ],
      Bullets('What matters most', strList(r['matters'])),
      Bullets('Possible reasons', strList(r['causes'])),
      Bullets('What can help', strList(r['helps'])),
      Bullets('Ask your doctor', strList(r['doctor'])),
      const SizedBox(height: 14),
      Text('Explanation by ${store.aiConfig.label} · not a diagnosis.', style: TextStyle(color: b.mute, fontSize: 13)),
      const SizedBox(height: 10),
      busy
          ? const Spinner('Regenerating…')
          : OutlinedButton.icon(onPressed: onRegen, icon: const Icon(Icons.refresh, size: 18), label: const Text('Regenerate')),
    ]);
  }
}
