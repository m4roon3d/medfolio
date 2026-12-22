import 'package:flutter/material.dart';

import '../ai.dart';
import '../main.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'people.dart';
import 'record_edit.dart';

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
        Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          CategoryPill(r.category),
          r.flags.isEmpty
              ? Pill('Nothing flagged', bg: b.field.withValues(alpha: .2), fg: b.ok)
              : Pill('${r.flags.length} finding${r.flags.length == 1 ? '' : 's'} to discuss', bg: b.pink, fg: b.bad),
        ]),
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

  Report? get r => store.allReports.where((x) => x.id == widget.id).firstOrNull;

  Future<void> explain() async {
    final rep = r;
    if (rep == null || busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final res = await store.ai.json(
        '$kRules\n\nThe person\'s records (lab results and other reports):\n${store.context(rep.personId)}\n\n'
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
    final who = store.personById(rep.personId);
    return Scaffold(
      appBar: AppBar(title: Text(rep.displayTitle), actions: [
        IconButton(
          tooltip: 'Edit record',
          icon: const Icon(Icons.edit_outlined),
          onPressed: () => editRecord(context, rep).then((_) => mounted ? setState(() {}) : null),
        ),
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
                if (who != null && store.people.length > 1)
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    PersonAvatar(who, size: 22),
                    const SizedBox(width: 6),
                    Text(who.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                  ]),
                Text(fmtDate(rep.date), style: const TextStyle(fontWeight: FontWeight.w700)),
                CategoryPill(rep.category),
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
              if (store.comparableBefore(rep).isNotEmpty) ...[
                const SizedBox(height: 22),
                CompareCard(rep),
              ],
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

String _recordText(Report r) {
  final b = StringBuffer('${r.displayTitle} on ${r.date}');
  if (r.lab.isNotEmpty) b.write(' at ${r.lab}');
  b.writeln('.');
  if (r.modality.isNotEmpty || r.bodyPart.isNotEmpty) b.writeln('Type: ${r.modality} ${r.bodyPart}'.trim());
  if (r.findings.isNotEmpty) b.writeln('Findings: ${r.findings.join('; ')}');
  if (r.impression.isNotEmpty) b.writeln('Impression: ${r.impression}');
  if (r.results.isNotEmpty) {
    b.writeln('Measurements: ${r.results.map((x) => '${x.name} ${x.display} ${x.unit} (ref ${rangeText(x.lo, x.hi)})').join(', ')}');
  }
  return b.toString();
}

/// Compares a scan or other report with an earlier one of the same person.
class CompareCard extends StatefulWidget {
  final Report r;
  const CompareCard(this.r, {super.key});
  @override
  State<CompareCard> createState() => _CompareCardState();
}

class _CompareCardState extends State<CompareCard> {
  String? prevId;
  bool busy = false;
  String? error;

  @override
  void initState() {
    super.initState();
    final list = store.comparableBefore(widget.r);
    // Pre-select the earlier report when it is clearly the same kind of study.
    final same = list.where((o) => store.isSameStudy(widget.r, o)).toList();
    prevId = (same.isNotEmpty ? same.first : list.first).id;
  }

  Future<void> compare(Report prev) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    final r = widget.r;
    try {
      final res = await store.ai.json(
        '$kRules\n\nPerson: ${store.personById(r.personId)?.describe() ?? 'adult'}.\n\n'
        'EARLIER REPORT\n${_recordText(prev)}\nLATEST REPORT\n${_recordText(r)}\n'
        'Compare the latest report with the earlier one. Only describe changes the two reports actually show; '
        'if they examine different things, say so plainly. Return JSON only: '
        '{"overall":"better|worse|stable|mixed|different","summary":"2-4 sentences in plain words on what changed between the two dates",'
        '"changes":[{"what":"finding or measurement","before":"as in the earlier report, short","now":"as in the latest report, short",'
        '"direction":"better|worse|same|new|resolved","note":"one short plain sentence"}],'
        '"meaning":["2-4 points on what the changes may mean, as possibilities"],'
        '"doctor":["2-4 questions to ask the doctor about the change"]}',
        maxTokens: 5000,
      );
      await store.putInsight(store.compareInsightId(r, prev), res);
    } catch (e) {
      error = e.toString();
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final b = context.bw;
    final r = widget.r;
    final list = store.comparableBefore(r);
    if (list.isEmpty) return const SizedBox.shrink();
    final prev = list.firstWhere((o) => o.id == prevId, orElse: () => list.first);
    final ins = store.insights[store.compareInsightId(r, prev)];
    final same = store.isSameStudy(r, prev);
    return BCard(
      padding: const EdgeInsets.all(18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.compare_arrows, color: b.bad),
          const SizedBox(width: 8),
          Expanded(child: Text('Compare over time', style: context.tt.titleMedium)),
        ]),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          key: ValueKey('cmp-${r.id}-${list.length}'),
          initialValue: prev.id,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Earlier report'),
          items: [
            for (final o in list)
              DropdownMenuItem(
                value: o.id,
                child: Text('${o.displayTitle} · ${fmtDate(o.date)}', overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (v) => setState(() {
            prevId = v;
            error = null;
          }),
        ),
        if (!same) ...[
          const SizedBox(height: 8),
          Text('This looks like a different kind of test, so the comparison may be limited.',
              style: TextStyle(color: b.mute, fontSize: 13)),
        ],
        const SizedBox(height: 12),
        if (ins != null) ...[
          _Comparison(ins, prev: prev, now: r),
          const SizedBox(height: 10),
        ],
        if (busy)
          Spinner('${store.aiConfig.label} is comparing the two reports…')
        else
          ins == null
              ? FilledButton.icon(
                  onPressed: () => compare(prev),
                  icon: const Icon(Icons.auto_awesome, size: 18),
                  label: Text('Compare with ${fmtDate(prev.date)}'))
              : OutlinedButton.icon(
                  onPressed: () => compare(prev), icon: const Icon(Icons.refresh, size: 18), label: const Text('Compare again')),
        if (error != null) ...[const SizedBox(height: 10), ErrorText(error!)],
      ]),
    );
  }
}

class _Comparison extends StatelessWidget {
  final Map<String, dynamic> c;
  final Report prev, now;
  const _Comparison(this.c, {required this.prev, required this.now});
  @override
  Widget build(BuildContext context) {
    final b = context.bw;
    final overall = c['overall']?.toString() ?? '';
    final label = {
      'better': 'Improved',
      'worse': 'Worse',
      'stable': 'Stable',
      'mixed': 'Mixed changes',
      'different': 'Different tests',
    }[overall];
    final changes = (c['changes'] is List ? c['changes'] as List : const []).whereType<Map>().toList();
    (IconData, Color) dir(String d) => switch (d) {
          'better' || 'resolved' => (Icons.check_circle_outline, b.ok),
          'worse' => (Icons.warning_amber_rounded, b.bad),
          'new' => (Icons.add_circle_outline, b.bad),
          _ => (Icons.drag_handle, b.mute),
        };
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (label != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: overall == 'better' || overall == 'stable'
              ? Pill(label, bg: b.field.withValues(alpha: .2), fg: b.ok)
              : overall == 'worse'
                  ? Pill(label, bg: b.pink, fg: b.bad)
                  : Pill(label, bg: b.soft, fg: b.mute),
        ),
      Text(c['summary']?.toString() ?? '', style: const TextStyle(fontSize: 16, height: 1.5)),
      if (changes.isNotEmpty) ...[
        const SizedBox(height: 12),
        Text('${shortDate(prev.date)} → ${shortDate(now.date)}', style: context.tt.titleSmall),
        const SizedBox(height: 4),
        for (final x in changes)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(
                padding: const EdgeInsets.only(top: 2, right: 10),
                child: Icon(dir(x['direction']?.toString() ?? '').$1, size: 20, color: dir(x['direction']?.toString() ?? '').$2),
              ),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(x['what']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w800)),
                  if ((x['before'] ?? '').toString().isNotEmpty || (x['now'] ?? '').toString().isNotEmpty)
                    Text('${x['before'] ?? '—'}  →  ${x['now'] ?? '—'}', style: TextStyle(color: b.mute, fontSize: 14)),
                  if ((x['note'] ?? '').toString().isNotEmpty)
                    Text(x['note'].toString(), style: const TextStyle(fontSize: 14, height: 1.4)),
                ]),
              ),
            ]),
          ),
      ],
      Bullets('What it may mean', strList(c['meaning'])),
      Bullets('Ask your doctor', strList(c['doctor'])),
      const SizedBox(height: 8),
      Text('Comparison by ${store.aiConfig.label} · not a diagnosis.', style: TextStyle(color: b.mute, fontSize: 13)),
    ]);
  }
}
