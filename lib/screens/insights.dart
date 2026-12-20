import 'package:flutter/material.dart';

import '../ai.dart';
import '../main.dart';
import '../theme.dart';
import '../widgets.dart';
import 'chat.dart';

class InsightsScreen extends StatefulWidget {
  const InsightsScreen({super.key});
  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<InsightsScreen> {
  bool busy = false;
  String? error;

  Future<void> generate() async {
    if (store.reports.isEmpty) return Shell.openAdd(context);
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final r = await store.ai.json(
        '$kRules\n\nAll results:\n${store.context()}\n\n'
        'Write an overall health brief for this person. Return JSON only: '
        '{"headline":"one sentence finding, max 12 words, e.g. \'Iron is recovering but vitamin D is still low\'",'
        '"summary":"3-4 sentences on the overall picture and the main pattern linking results",'
        '"priorities":[{"title":"short title","why":"1-2 sentences linking their specific numbers","actions":["3-5 concrete steps"]}],'
        '"good":["2-5 things going well, with numbers"],'
        '"doctor":["3-6 things to raise with a doctor"],'
        '"retest":"which markers to retest and roughly when"}. Give 3-5 priorities, most important first.',
        maxTokens: 6000,
      );
      await store.putInsight(store.briefId(), r);
    } catch (e) {
      error = e.toString();
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final b = context.bw;
          final brief = store.brief;
          final side = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('AI health brief', style: context.tt.headlineMedium),
            const SizedBox(height: 10),
            const Text(
              'A plain-language read of all your reports together: what\'s driving your results, what to change first, and what to ask your doctor.',
              style: TextStyle(fontSize: 16, height: 1.45),
            ),
            const SizedBox(height: 18),
            if (busy)
              Spinner('${store.aiConfig.label} is reading every marker across your reports…')
            else
              FilledButton.icon(
                onPressed: generate,
                icon: const Icon(Icons.auto_awesome, size: 18),
                label: Text(brief == null ? 'Generate brief' : 'Regenerate brief'),
              ),
            const SizedBox(height: 8),
            Text('Uses ${store.aiConfig.label} · change in Settings.', style: TextStyle(color: b.mute, fontSize: 13)),
            const SizedBox(height: 28),
            Text('Ask about your results', style: context.tt.titleLarge),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final s in kSuggestions.take(4))
                ActionChip(label: Text(s), onPressed: () => Shell.openChat(context, s)),
            ]),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => Shell.openChat(context),
              icon: const Icon(Icons.chat_bubble_outline, size: 18),
              label: Text(store.chat.isEmpty ? 'Open chat' : 'Continue chat (${store.chat.length ~/ 2})'),
            ),
          ]);
          final out = BCard(
            padding: const EdgeInsets.all(22),
            child: error != null
                ? ErrorText(error!)
                : store.reports.isEmpty
                    ? Text('Add a report first.', style: TextStyle(color: b.mute))
                    : brief == null
                        ? Text('No brief yet. Press Generate brief to have AI read every marker and trend across your reports.',
                            style: TextStyle(color: b.mute, fontSize: 16))
                        : _Brief(brief),
          );
          return ListView(children: [
            Container(
              color: b.pink,
              child: Wrap1240(
                padding: const EdgeInsets.fromLTRB(20, 32, 20, 36),
                child: LayoutBuilder(builder: (context, c) {
                  if (c.maxWidth >= 860) {
                    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      SizedBox(width: 340, child: side),
                      const SizedBox(width: 40),
                      Expanded(child: out),
                    ]);
                  }
                  return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [side, const SizedBox(height: 24), out]);
                }),
              ),
            ),
          ]);
        },
      );
}

class _Brief extends StatelessWidget {
  final Map<String, dynamic> b;
  const _Brief(this.b);
  @override
  Widget build(BuildContext context) {
    final c = context.bw;
    final pri = (b['priorities'] is List ? b['priorities'] as List : const []).whereType<Map>().toList();
    final at = b['at'] is num ? DateTime.fromMillisecondsSinceEpoch((b['at'] as num).toInt()) : null;
    Widget bar(Color col, Widget child) => Container(
          margin: const EdgeInsets.only(top: 12),
          padding: const EdgeInsets.only(left: 14, top: 4, bottom: 4),
          decoration: BoxDecoration(border: Border(left: BorderSide(color: col, width: 6))),
          child: child,
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(b['headline']?.toString() ?? 'Your results', style: context.tt.headlineSmall),
      const SizedBox(height: 10),
      Text(b['summary']?.toString() ?? '', style: const TextStyle(fontSize: 16, height: 1.5)),
      if (pri.isNotEmpty) ...[
        const SizedBox(height: 18),
        Text('Priorities', style: context.tt.titleLarge),
        for (final p in pri)
          bar(
            c.bad,
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p['title']?.toString() ?? '', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(p['why']?.toString() ?? '', style: const TextStyle(fontSize: 15, height: 1.45)),
              ...strList(p['actions']).map((a) => Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('•  ', style: TextStyle(fontWeight: FontWeight.w800)),
                      Expanded(child: Text(a, style: const TextStyle(fontSize: 15, height: 1.4))),
                    ]),
                  )),
            ]),
          ),
      ],
      if (strList(b['good']).isNotEmpty) ...[
        const SizedBox(height: 18),
        Text('Going well', style: context.tt.titleLarge),
        bar(c.ok, Bullets('', strList(b['good']))),
      ],
      Bullets('Ask your doctor', strList(b['doctor'])),
      if ((b['retest']?.toString() ?? '').isNotEmpty) ...[
        const SizedBox(height: 14),
        Text('When to retest', style: context.tt.titleMedium),
        const SizedBox(height: 4),
        Text(b['retest'].toString(), style: const TextStyle(fontSize: 16, height: 1.45)),
      ],
      const SizedBox(height: 16),
      Text('Generated${at != null ? ' ${at.day}/${at.month}/${at.year}' : ''} by AI. Not medical advice.',
          style: TextStyle(color: c.mute, fontSize: 13)),
    ]);
  }
}
