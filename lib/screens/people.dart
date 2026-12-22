// People: "Me" and family members. Each person has their own records, markers and chat.
import 'package:flutter/material.dart';

import '../main.dart';
import '../models.dart';
import '../theme.dart';

Color personColor(BuildContext c, Person p) {
  const palette = [Color(0xFF00A86B), Color(0xFF3B5BDB), Color(0xFFE8590C), Color(0xFF9C36B5), Color(0xFF0C8599), Color(0xFFC2255C)];
  final i = store.people.indexWhere((x) => x.id == p.id);
  return palette[(i < 0 ? 0 : i) % palette.length];
}

class PersonAvatar extends StatelessWidget {
  final Person person;
  final double size;
  const PersonAvatar(this.person, {super.key, this.size = 28});
  @override
  Widget build(BuildContext context) => CircleAvatar(
        radius: size / 2,
        backgroundColor: personColor(context, person),
        child: Text(person.initial,
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: size * 0.46)),
      );
}

/// App bar chip that shows whose records are on screen and switches between people.
class PersonSwitcher extends StatelessWidget {
  final bool compact;
  const PersonSwitcher({super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final p = store.active;
    final b = context.bw;
    return PopupMenuButton<String>(
      tooltip: 'Switch person',
      position: PopupMenuPosition.under,
      onSelected: (v) async {
        if (v == '+add') {
          final np = await editPerson(context);
          if (np != null) await store.setActive(np.id);
        } else if (v == '+manage') {
          if (context.mounted) Shell.openSettings(context);
        } else {
          await store.setActive(v);
        }
      },
      itemBuilder: (_) => [
        for (final x in store.people)
          PopupMenuItem(
            value: x.id,
            child: Row(children: [
              PersonAvatar(x, size: 26),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(x.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text('${x.relation} · ${store.recordCount(x.id)} records',
                      style: TextStyle(fontSize: 12, color: b.mute)),
                ]),
              ),
              if (x.id == p.id) Icon(Icons.check, size: 18, color: b.field),
            ]),
          ),
        const PopupMenuDivider(),
        const PopupMenuItem(
            value: '+add', child: ListTile(dense: true, leading: Icon(Icons.person_add_alt), title: Text('Add person'))),
        const PopupMenuItem(
            value: '+manage',
            child: ListTile(dense: true, leading: Icon(Icons.manage_accounts_outlined), title: Text('Manage people'))),
      ],
      child: Container(
        padding: EdgeInsets.fromLTRB(4, 4, compact ? 8 : 12, 4),
        decoration: BoxDecoration(
          color: b.panel,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: b.line, width: 2),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          PersonAvatar(p, size: 26),
          const SizedBox(width: 6),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: compact ? 72 : 160),
            child: Text(p.name,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: context.cs.onSurface)),
          ),
          Icon(Icons.expand_more, size: 18, color: b.mute),
        ]),
      ),
    );
  }
}

/// Add (person == null) or edit a person. Returns the saved person.
Future<Person?> editPerson(BuildContext context, [Person? person, String suggested = '']) async {
  final name = TextEditingController(text: person == null ? _titleCase(suggested) : (person.name == 'Me' ? '' : person.name));
  var relation = person?.relation ?? (store.people.any((p) => p.relation == 'Me') ? 'Spouse' : 'Me');
  var sex = person?.sex ?? '';
  final year = TextEditingController(text: person?.birthYear?.toString() ?? '');
  final saved = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => AlertDialog(
        title: Text(person == null ? 'Add person' : 'Edit ${person.name}'),
        content: SizedBox(
          width: 380,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              controller: name,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                  labelText: 'Name', helperText: 'As printed on reports, so uploads can be matched'),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: relation,
              decoration: const InputDecoration(labelText: 'Relation'),
              items: [for (final r in Person.relations) DropdownMenuItem(value: r, child: Text(r))],
              onChanged: (v) => set(() => relation = v ?? relation),
            ),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: sex,
                  decoration: const InputDecoration(labelText: 'Sex'),
                  items: const [
                    DropdownMenuItem(value: '', child: Text('Not set')),
                    DropdownMenuItem(value: 'male', child: Text('Male')),
                    DropdownMenuItem(value: 'female', child: Text('Female')),
                    DropdownMenuItem(value: 'other', child: Text('Other')),
                  ],
                  onChanged: (v) => set(() => sex = v ?? ''),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: year,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Birth year'),
                ),
              ),
            ]),
            const SizedBox(height: 8),
            Text('Sex and age help the AI read reference ranges correctly.',
                style: TextStyle(fontSize: 12, color: c.bw.mute)),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Save')),
        ],
      ),
    ),
  );
  if (saved != true) return null;
  final n = name.text.trim().isEmpty ? (relation == 'Me' ? 'Me' : relation) : name.text.trim();
  final y = int.tryParse(year.text.trim());
  final by = y != null && y > 1900 && y <= DateTime.now().year ? y : null;
  if (person == null) {
    return store.addPerson(Person(
        id: 'p${DateTime.now().millisecondsSinceEpoch}', name: n, relation: relation, sex: sex, birthYear: by));
  }
  person
    ..name = n
    ..relation = relation
    ..sex = sex
    ..birthYear = by;
  await store.updatePerson(person);
  return person;
}

String _titleCase(String s) => s
    .trim()
    .split(RegExp(r'\s+'))
    .where((w) => w.isNotEmpty)
    .map((w) => w.length < 2 ? w.toUpperCase() : '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}')
    .join(' ');

/// People list for the Settings screen.
class PeopleSection extends StatelessWidget {
  const PeopleSection({super.key});
  @override
  Widget build(BuildContext context) {
    final b = context.bw;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final p in store.people)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: PersonAvatar(p, size: 36),
            title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text([
              p.relation,
              if (p.sex.isNotEmpty) p.sex,
              if (p.age != null) '${p.age} yrs',
              '${store.recordCount(p.id)} records',
            ].join(' · ')),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(tooltip: 'Edit', icon: const Icon(Icons.edit_outlined), onPressed: () => editPerson(context, p)),
              if (store.people.length > 1)
                IconButton(
                  tooltip: 'Remove',
                  icon: Icon(Icons.delete_outline, color: b.bad),
                  onPressed: () async {
                    final n = store.recordCount(p.id);
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (c) => AlertDialog(
                        title: Text('Remove ${p.name}?'),
                        content: Text(n == 0
                            ? 'They have no records on this device.'
                            : 'This also deletes their $n record${n == 1 ? '' : 's'} from this device. Export a backup first if you want to keep them.'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
                          FilledButton(
                              style: FilledButton.styleFrom(backgroundColor: b.bad),
                              onPressed: () => Navigator.pop(c, true),
                              child: const Text('Remove')),
                        ],
                      ),
                    );
                    if (ok == true) await store.deletePerson(p.id);
                  },
                ),
            ]),
            onTap: () => store.setActive(p.id),
          ),
        const SizedBox(height: 4),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
              onPressed: () => editPerson(context), icon: const Icon(Icons.person_add_alt), label: const Text('Add person')),
        ),
      ]),
    );
  }
}
