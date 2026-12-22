// Edit a saved record's name, date, category and person.
import 'package:flutter/material.dart';

import '../main.dart';
import '../models.dart';
import '../widgets.dart';
import 'people.dart';

Future<void> editRecord(BuildContext context, Report r) async {
  final title = TextEditingController(text: r.title);
  final lab = TextEditingController(text: r.lab);
  var date = r.date, category = r.category, personId = r.personId;
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => AlertDialog(
        title: const Text('Edit record'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                controller: title,
                decoration: InputDecoration(labelText: 'Name', hintText: r.isLab ? 'Lab tests' : r.displayTitle),
              ),
              const SizedBox(height: 14),
              InkWell(
                onTap: () async {
                  final now = DateTime.now();
                  final d = await showDatePicker(
                      context: c, firstDate: DateTime(1950), lastDate: now, initialDate: parseDate(date) ?? now);
                  if (d != null) {
                    set(() => date =
                        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}');
                  }
                },
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'Date', suffixIcon: Icon(Icons.event)),
                  child: Text(fmtDate(date)),
                ),
              ),
              const SizedBox(height: 14),
              TextField(controller: lab, decoration: const InputDecoration(labelText: 'Lab, hospital or clinic')),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: kRecordCats.contains(category) ? category : 'Other',
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Category'),
                items: [
                  for (final cat in kRecordCats)
                    DropdownMenuItem(
                        value: cat,
                        child: Row(children: [
                          Icon(categoryIcon(cat), size: 18),
                          const SizedBox(width: 8),
                          Flexible(child: Text(cat, overflow: TextOverflow.ellipsis)),
                        ])),
                ],
                onChanged: (v) => set(() => category = v ?? category),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: personId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'For'),
                items: [
                  for (final p in store.people)
                    DropdownMenuItem(
                      value: p.id,
                      child: Row(children: [
                        PersonAvatar(p, size: 22),
                        const SizedBox(width: 8),
                        Flexible(child: Text('${p.name} · ${p.relation}', overflow: TextOverflow.ellipsis)),
                      ]),
                    ),
                ],
                onChanged: (v) => set(() => personId = v ?? personId),
              ),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Save')),
        ],
      ),
    ),
  );
  if (ok != true) return;
  final moved = personId != r.personId;
  r
    ..title = title.text.trim()
    ..lab = lab.text.trim()
    ..date = date
    ..category = category
    ..personId = personId;
  await store.updateReport(r);
  if (moved && context.mounted) {
    final who = store.personById(personId)?.name ?? '';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('Moved to $who'),
      action: SnackBarAction(label: 'Show', onPressed: () => store.setActive(personId)),
    ));
  }
}
