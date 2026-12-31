import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../ai.dart';
import '../backup_crypto.dart';
import '../lock.dart';
import '../main.dart';
import '../platform/saver.dart';
import '../theme.dart';
import '../widgets.dart';
import 'people.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final gKey = TextEditingController(text: store.geminiKey);
  late final cKey = TextEditingController(text: store.claudeKey);
  late final gModel = TextEditingController(text: store.geminiModel);
  late final cModel = TextEditingController(text: store.claudeModel);
  bool showG = false, showC = false;
  String? testMsg;
  bool testing = false;

  @override
  void dispose() {
    for (final c in [gKey, cKey, gModel, cModel]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _persist() async {
    store.geminiKey = gKey.text.trim();
    store.claudeKey = cKey.text.trim();
    store.geminiModel = gModel.text.trim().isEmpty ? kDefaultGeminiModel : gModel.text.trim();
    store.claudeModel = cModel.text.trim().isEmpty ? kDefaultClaudeModel : cModel.text.trim();
    await store.saveSettings();
  }

  Future<void> test() async {
    await _persist();
    setState(() {
      testing = true;
      testMsg = null;
    });
    try {
      final r = await store.ai.chat([ChatMsg('user', 'Reply with the single word OK.')]);
      testMsg = '${store.aiConfig.label} works: "${r.trim().split('\n').first}"';
    } catch (e) {
      testMsg = e.toString();
    }
    if (mounted) setState(() => testing = false);
  }

  void _snack(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  bool working = false;

  /// Asks for a passphrase. With [confirm], asks twice and offers an unprotected export.
  /// Returns the passphrase, '' for no passphrase, or null when cancelled.
  Future<String?> _askPassphrase({required bool confirm}) =>
      showDialog<String>(context: context, builder: (_) => PassphraseDialog(confirm: confirm));

  Future<void> exportBackup() async {
    final pass = await _askPassphrase(confirm: true);
    if (pass == null) return;
    final d = DateTime.now();
    final name = 'medfolio-backup-${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}'
        '${pass.isEmpty ? '' : '-protected'}.json';
    setState(() => working = true);
    try {
      final text = pass.isEmpty ? store.exportJson() : await encryptBackup(store.exportJson(), pass);
      final ok = await saveTextFile(name, text);
      if (ok) _snack(pass.isEmpty ? 'Backup saved without a passphrase: $name' : 'Protected backup saved: $name');
    } catch (e) {
      _snack('Could not save the backup: $e');
    }
    if (mounted) setState(() => working = false);
  }

  Future<void> importBackup() async {
    final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['json']);
    if (f == null) return;
    try {
      var text = utf8.decode(await f.readAsBytes());
      if (isEncryptedBackup(text)) {
        while (true) {
          final pass = await _askPassphrase(confirm: false);
          if (pass == null || pass.isEmpty) return;
          setState(() => working = true);
          try {
            text = await decryptBackup(text, pass);
            break;
          } on WrongPassphrase catch (e) {
            _snack(e.toString());
          } finally {
            if (mounted) setState(() => working = false);
          }
        }
      }
      final n = await store.importJson(text);
      _snack(n == 0 ? 'No new reports in that backup.' : 'Imported $n report${n == 1 ? '' : 's'}.');
    } catch (e) {
      _snack('Could not import: $e');
    }
  }

  Future<void> wipe() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete all data on this device?'),
        content: const Text(
            'Every report, AI explanation and chat on this device will be deleted. Your API keys stay. Export a backup first if you want to keep anything.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete everything')),
        ],
      ),
    );
    if (ok == true) {
      await store.wipe();
      _snack('All reports deleted from this device.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = context.bw;
    Widget section(String t, List<Widget> kids) => Padding(
          padding: const EdgeInsets.only(bottom: 28),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t, style: context.tt.titleLarge),
            const SizedBox(height: 12),
            ...kids,
          ]),
        );
    return PopScope(
      onPopInvokedWithResult: (_, __) => _persist(),
      child: Scaffold(
        appBar: AppBar(title: const Text('Settings')),
        body: ListView(children: [
          Wrap1240(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                section('People', [
                  Text('Keep records for yourself and your family. Each person gets their own markers, insights and chat; '
                      'switch between them from the top bar.',
                      style: TextStyle(color: b.mute)),
                  const SizedBox(height: 8),
                  const PeopleSection(),
                ]),
                section('AI provider', [
                  SegmentedButton<Provider>(
                    segments: const [
                      ButtonSegment(value: Provider.gemini, label: Text('Gemini'), icon: Icon(Icons.auto_awesome)),
                      ButtonSegment(value: Provider.claude, label: Text('Claude'), icon: Icon(Icons.psychology_alt)),
                    ],
                    selected: {store.provider},
                    onSelectionChanged: (s) async {
                      store.provider = s.first;
                      await _persist();
                      setState(() => testMsg = null);
                    },
                  ),
                  const SizedBox(height: 10),
                  Text(
                    store.provider == Provider.gemini
                        ? 'Gemini has a free tier with rate limits. Get a key at aistudio.google.com → Get API key.'
                        : 'Claude is paid per use (roughly a few cents to read a long report, less per explanation). Get a key at console.anthropic.com → API keys.',
                    style: TextStyle(color: b.mute),
                  ),
                  const SizedBox(height: 16),
                  if (store.provider == Provider.gemini) ...[
                    TextField(
                      controller: gKey,
                      obscureText: !showG,
                      autocorrect: false,
                      enableSuggestions: false,
                      onChanged: (_) => _persist(),
                      decoration: InputDecoration(
                        labelText: 'Gemini API key',
                        suffixIcon: IconButton(
                          tooltip: showG ? 'Hide key' : 'Show key',
                          onPressed: () => setState(() => showG = !showG),
                          icon: Icon(showG ? Icons.visibility_off : Icons.visibility),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: gModel,
                      onChanged: (_) => _persist(),
                      decoration: const InputDecoration(labelText: 'Gemini model', helperText: 'Default: $kDefaultGeminiModel'),
                    ),
                  ] else ...[
                    TextField(
                      controller: cKey,
                      obscureText: !showC,
                      autocorrect: false,
                      enableSuggestions: false,
                      onChanged: (_) => _persist(),
                      decoration: InputDecoration(
                        labelText: 'Claude API key',
                        suffixIcon: IconButton(
                          tooltip: showC ? 'Hide key' : 'Show key',
                          onPressed: () => setState(() => showC = !showC),
                          icon: Icon(showC ? Icons.visibility_off : Icons.visibility),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: cModel,
                      onChanged: (_) => _persist(),
                      decoration: const InputDecoration(labelText: 'Claude model', helperText: 'Default: $kDefaultClaudeModel'),
                    ),
                  ],
                  const SizedBox(height: 14),
                  if (testing)
                    Spinner('Checking ${store.aiConfig.label}…')
                  else
                    OutlinedButton.icon(onPressed: test, icon: const Icon(Icons.bolt), label: const Text('Test connection')),
                  if (testMsg != null) ...[
                    const SizedBox(height: 10),
                    Text(testMsg!,
                        style: TextStyle(
                            fontWeight: FontWeight.w600, color: testMsg!.contains('works') ? b.ok : b.bad)),
                  ],
                  const SizedBox(height: 10),
                  Text('Keys are stored only on this device and sent only to the provider you pick.',
                      style: TextStyle(color: b.mute, fontSize: 13)),
                ]),
                section('Your data', [
                  Text(
                    '${store.allReports.length} record${store.allReports.length == 1 ? '' : 's'} for ${store.people.length} '
                    '${store.people.length == 1 ? 'person' : 'people'} stored on this device. '
                    'Export a backup to keep a copy or to move your reports between your phone and the web app. '
                    'Backups include your AI chats and can be protected with a passphrase.',
                    style: TextStyle(color: b.mute),
                  ),
                  const SizedBox(height: 12),
                  if (working) ...[const Spinner('Working on the backup…'), const SizedBox(height: 12)],
                  Wrap(spacing: 10, runSpacing: 10, children: [
                    FilledButton.icon(
                        onPressed: store.allReports.isEmpty || working ? null : exportBackup,
                        icon: const Icon(Icons.download),
                        label: const Text('Export backup')),
                    OutlinedButton.icon(onPressed: working ? null : importBackup, icon: const Icon(Icons.upload), label: const Text('Import backup')),
                    OutlinedButton.icon(
                        onPressed: store.allReports.isEmpty ? null : wipe,
                        icon: Icon(Icons.delete_forever, color: b.bad),
                        label: const Text('Delete all data')),
                  ]),
                ]),
                if (lockSupported)
                  section('App lock', [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Lock medfolio'),
                      subtitle: const Text(
                          'Ask for your fingerprint, face or phone PIN when the app opens, and again after a minute away.'),
                      value: store.lockOn,
                      onChanged: (v) async {
                        if (v && !await lockAvailable()) {
                          _snack('Set up a screen lock on this phone first, then turn this on.');
                          return;
                        }
                        // Confirm it's the owner before changing the lock either way.
                        if (!await confirmOwner(v ? 'Turn on app lock for medfolio' : 'Turn off app lock for medfolio')) return;
                        store.lockOn = v;
                        await store.saveSettings();
                        if (mounted) setState(() {});
                      },
                    ),
                  ]),
                section('Appearance', [
                  SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(value: ThemeMode.system, label: Text('System')),
                      ButtonSegment(value: ThemeMode.light, label: Text('Light')),
                      ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
                    ],
                    selected: {store.themeMode},
                    onSelectionChanged: (s) async {
                      store.themeMode = s.first;
                      await store.saveSettings();
                      setState(() {});
                    },
                  ),
                ]),
                section('About', [
                  Text(
                    'medfolio 1.2 — keeps lab reports, scans and other medical records for you and your family, explained with AI. '
                    'It is for understanding your results, not for diagnosis. Always confirm with your doctor before changing medicines, supplements or treatment.',
                    style: TextStyle(color: b.mute, height: 1.5),
                  ),
                ]),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Passphrase entry for protected backups. Keeps its own controllers and focus so each box
/// can be tapped and typed into, and Next on the keyboard moves to the repeat box.
class PassphraseDialog extends StatefulWidget {
  final bool confirm;
  const PassphraseDialog({super.key, required this.confirm});
  @override
  State<PassphraseDialog> createState() => _PassphraseDialogState();
}

class _PassphraseDialogState extends State<PassphraseDialog> {
  final a = TextEditingController(), b = TextEditingController();
  final fa = FocusNode(), fb = FocusNode();
  bool hide = true;
  String? err;

  @override
  void dispose() {
    a.dispose();
    b.dispose();
    fa.dispose();
    fb.dispose();
    super.dispose();
  }

  void submit() {
    if (widget.confirm && a.text.length < 8) return setState(() => err = 'Use at least 8 characters.');
    if (widget.confirm && a.text != b.text) return setState(() => err = 'The two passphrases don\'t match.');
    if (a.text.isEmpty) return;
    Navigator.pop(context, a.text);
  }

  Widget field(TextEditingController c, FocusNode f, String label, {required bool last}) => TextField(
        controller: c,
        focusNode: f,
        obscureText: hide,
        autocorrect: false,
        enableSuggestions: false,
        keyboardType: TextInputType.visiblePassword,
        textInputAction: last ? TextInputAction.done : TextInputAction.next,
        onTap: () => f.requestFocus(),
        onSubmitted: (_) => last ? submit() : fb.requestFocus(),
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: c == a
              ? IconButton(
                  tooltip: hide ? 'Show passphrase' : 'Hide passphrase',
                  onPressed: () => setState(() => hide = !hide),
                  icon: Icon(hide ? Icons.visibility : Icons.visibility_off),
                )
              : null,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final confirm = widget.confirm;
    return AlertDialog(
      scrollable: true,
      title: Text(confirm ? 'Protect the backup' : 'Enter the backup passphrase'),
      content: SizedBox(
        width: 420,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
            confirm
                ? 'The file holds your health records. A passphrase keeps them unreadable if the file is shared or lost. '
                    'medfolio can\'t recover a forgotten passphrase.'
                : 'This backup is protected. Enter the passphrase used when it was saved.',
            style: TextStyle(color: context.bw.mute),
          ),
          const SizedBox(height: 14),
          field(a, fa, 'Passphrase', last: !confirm),
          if (confirm) ...[const SizedBox(height: 10), field(b, fb, 'Repeat passphrase', last: true)],
          if (err != null) ...[const SizedBox(height: 10), ErrorText(err!)],
        ]),
      ),
      actions: [
        if (confirm) TextButton(onPressed: () => Navigator.pop(context, ''), child: const Text('Save without one')),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: submit, child: Text(confirm ? 'Protect and save' : 'Open')),
      ],
    );
  }
}
