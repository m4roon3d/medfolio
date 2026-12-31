// Bottom sheet to print, save or share the doctor visit summary.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../main.dart';
import '../summary.dart';
import '../theme.dart';
import '../widgets.dart';

Future<void> openSummary(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => const _SummarySheet(),
    );

class _SummarySheet extends StatefulWidget {
  const _SummarySheet();
  @override
  State<_SummarySheet> createState() => _SummarySheetState();
}

class _SummarySheetState extends State<_SummarySheet> {
  bool busy = false;
  String? error;

  Future<void> run(bool share) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final bytes = await buildSummaryPdf(store);
      final name = summaryFileName(store);
      if (share) {
        await Printing.sharePdf(bytes: bytes, filename: name, subject: 'Health summary for ${store.active.name}');
      } else {
        await Printing.layoutPdf(onLayout: (_) async => bytes, name: name);
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => error = 'Could not make the summary: $e');
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final b = context.bw;
    final n = store.flagged.length, q = summaryQuestions(store).length, d = store.due.length;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Doctor visit summary', style: context.tt.headlineSmall),
          const SizedBox(height: 6),
          Text(
            'One PDF for ${store.active.name}: $n result${n == 1 ? '' : 's'} outside range with trends, results in range, '
            'scans from the last year, ${d == 0 ? 'tests due' : '$d tests due'}, ${q == 0 ? 'questions to ask' : '$q questions to ask'} '
            'and space for notes. It is made on this device.',
            style: TextStyle(color: b.mute, height: 1.4),
          ),
          if (store.brief == null) ...[
            const SizedBox(height: 8),
            Text('Tip: get the AI health brief first to add an overview and better questions.',
                style: TextStyle(color: b.mute, fontSize: 13)),
          ],
          const SizedBox(height: 18),
          if (busy)
            const Spinner('Making the PDF…')
          else
            Wrap(spacing: 10, runSpacing: 10, children: [
              FilledButton.icon(
                  onPressed: () => run(false), icon: const Icon(Icons.print_outlined), label: const Text('Print or save as PDF')),
              OutlinedButton.icon(
                  onPressed: () => run(true),
                  icon: Icon(kIsWeb ? Icons.download : Icons.share_outlined),
                  label: Text(kIsWeb ? 'Download' : 'Share')),
            ]),
          if (error != null) ...[const SizedBox(height: 12), ErrorText(error!)],
        ]),
      ),
    );
  }
}
