import 'package:flutter/material.dart';

import '../ai.dart';
import '../main.dart';
import '../theme.dart';
import '../widgets.dart';

const kSuggestions = [
  'Which results should I worry about most?',
  'What changed most since my last report?',
  'What should I eat to improve my out-of-range results?',
  'How are my different results connected?',
  'Make me a 4-week plan to improve these numbers',
  'Explain my latest scan in simple words',
];

class ChatScreen extends StatefulWidget {
  final String? initial;
  const ChatScreen({super.key, this.initial});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final input = TextEditingController();
  final scroll = ScrollController();
  bool busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.initial != null) WidgetsBinding.instance.addPostFrameCallback((_) => send(widget.initial!));
  }

  @override
  void dispose() {
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  void _down() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (scroll.hasClients) {
          scroll.animateTo(scroll.position.maxScrollExtent,
              duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
        }
      });

  Future<void> send(String t) async {
    t = t.trim();
    if (t.isEmpty || busy) return;
    input.clear();
    final msgs = [...store.chat, ChatMsg('user', t)];
    await store.setChat(msgs);
    setState(() => busy = true);
    _down();
    String answer;
    if (store.reports.isEmpty) {
      answer = 'Add a report first so I have results to look at.';
    } else {
      final payload = [
        ChatMsg('user',
            '$kRules\nAnswer conversationally and concisely, with short bullet lists where useful.'
            '${store.active.relation == 'Me' ? '' : ' The user is asking about the records of their ${store.active.relation.toLowerCase()}, ${store.active.name}; "my" and "I" in their questions may refer to that person.'}'
            '\n\nTheir records:\n${store.context()}\n\nQuestion: ${msgs.first.text}'),
        ...msgs.skip(1),
      ];
      try {
        answer = await store.ai.chat(payload);
      } catch (e) {
        answer = e.toString();
      }
    }
    await store.setChat([...msgs, ChatMsg('assistant', answer)]);
    if (mounted) setState(() => busy = false);
    _down();
  }

  @override
  Widget build(BuildContext context) {
    final b = context.bw;
    return Scaffold(
      appBar: AppBar(
        title: Text(store.active.relation == 'Me' ? 'Ask about your results' : 'Ask about ${store.active.name}\'s results'),
        actions: [
          if (store.chat.isNotEmpty)
            IconButton(
              tooltip: 'Clear chat',
              onPressed: busy
                  ? null
                  : () async {
                      await store.setChat([]);
                      setState(() {});
                    },
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) => Column(children: [
          Expanded(
            child: ListView(
              controller: scroll,
              padding: const EdgeInsets.all(16),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 820),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      if (store.chat.isEmpty) ...[
                        Text('${store.aiConfig.label} sees every marker and date in your reports. Try one of these:',
                            style: TextStyle(color: b.mute, fontSize: 16)),
                        const SizedBox(height: 12),
                        Wrap(spacing: 8, runSpacing: 8, children: [
                          for (final s in kSuggestions) ActionChip(label: Text(s), onPressed: () => send(s)),
                        ]),
                      ],
                      for (final m in store.chat)
                        Align(
                          alignment: m.role == 'user' ? Alignment.centerRight : Alignment.centerLeft,
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            constraints: const BoxConstraints(maxWidth: 680),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            decoration: BoxDecoration(
                              color: m.role == 'user' ? context.cs.onSurface : b.panel,
                              borderRadius: BorderRadius.circular(14),
                              border: m.role == 'user' ? null : Border.all(color: b.line, width: 2),
                            ),
                            child: m.role == 'user'
                                ? Text(m.text, style: TextStyle(color: context.cs.surface, fontSize: 16))
                                : SelectionArea(child: Md(m.text)),
                          ),
                        ),
                      if (busy) Spinner('${store.aiConfig.label} is thinking…'),
                    ]),
                  ),
                ),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(border: Border(top: BorderSide(color: b.line, width: 2))),
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: SafeArea(
              top: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 820),
                  child: Row(children: [
                    Expanded(
                      child: TextField(
                        controller: input,
                        minLines: 1,
                        maxLines: 5,
                        textInputAction: TextInputAction.send,
                        onSubmitted: send,
                        decoration: const InputDecoration(hintText: 'Ask anything about your reports'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    IconButton.filled(
                      onPressed: busy ? null : () => send(input.text),
                      icon: const Icon(Icons.send),
                      tooltip: 'Send',
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
