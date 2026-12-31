import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../ai.dart';
import '../main.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'result_edit.dart';
import 'people.dart';

class AddReportScreen extends StatefulWidget {
  const AddReportScreen({super.key});
  @override
  State<AddReportScreen> createState() => _AddReportScreenState();
}

class _AddReportScreenState extends State<AddReportScreen> {
  final paste = TextEditingController();
  final date = TextEditingController();
  final lab = TextEditingController();
  String patient = '';
  String? status;
  String? error;
  final titleC = TextEditingController();
  List<LabResult>? results;
  bool parsed = false;
  String kind = 'lab', modality = '', bodyPart = '', impression = '', summary = '';
  List<String> findings = [], flags = [], followUp = [];
  bool saving = false;
  String category = '', personId = '', patientName = '';
  bool personMatched = false;

  @override
  void dispose() {
    paste.dispose();
    date.dispose();
    lab.dispose();
    titleC.dispose();
    super.dispose();
  }

  String _mime(String name) {
    final n = name.toLowerCase();
    if (n.endsWith('.pdf')) return 'application/pdf';
    if (n.endsWith('.png')) return 'image/png';
    if (n.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }

  /// Pages or files waiting to be read together as one record.
  final List<AiFile> pages = [];
  static const _maxBytes = 18 * 1024 * 1024;
  int get _staged => pages.fold(0, (n, f) => n + f.bytes.length);

  bool _add(AiFile f) {
    if (_staged + f.bytes.length > _maxBytes) {
      setState(() => error = 'That would go over 18 MB in total. Read these pages first, or use smaller photos.');
      return false;
    }
    pages.add(f);
    return true;
  }

  Future<void> pickFile() async {
    final fs = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
    );
    if (fs.isEmpty) return;
    setState(() => error = null);
    // A single PDF on its own is read straight away, as before.
    if (fs.length == 1 && pages.isEmpty && fs.first.name.toLowerCase().endsWith('.pdf')) {
      final bytes = await fs.first.readAsBytes();
      if (bytes.length > _maxBytes) {
        setState(() => error = 'That file is over 18 MB. Try a smaller PDF or a photo of each page.');
        return;
      }
      await extract(files: [AiFile(bytes, _mime(fs.first.name))]);
      return;
    }
    for (final f in fs) {
      if (!_add(AiFile(await f.readAsBytes(), _mime(f.name)))) break;
    }
    setState(() {});
  }

  Future<void> takePhoto() async {
    final x = await ImagePicker().pickImage(source: ImageSource.camera, maxWidth: 2400, imageQuality: 85);
    if (x == null) return;
    setState(() => error = null);
    _add(AiFile(await x.readAsBytes(), 'image/jpeg'));
    setState(() {});
  }

  Future<void> readPages() async {
    if (pages.isEmpty) return;
    await extract(files: List.of(pages));
  }

  /// The last thing sent to be read, so a failed read can be tried again.
  List<AiFile> _lastFiles = const [];
  String _lastText = '';
  bool get _canRetry => _lastFiles.isNotEmpty || _lastText.isNotEmpty;

  Future<void> extract({List<AiFile> files = const [], String text = ''}) async {
    _lastFiles = files;
    _lastText = text;
    setState(() {
      error = null;
      results = null;
      parsed = false;
      status = '${store.aiConfig.label} is reading every test, value and range… long reports can take a minute. Keep medfolio open meanwhile.';
    });
    final names = store.markers.map((m) => m.name).toSet().toList();
    final prompt = 'Read this medical document. It may be a lab test report, a scan or imaging report (ultrasound, X-ray, CT, MRI, '
        'mammogram, DEXA), an ECG/echo/TMT, a pathology or biopsy report, a discharge summary or another medical report. Return JSON only:\n'
        '{"kind":"lab if it is mainly numeric blood/urine test results, scan for imaging/ECG/echo/cardiac tests, other for anything else",'
        '"date":"YYYY-MM-DD date of the test or sample collection",'
        '"lab":"lab, hospital or clinic name, short","patient":"age and sex if shown, e.g. 35-year-old female",'
        '"patientName":"the patient\'s name exactly as printed, or empty",'
        '"category":"the best fit of: ${kRecordCats.map((c) => '$c (${kRecordCatHints[c]})').join('; ')}",'
        '"title":"short name of the test, e.g. Ultrasound abdomen, Chest X-ray, 2D Echo, Lipid profile",'
        '"modality":"for scan/other: Ultrasound, X-ray, CT, MRI, ECG, Echo, TMT, Mammogram, DEXA, Endoscopy, Pathology, Discharge summary or Other",'
        '"bodyPart":"body area examined, if any",'
        '"results":[{"name":"test name","cat":"one of: ${kCats.join(', ')}","unit":"unit","lo":number or null,"hi":number or null,'
        '"value":number,"text":"original value only if it was not a plain number, e.g. >25 or <1, else omit"}],'
        '"findings":["for scan/other: each key finding, short, keeping medical terms"],'
        '"impression":"for scan/other: the doctor\'s impression or conclusion, as written",'
        '"summary":"for scan/other: 2-4 sentences explaining the report in plain everyday words",'
        '"flags":["for scan/other: each abnormal or notable finding, in plain words, worth discussing with a doctor; empty if normal"],'
        '"followUp":["follow-up tests or advice the report itself mentions"]}\n'
        'Rules for results: one entry per numeric test, no duplicates (a test repeated in a summary table counts once). '
        'lo/hi from the adult reference interval for this patient\'s sex ("< 200" gives lo null, hi 200; "> 0.40" gives lo 0.4, hi null; '
        'risk-category tables use the normal/desirable cut-off). Skip qualitative tests with no numeric value. '
        'Scans can also have numeric results for measurements with reference ranges (e.g. ejection fraction, heart rate, bone density T-score).'
        '${names.isNotEmpty ? '\nWhen a lab test matches one already tracked, use exactly this existing name: ${names.join(' | ')}.' : ''}'
        '${text.isNotEmpty ? '\n\nDocument text:\n$text' : files.length > 1 ? '\n\nThe ${files.length} attached files are pages of the same report, in order. Read them together as one record.' : '\n\nThe document is attached.'}';
    try {
      final r = await store.ai.json(prompt, files: files, maxTokens: 16000);
      final res = ((r['results'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => LabResult.fromJson(Map<String, dynamic>.from(e)))
          .whereType<LabResult>()
          .toList();
      List<String> strs(dynamic v) =>
          v is List ? v.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList() : <String>[];
      var k = r['kind']?.toString() ?? '';
      if (!const ['lab', 'scan', 'other'].contains(k)) k = res.isNotEmpty ? 'lab' : 'other';
      if (k == 'lab' && res.isEmpty) k = 'other';
      final imp = r['impression']?.toString() ?? '', sum = r['summary']?.toString() ?? '';
      final fnd = strs(r['findings']);
      if (k == 'lab' ? res.isEmpty : (imp.isEmpty && sum.isEmpty && fnd.isEmpty && res.isEmpty)) {
        throw AiException('Nothing readable found. Try a clearer photo or paste the text.');
      }
      final d = r['date']?.toString() ?? '';
      final t = r['title']?.toString() ?? '', mod = r['modality']?.toString() ?? '';
      final c = r['category']?.toString() ?? '';
      final pn = r['patientName']?.toString().trim() ?? '';
      final match = store.findPerson(pn);
      setState(() {
        category = kRecordCats.contains(c) ? c : guessCategory(k, mod, t);
        patientName = pn;
        personMatched = match != null;
        personId = (match ?? store.active).id;
        parsed = true;
        kind = k;
        titleC.text = t;
        modality = mod;
        bodyPart = r['bodyPart']?.toString() ?? '';
        impression = imp;
        summary = sum;
        findings = fnd;
        flags = strs(r['flags']);
        followUp = strs(r['followUp']);
        results = res;
        date.text = RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(d) ? d : '';
        lab.text = r['lab']?.toString() ?? '';
        patient = r['patient']?.toString() ?? '';
        status = null;
        pages.clear();
      });
    } catch (e) {
      setState(() {
        error = e.toString();
        status = null;
      });
    }
  }

  Future<void> pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: now,
      initialDate: parseDate(date.text) ?? now,
    );
    if (d != null) {
      date.text = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      setState(() {});
    }
  }

  Future<void> save() async {
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date.text)) {
      setState(() => error = 'Please set the collection date.');
      return;
    }
    setState(() => saving = true);
    final now = DateTime.now().millisecondsSinceEpoch;
    await store.addReport(Report(
      id: '${date.text}-${now.toRadixString(36)}',
      date: date.text,
      lab: lab.text.trim(),
      patient: patient,
      results: results ?? [],
      added: now,
      kind: kind,
      title: titleC.text.trim(),
      modality: modality,
      bodyPart: bodyPart,
      findings: findings,
      impression: impression,
      summary: summary,
      flags: flags,
      followUp: followUp,
      personId: personId,
      category: category,
    ));
    final who = store.personById(personId);
    if (personId != store.active.id) await store.setActive(personId);
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    Nav.go(kind == 'lab' ? 0 : 4);
    messenger.showSnackBar(SnackBar(
        content: Text(kind == 'lab'
            ? 'Saved ${results!.length} results from ${fmtDate(date.text)} for ${who?.name ?? 'you'}'
            : 'Saved ${titleC.text.trim().isEmpty ? 'report' : titleC.text.trim()} from ${fmtDate(date.text)} for ${who?.name ?? 'you'}')));
  }

  @override
  Widget build(BuildContext context) {
    final b = context.bw;
    final cfg = store.aiConfig;
    return Scaffold(
      appBar: AppBar(title: Text(!parsed ? 'Add a record' : 'Check and save')),
      body: ListView(children: [
        Wrap1240(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (!cfg.ready) ...[
                BCard(
                  color: b.pink,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Add your ${cfg.label} API key first', style: context.tt.titleMedium),
                    const SizedBox(height: 6),
                    const Text('Reading reports uses AI. Add a key in Settings, or import a backup file instead.'),
                    const SizedBox(height: 12),
                    FilledButton(onPressed: () => Shell.openSettings(context).then((_) => setState(() {})), child: const Text('Open Settings')),
                  ]),
                ),
                const SizedBox(height: 16),
              ],
              if (!parsed)
                ..._pickers(context)
              else if (kind == 'lab')
                ..._review(context)
              else
                ..._reviewScan(context),
            ]),
          ),
        ),
      ]),
    );
  }

  List<Widget> _pickers(BuildContext context) {
    final b = context.bw;
    final busy = status != null;
    return [
      BCard(
        color: b.panel,
        padding: const EdgeInsets.all(24),
        onTap: busy ? null : pickFile,
        child: Column(children: [
          Icon(Icons.upload_file, size: 40, color: b.bad),
          const SizedBox(height: 8),
          Text('Choose PDFs or photos', style: context.tt.titleLarge, textAlign: TextAlign.center),
          const SizedBox(height: 4),
          Text('Blood tests, scans, ECGs, discharge summaries. Pick several photos to read a multi-page report as one record.', style: TextStyle(color: b.mute), textAlign: TextAlign.center),
        ]),
      ),
      const SizedBox(height: 12),
      if (!kIsWeb)
        OutlinedButton.icon(
            onPressed: busy ? null : takePhoto,
            icon: const Icon(Icons.photo_camera_outlined),
            label: Text(pages.isEmpty ? 'Take a photo of the report' : 'Take a photo of the next page')),
      if (pages.isNotEmpty) ...[
        const SizedBox(height: 16),
        BCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${pages.length} page${pages.length == 1 ? '' : 's'} ready to read as one record',
                style: context.tt.titleMedium),
            const SizedBox(height: 4),
            Text('Add every page of the report, in order, then read them together.',
                style: TextStyle(color: b.mute, fontSize: 13)),
            const SizedBox(height: 12),
            Wrap(spacing: 10, runSpacing: 10, children: [
              for (var i = 0; i < pages.length; i++)
                Stack(clipBehavior: Clip.none, children: [
                  Container(
                    width: 72,
                    height: 96,
                    decoration: BoxDecoration(
                        border: Border.all(color: b.line, width: 2), borderRadius: BorderRadius.circular(10)),
                    clipBehavior: Clip.antiAlias,
                    child: pages[i].mime.startsWith('image/')
                        ? Image.memory(pages[i].bytes, fit: BoxFit.cover, semanticLabel: 'Page ${i + 1}')
                        : Center(child: Icon(Icons.picture_as_pdf_outlined, color: b.bad, semanticLabel: 'PDF ${i + 1}')),
                  ),
                  Positioned(
                    left: 4,
                    bottom: 4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                      decoration: BoxDecoration(color: context.cs.surface, borderRadius: BorderRadius.circular(6)),
                      child: Text('${i + 1}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                    ),
                  ),
                  Positioned(
                    right: -10,
                    top: -10,
                    child: IconButton(
                      tooltip: 'Remove page ${i + 1}',
                      visualDensity: VisualDensity.compact,
                      onPressed: busy ? null : () => setState(() => pages.removeAt(i)),
                      icon: Icon(Icons.cancel, color: b.bad),
                    ),
                  ),
                ]),
            ]),
            const SizedBox(height: 14),
            Wrap(spacing: 10, runSpacing: 10, children: [
              FilledButton.icon(
                onPressed: busy ? null : readPages,
                icon: const Icon(Icons.auto_awesome, size: 18),
                label: Text('Read ${pages.length} page${pages.length == 1 ? '' : 's'}'),
              ),
              OutlinedButton.icon(onPressed: busy ? null : pickFile, icon: const Icon(Icons.add), label: const Text('Add files')),
              TextButton(onPressed: busy ? null : () => setState(pages.clear), child: const Text('Clear')),
            ]),
          ]),
        ),
      ],
      const SizedBox(height: 20),
      Text('Or paste the report text', style: context.tt.titleMedium),
      const SizedBox(height: 8),
      TextField(
        controller: paste,
        minLines: 4,
        maxLines: 10,
        decoration: const InputDecoration(hintText: 'Test names, values, units and reference ranges'),
      ),
      const SizedBox(height: 10),
      OutlinedButton(
        onPressed: busy ? null : () => paste.text.trim().isEmpty ? null : extract(text: paste.text.trim()),
        child: const Text('Read pasted text'),
      ),
      const SizedBox(height: 20),
      if (status != null) Spinner(status!),
      if (error != null) ErrorText(error!),
      if (error != null && status == null && _canRetry && pages.isEmpty) ...[
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: () => extract(files: _lastFiles, text: _lastText),
          icon: const Icon(Icons.refresh, size: 18),
          label: const Text('Try again'),
        ),
      ],
      const SizedBox(height: 12),
      Text('Your file goes straight from this device to ${store.aiConfig.label} using your own API key. Nothing is stored on any other server.',
          style: TextStyle(color: b.mute, fontSize: 13)),
    ];
  }

  Future<void> _editAt(int? i) async {
    final res = results!;
    final r = await editResultDialog(context, result: i == null ? null : res[i]);
    if (r == null || !mounted) return;
    setState(() => i == null ? res.add(r) : res[i] = r);
  }

  List<Widget> _review(BuildContext context) {
    final b = context.bw;
    final res = results!;
    return [
      Text('${res.length} results found', style: context.tt.headlineSmall),
      const SizedBox(height: 4),
      Text('Check who it is for and the date, then save. Tap a result to fix a misread value, unit or range.', style: TextStyle(color: b.mute)),
      const SizedBox(height: 16),
      _whoAndWhat(context),
      const SizedBox(height: 16),
      Wrap(spacing: 12, runSpacing: 12, children: [
        SizedBox(
          width: 220,
          child: TextField(
            controller: date,
            readOnly: true,
            onTap: pickDate,
            decoration: const InputDecoration(labelText: 'Collection date', suffixIcon: Icon(Icons.event)),
          ),
        ),
        SizedBox(width: 320, child: TextField(controller: lab, decoration: const InputDecoration(labelText: 'Lab'))),
      ]),
      const SizedBox(height: 16),
      Container(
        decoration: BoxDecoration(border: Border.all(color: b.line, width: 2), borderRadius: BorderRadius.circular(12)),
        clipBehavior: Clip.antiAlias,
        child: Column(children: [
          for (var i = 0; i < res.length; i++)
            ResultRow(res[i], onEdit: () => _editAt(i), onRemove: () => setState(() => res.removeAt(i))),
        ]),
      ),
      const SizedBox(height: 10),
      TextButton.icon(onPressed: () => _editAt(null), icon: const Icon(Icons.add), label: const Text('Add a missing result')),
      const SizedBox(height: 16),
      if (error != null) ...[ErrorText(error!), const SizedBox(height: 10)],
      Wrap(spacing: 10, runSpacing: 10, children: [
        OutlinedButton(onPressed: () => setState(() => parsed = false), child: const Text('Start over')),
        FilledButton(onPressed: saving || res.isEmpty ? null : save, child: const Text('Save report')),
      ]),
    ];
  }

  /// Person and category, both filled in automatically and changeable.
  Widget _whoAndWhat(BuildContext context) {
    final b = context.bw;
    final unknownName = patientName.isNotEmpty && !personMatched;
    return BCard(
      color: b.panel,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
          SizedBox(
            width: 260,
            child: DropdownButtonFormField<String>(
              key: ValueKey('who-$personId-${store.people.length}'),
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
              onChanged: (v) => setState(() => personId = v ?? personId),
            ),
          ),
          SizedBox(
            width: 260,
            child: DropdownButtonFormField<String>(
              initialValue: category,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Category', helperText: 'Picked by AI, change if needed'),
              items: [
                for (final c in kRecordCats)
                  DropdownMenuItem(
                      value: c,
                      child: Row(children: [
                        Icon(categoryIcon(c), size: 18),
                        const SizedBox(width: 8),
                        Flexible(child: Text(c, overflow: TextOverflow.ellipsis)),
                      ])),
              ],
              onChanged: (v) => setState(() => category = v ?? category),
            ),
          ),
        ]),
        if (patientName.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
              personMatched
                  ? 'Name on report: $patientName — matched to ${store.personById(personId)?.name ?? ''}.'
                  : 'Name on report: $patientName — no one with that name yet.',
              style: TextStyle(fontSize: 13, color: b.mute)),
          if (unknownName)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: TextButton.icon(
                onPressed: () async {
                  final np = await editPerson(context, null, patientName);
                  if (np != null) {
                    setState(() {
                      personId = np.id;
                      personMatched = true;
                    });
                  }
                },
                icon: const Icon(Icons.person_add_alt),
                label: Text('Add $patientName as a new person'),
              ),
            ),
        ],
      ]),
    );
  }

  List<Widget> _reviewScan(BuildContext context) {
    final b = context.bw;
    Widget sec(String t, Widget c) => Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t, style: context.tt.titleMedium),
            const SizedBox(height: 6),
            c,
          ]),
        );
    return [
      Text(kind == 'scan' ? 'Scan report read' : 'Report read', style: context.tt.headlineSmall),
      const SizedBox(height: 4),
      Text('Check who it is for, the name and the date, then save.', style: TextStyle(color: b.mute)),
      const SizedBox(height: 16),
      _whoAndWhat(context),
      const SizedBox(height: 16),
      Wrap(spacing: 12, runSpacing: 12, children: [
        SizedBox(width: 320, child: TextField(controller: titleC, decoration: const InputDecoration(labelText: 'Name'))),
        SizedBox(
          width: 220,
          child: TextField(
            controller: date,
            readOnly: true,
            onTap: pickDate,
            decoration: const InputDecoration(labelText: 'Date', suffixIcon: Icon(Icons.event)),
          ),
        ),
        SizedBox(width: 320, child: TextField(controller: lab, decoration: const InputDecoration(labelText: 'Hospital or lab'))),
      ]),
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 8, children: [
        if (modality.isNotEmpty) Pill(modality, bg: b.panel, fg: context.cs.onSurface),
        if (bodyPart.isNotEmpty) Pill(bodyPart, bg: b.panel, fg: context.cs.onSurface),
      ]),
      if (summary.isNotEmpty) sec('In plain words', Text(summary, style: const TextStyle(fontSize: 16, height: 1.45))),
      if (flags.isNotEmpty) sec('To discuss with your doctor', Bullets('', flags)),
      if (impression.isNotEmpty) sec('Impression', Text(impression, style: const TextStyle(fontSize: 16, height: 1.45))),
      if (findings.isNotEmpty) sec('Findings', Bullets('', findings)),
      if ((results ?? []).isNotEmpty)
        sec('Measurements', Bullets('', [for (final x in results!) '${x.name}: ${x.display} ${x.unit} (range ${rangeText(x.lo, x.hi)})'])),
      const SizedBox(height: 20),
      if (error != null) ...[ErrorText(error!), const SizedBox(height: 10)],
      Wrap(spacing: 10, runSpacing: 10, children: [
        OutlinedButton(onPressed: () => setState(() => parsed = false), child: const Text('Start over')),
        FilledButton(onPressed: saving ? null : save, child: const Text('Save record')),
      ]),
    ];
  }
}
