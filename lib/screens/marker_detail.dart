import 'package:flutter/material.dart';

import '../ai.dart';
import '../main.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

class MarkerDetail extends StatefulWidget {
  final String markerKey;
  final bool autoExplain;
  const MarkerDetail({super.key, required this.markerKey, this.autoExplain = false});

  static Future<void> open(BuildContext c, String key, {bool explain = false}) => Navigator.of(c)
      .push(MaterialPageRoute(builder: (_) => MarkerDetail(markerKey: key, autoExplain: explain)));

  @override
  State<MarkerDetail> createState() => _MarkerDetailState();
}

class _MarkerDetailState extends State<MarkerDetail> {
  bool busy = false;
  String? error;

  Marker? get m => store.markers.where((x) => x.key == widget.markerKey).firstOrNull;

  @override
  void initState() {
    super.initState();
    final mk = m;
    if (widget.autoExplain && mk != null && store.insights[store.markerInsightId(mk)] == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => explain());
    }
  }

  Future<void> explain() async {
    final mk = m;
    if (mk == null || busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final r = await store.ai.json(
        '$kRules\n\nAll results:\n${store.context()}\n\n'
        'Focus marker: ${mk.name}. Latest ${mk.cur?.display ?? '—'} ${mk.unit} (${mk.st.label}), range ${mk.range}'
        '${mk.prev != null ? ', previously ${mk.prev!.display} on ${mk.prev!.date}' : ''}.\n'
        'Return JSON only: {"meaning":"1-2 sentences on what this marker measures",'
        '"reading":"2-3 sentences interpreting THEIR values and trend, referencing related markers",'
        '"causes":["4-6 likely reasons in their case, most likely first"],'
        '"fixes":["5-7 concrete, practical steps"],'
        '"related":["2-4 of their other results that connect to this one and how"],'
        '"doctor":["2-4 questions or tests to ask about"],'
        '"urgency":"routine|soon|urgent"}',
      );
      await store.putInsight(store.markerInsightId(mk), r);
    } catch (e) {
      error = e.toString();
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final mk = m;
    final b = context.bw;
    if (mk == null) {
      return Scaffold(appBar: AppBar(), body: const Center(child: Text('This marker is no longer in your reports.')));
    }
    final ins = store.insights[store.markerInsightId(mk)];
    return Scaffold(
      appBar: AppBar(title: Text(mk.name)),
      body: ListView(children: [
        Wrap1240(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 10, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              StatusChip(mk.st),
              Text('${mk.cat} · ${mk.unit} · range ${mk.range}', style: TextStyle(color: b.mute)),
            ]),
            const SizedBox(height: 16),
            BCard(child: TrendChart(mk)),
            const SizedBox(height: 14),
            Wrap(spacing: 10, runSpacing: 10, children: [
              for (final p in mk.pts.reversed)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    border: Border.all(color: b.line, width: 2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p.display,
                        style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: statusOf(p.v, mk.lo, mk.hi).isOut ? b.bad : null)),
                    Text(fmtDate(p.date), style: TextStyle(color: b.mute, fontSize: 13)),
                    if (p.orig.isNotEmpty)
                      Text(p.approx ? 'Report: ${p.orig}, placed by its range' : 'Report: ${p.orig}',
                          style: TextStyle(color: b.mute, fontSize: 12)),
                  ]),
                ),
            ]),
            if (mk.pts.any((p) => p.orig.isNotEmpty)) ...[
              const SizedBox(height: 10),
              Text(
                  'Some results were reported in other units. They are shown here in ${mk.unit}'
                  '${mk.pts.any((p) => p.approx) ? '; values marked ≈ are placed by their own lab\'s range' : ''}.',
                  style: TextStyle(color: b.mute, fontSize: 13)),
            ],
            if (mk.other.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text('Not on this trend', style: context.tt.titleMedium),
              const SizedBox(height: 4),
              Text('These results use units that can\'t be compared with ${mk.unit}.',
                  style: TextStyle(color: b.mute, fontSize: 13)),
              const SizedBox(height: 6),
              for (final o in mk.other)
                Text('${fmtDate(o.date)}: ${o.display} ${o.unit} (range ${o.range})', style: const TextStyle(fontSize: 15)),
            ],
            const SizedBox(height: 20),
            BCard(
              color: b.panel,
              padding: const EdgeInsets.all(18),
              child: ins != null ? _Insight(ins, onRegen: explain, busy: busy) : _Ask(mk, busy, error, explain),
            ),
            if (error != null && ins != null) ...[const SizedBox(height: 10), ErrorText(error!)],
          ]),
        ),
      ]),
    );
  }
}

class _Ask extends StatelessWidget {
  final Marker m;
  final bool busy;
  final String? error;
  final VoidCallback onTap;
  const _Ask(this.m, this.busy, this.error, this.onTap);
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
          m.st == Status.ok ? 'What does this result mean?' : 'Why is it ${m.st.label.toLowerCase()}, and what helps?',
          style: context.tt.titleMedium,
        ),
        const SizedBox(height: 6),
        Text('${store.aiConfig.label} can explain this result using all your other markers and trends.',
            style: TextStyle(color: context.bw.mute)),
        const SizedBox(height: 14),
        if (busy)
          Spinner('${store.aiConfig.label} is reading your results…')
        else
          FilledButton.icon(onPressed: onTap, icon: const Icon(Icons.auto_awesome, size: 18), label: const Text('Explain with AI')),
        if (error != null) ...[const SizedBox(height: 12), ErrorText(error!)],
      ]);
}

class _Insight extends StatelessWidget {
  final Map<String, dynamic> r;
  final VoidCallback onRegen;
  final bool busy;
  const _Insight(this.r, {required this.onRegen, required this.busy});
  @override
  Widget build(BuildContext context) {
    final b = context.bw;
    final urg = r['urgency']?.toString() ?? '';
    final urgText = {
      'routine': 'Routine follow-up',
      'soon': 'Discuss with your doctor soon',
      'urgent': 'Seek medical advice promptly',
    }[urg];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (urgText != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: urg == 'routine'
              ? Pill(urgText, bg: b.field.withValues(alpha: .2), fg: b.ok)
              : Pill(urgText, bg: b.pink, fg: b.bad),
        ),
      Text('What it measures', style: context.tt.titleMedium),
      const SizedBox(height: 4),
      Text(r['meaning']?.toString() ?? '', style: const TextStyle(fontSize: 16, height: 1.45)),
      const SizedBox(height: 14),
      Text('What your numbers show', style: context.tt.titleMedium),
      const SizedBox(height: 4),
      Text(r['reading']?.toString() ?? '', style: const TextStyle(fontSize: 16, height: 1.45)),
      Bullets('Possible reasons', strList(r['causes'])),
      Bullets('How to improve it', strList(r['fixes'])),
      Bullets('Connected results', strList(r['related'])),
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
