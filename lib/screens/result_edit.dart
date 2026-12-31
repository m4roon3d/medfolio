// Correct a misread lab value: name, value, unit, range and group. Used before saving
// a new report and on saved reports.
import 'package:flutter/material.dart';

import '../main.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

double? _parse(String s) {
  final m = RegExp(r'-?\d+(?:[.,]\d+)?').firstMatch(s.replaceAll(',', '.'));
  return m == null ? null : double.tryParse(m.group(0)!);
}

String _num(double? v) => v == null ? '' : fmtNum(v);

/// Opens an editor for one result. Returns the edited result, or null when cancelled.
Future<LabResult?> editResultDialog(BuildContext context, {LabResult? result}) async {
  final name = TextEditingController(text: result?.name ?? '');
  final value = TextEditingController(text: result == null ? '' : result.display);
  final unit = TextEditingController(text: result?.unit ?? '');
  final lo = TextEditingController(text: _num(result?.lo));
  final hi = TextEditingController(text: _num(result?.hi));
  var cat = result?.cat ?? 'Other';
  String? err;
  return showDialog<LabResult>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => AlertDialog(
        title: Text(result == null ? 'Add a result' : 'Edit result'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: name, decoration: const InputDecoration(labelText: 'Test name')),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: value,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                    decoration: const InputDecoration(labelText: 'Value', hintText: 'e.g. 5.6 or <1'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(child: TextField(controller: unit, decoration: const InputDecoration(labelText: 'Unit'))),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: lo,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                    decoration: const InputDecoration(labelText: 'Range low', hintText: 'blank if none'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: hi,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                    decoration: const InputDecoration(labelText: 'Range high', hintText: 'blank if none'),
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: kCats.contains(cat) ? cat : 'Other',
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Group'),
                items: [for (final k in kCats) DropdownMenuItem(value: k, child: Text(k))],
                onChanged: (v) => set(() => cat = v ?? cat),
              ),
              if (err != null) ...[const SizedBox(height: 12), ErrorText(err!)],
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              final v = _parse(value.text);
              if (name.text.trim().isEmpty || v == null) {
                set(() => err = 'Add a test name and a number for the value.');
                return;
              }
              final l = lo.text.trim().isEmpty ? null : _parse(lo.text);
              final h = hi.text.trim().isEmpty ? null : _parse(hi.text);
              if (l != null && h != null && l > h) {
                set(() => err = 'The low end of the range is above the high end.');
                return;
              }
              final raw = value.text.trim();
              final plain = RegExp(r'^-?\d+(?:[.,]\d+)?$').hasMatch(raw);
              Navigator.pop(
                c,
                LabResult(
                  name: name.text.trim(),
                  cat: cat,
                  unit: unit.text.trim(),
                  lo: l,
                  hi: h,
                  value: v,
                  text: plain ? '' : raw,
                ),
              );
            },
            child: const Text('Done'),
          ),
        ],
      ),
    ),
  );
}

/// One editable row: tap to edit, cross to remove.
class ResultRow extends StatelessWidget {
  final LabResult r;
  final VoidCallback onEdit, onRemove;
  const ResultRow(this.r, {super.key, required this.onEdit, required this.onRemove});
  @override
  Widget build(BuildContext context) {
    final b = context.bw;
    return InkWell(
      onTap: onEdit,
      child: Container(
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: b.soft))),
        padding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r.name, style: const TextStyle(fontWeight: FontWeight.w700)),
              Text('${r.cat} · range ${rangeText(r.lo, r.hi)}', style: TextStyle(color: b.mute, fontSize: 12)),
            ]),
          ),
          Text('${r.display} ${r.unit}', style: TextStyle(fontWeight: FontWeight.w800, color: r.status.isOut ? b.bad : null)),
          IconButton(tooltip: 'Edit ${r.name}', onPressed: onEdit, icon: const Icon(Icons.edit_outlined, size: 20)),
          IconButton(tooltip: 'Remove ${r.name}', onPressed: onRemove, icon: Icon(Icons.close, color: b.bad)),
        ]),
      ),
    );
  }
}

/// Edit the results of a saved lab report.
class ResultsEditor extends StatefulWidget {
  final Report report;
  const ResultsEditor(this.report, {super.key});
  @override
  State<ResultsEditor> createState() => _ResultsEditorState();
}

class _ResultsEditorState extends State<ResultsEditor> {
  late final List<LabResult> rows = [...widget.report.results];
  bool changed = false;

  Future<void> edit(int? i) async {
    final r = await editResultDialog(context, result: i == null ? null : rows[i]);
    if (r == null) return;
    setState(() {
      i == null ? rows.add(r) : rows[i] = r;
      changed = true;
    });
  }

  Future<void> save() async {
    final rep = widget.report;
    rep.results
      ..clear()
      ..addAll(rows);
    await store.updateReport(rep);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final b = context.bw;
    return PopScope(
      canPop: !changed,
      onPopInvokedWithResult: (popped, _) async {
        if (popped) return;
        final leave = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('Discard your changes?'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Keep editing')),
              FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Discard')),
            ],
          ),
        );
        if (leave == true && context.mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
        appBar: AppBar(title: Text('Results · ${fmtDate(widget.report.date)}')),
        body: ListView(children: [
          Wrap1240(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Tap a result to fix its value, unit or range.', style: TextStyle(color: b.mute)),
                const SizedBox(height: 14),
                Container(
                  decoration:
                      BoxDecoration(border: Border.all(color: b.line, width: 2), borderRadius: BorderRadius.circular(12)),
                  clipBehavior: Clip.antiAlias,
                  child: Column(children: [
                    for (var i = 0; i < rows.length; i++)
                      ResultRow(rows[i],
                          onEdit: () => edit(i),
                          onRemove: () => setState(() {
                                rows.removeAt(i);
                                changed = true;
                              })),
                  ]),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(onPressed: () => edit(null), icon: const Icon(Icons.add), label: const Text('Add a result')),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: changed && rows.isNotEmpty ? save : null,
                  child: const Text('Save changes'),
                ),
                if (rows.isEmpty) ...[
                  const SizedBox(height: 8),
                  Text('A lab report needs at least one result. Delete the record from Records instead.',
                      style: TextStyle(color: b.mute, fontSize: 13)),
                ],
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
