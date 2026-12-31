// App state, kept on this device with shared_preferences.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ai.dart';
import 'due.dart';
import 'models.dart';

class Store extends ChangeNotifier {
  static const _kReports = 'mf.reports.v1';
  static const _kInsights = 'mf.insights.v1';
  static const _kSettings = 'mf.settings.v1';
  static const _kChat = 'mf.chat.v1';
  static const _kPeople = 'mf.people.v1';

  SharedPreferences? _p;
  bool loaded = false;

  /// Every record on this device, for all people, oldest first.
  List<Report> allReports = [];
  List<Person> people = [Person(id: 'me', name: 'Me', relation: 'Me')];
  String activeId = 'me';
  Map<String, Map<String, dynamic>> insights = {};
  Map<String, List<ChatMsg>> _chats = {};
  List<Marker> markers = [];

  Provider provider = Provider.gemini;
  String geminiKey = '';
  String claudeKey = '';
  String geminiModel = kDefaultGeminiModel;
  String claudeModel = kDefaultClaudeModel;
  ThemeMode themeMode = ThemeMode.system;

  /// Ask for fingerprint/PIN when the Android app opens.
  bool lockOn = false;

  AiConfig get aiConfig => AiConfig(
        provider: provider,
        geminiKey: geminiKey,
        claudeKey: claudeKey,
        geminiModel: geminiModel,
        claudeModel: claudeModel,
      );
  AiClient get ai => AiClient(aiConfig);

  Person get active => people.firstWhere((p) => p.id == activeId, orElse: () => people.first);
  Person? personById(String id) => people.where((p) => p.id == id).firstOrNull;

  /// The active person's records, oldest first. Every screen works on these.
  List<Report> get reports => allReports.where((r) => r.personId == active.id).toList();

  /// Lab reports (numeric results), oldest first. Markers and comparisons use these.
  List<Report> get labs => reports.where((r) => r.isLab).toList();

  /// Scans and other non-numeric reports, newest first.
  List<Report> get scans => reports.where((r) => !r.isLab).toList().reversed.toList();
  Report? get latest => labs.isEmpty ? null : labs.last;
  Report? get previous {
    final l = labs;
    return l.length < 2 ? null : l[l.length - 2];
  }

  List<Marker> get current => markers.where((m) => m.cur != null).toList();
  List<Marker> get flagged =>
      current.where((m) => m.st.isOut).toList()..sort((a, b) => b.outBy.compareTo(a.outBy));
  /// Tests due again for the active person, soonest first.
  List<DueTest> get due => dueTests(reports, markers);
  int recordCount(String personId) => allReports.where((r) => r.personId == personId).length;

  Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    try {
      final r = jsonDecode(_p!.getString(_kReports) ?? '[]') as List;
      allReports = r.whereType<Map>().map((e) => Report.fromJson(Map<String, dynamic>.from(e))).toList();
    } catch (_) {
      allReports = [];
    }
    try {
      final ps = jsonDecode(_p!.getString(_kPeople) ?? '[]') as List;
      final list = ps.whereType<Map>().map((e) => Person.fromJson(Map<String, dynamic>.from(e))).toList();
      if (list.isNotEmpty) people = list;
    } catch (_) {}
    try {
      final i = jsonDecode(_p!.getString(_kInsights) ?? '{}') as Map;
      insights = i.map((k, v) => MapEntry(k.toString(), Map<String, dynamic>.from(v as Map)));
    } catch (_) {
      insights = {};
    }
    try {
      final c = jsonDecode(_p!.getString(_kChat) ?? '{}');
      List<ChatMsg> parse(dynamic l) =>
          (l as List).whereType<Map>().map((e) => ChatMsg.fromJson(Map<String, dynamic>.from(e))).toList();
      // Older versions kept one chat as a list; it belongs to "me".
      _chats = c is List
          ? {'me': parse(c)}
          : (c as Map).map((k, v) => MapEntry(k.toString(), parse(v)));
    } catch (_) {
      _chats = {};
    }
    try {
      final s = jsonDecode(_p!.getString(_kSettings) ?? '{}') as Map;
      provider = s['provider'] == 'claude' ? Provider.claude : Provider.gemini;
      geminiKey = s['geminiKey']?.toString() ?? '';
      claudeKey = s['claudeKey']?.toString() ?? '';
      geminiModel = (s['geminiModel']?.toString() ?? '').isEmpty ? kDefaultGeminiModel : s['geminiModel'].toString();
      claudeModel = (s['claudeModel']?.toString() ?? '').isEmpty ? kDefaultClaudeModel : s['claudeModel'].toString();
      themeMode = ThemeMode.values.firstWhere((t) => t.name == s['theme'], orElse: () => ThemeMode.system);
      activeId = s['active']?.toString() ?? 'me';
      lockOn = s['lock'] == true;
    } catch (_) {}
    _ensurePeople();
    _sort();
    loaded = true;
    notifyListeners();
  }

  /// Every record must belong to someone on the people list.
  void _ensurePeople() {
    if (people.isEmpty) people = [Person(id: 'me', name: 'Me', relation: 'Me')];
    final ids = people.map((p) => p.id).toSet();
    for (final r in allReports) {
      if (!ids.contains(r.personId)) {
        if (r.personId == 'me') {
          people.insert(0, Person(id: 'me', name: 'Me', relation: 'Me'));
        } else {
          people.add(Person(id: r.personId, name: 'Family member'));
        }
        ids.add(r.personId);
      }
    }
    if (!ids.contains(activeId)) activeId = people.first.id;
  }

  void _sort() {
    allReports.sort((a, b) {
      final c = a.date.compareTo(b.date);
      return c != 0 ? c : a.added.compareTo(b.added);
    });
    markers = buildMarkers(labs);
  }

  Future<void> _saveReports() async =>
      _p?.setString(_kReports, jsonEncode(allReports.map((r) => r.toJson()).toList()));
  Future<void> _savePeople() async => _p?.setString(_kPeople, jsonEncode(people.map((p) => p.toJson()).toList()));
  Future<void> _saveInsights() async => _p?.setString(_kInsights, jsonEncode(insights));
  Future<void> _saveChat() async => _p?.setString(
      _kChat, jsonEncode(_chats.map((k, v) => MapEntry(k, v.map((c) => c.toJson()).toList()))));

  Future<void> saveSettings() async {
    await _p?.setString(
        _kSettings,
        jsonEncode({
          'provider': provider.name,
          'geminiKey': geminiKey,
          'claudeKey': claudeKey,
          'geminiModel': geminiModel,
          'claudeModel': claudeModel,
          'theme': themeMode.name,
          'active': activeId,
          'lock': lockOn,
        }));
    notifyListeners();
  }

  // ---------- people ----------
  Future<void> setActive(String id) async {
    if (personById(id) == null) return;
    activeId = id;
    _sort();
    await saveSettings();
  }

  Future<Person> addPerson(Person p) async {
    people.add(p);
    await _savePeople();
    notifyListeners();
    return p;
  }

  Future<void> updatePerson(Person p) async {
    await _savePeople();
    notifyListeners();
  }

  /// Removes a person and all of their records.
  Future<void> deletePerson(String id) async {
    if (people.length <= 1) return;
    final ids = allReports.where((r) => r.personId == id).map((r) => r.id).toSet();
    allReports.removeWhere((r) => r.personId == id);
    insights.removeWhere((k, _) => ids.any((rid) => k.contains(rid)));
    _chats.remove(id);
    people.removeWhere((p) => p.id == id);
    if (activeId == id) activeId = people.first.id;
    _sort();
    await _saveReports();
    await _savePeople();
    await _saveInsights();
    await _saveChat();
    await saveSettings();
  }

  /// The person whose name matches the name printed on a report, if any.
  Person? findPerson(String patientName) {
    String clean(String s) => s
        .toLowerCase()
        .replaceAll(RegExp(r'\b(mr|mrs|ms|miss|dr|master|baby|smt|shri|sri)\b\.?'), ' ')
        .replaceAll(RegExp(r'[^a-z ]'), ' ')
        .split(RegExp(r'\s+'))
        .where((w) => w.length > 1)
        .join(' ');
    final n = clean(patientName);
    if (n.isEmpty) return null;
    final words = n.split(' ').toSet();
    Person? best;
    var bestScore = 0;
    for (final p in people) {
      final pn = clean(p.name);
      if (pn.isEmpty || pn == 'me') continue;
      final pw = pn.split(' ');
      var s = 0;
      if (pn == n) {
        s = 100;
      } else if (pw.every(words.contains)) {
        s = 10 + pw.length;
      } else if (words.contains(pw.first)) {
        s = 5;
      }
      if (s > bestScore) {
        bestScore = s;
        best = p;
      }
    }
    return best;
  }

  /// Picks the person a report most likely belongs to: a name match, else whoever is on screen.
  Person matchPerson(String patientName) => findPerson(patientName) ?? active;

  // ---------- records ----------
  Future<void> addReport(Report r) async {
    allReports.add(r);
    _sort();
    await _saveReports();
    notifyListeners();
  }

  /// Saves edits made to a record's fields (date, title, category, person).
  Future<void> updateReport(Report r) async {
    _sort();
    await _saveReports();
    notifyListeners();
  }

  Future<void> deleteReport(String id) async {
    allReports.removeWhere((r) => r.id == id);
    insights.removeWhere((k, _) => k.contains(id));
    _sort();
    await _saveReports();
    await _saveInsights();
    notifyListeners();
  }

  String markerInsightId(Marker m) => 'm-${m.key}-${latest?.id ?? ''}';
  String scanInsightId(Report r) => 'scan-${r.id}';
  String compareInsightId(Report r, Report prev) => 'cmp-${r.id}-${prev.id}';
  String briefId() => 'brief-${active.id}-${reports.isEmpty ? '' : reports.last.id}';
  Map<String, dynamic>? get brief => insights[briefId()];

  Future<void> putInsight(String id, Map<String, dynamic> v) async {
    insights[id] = {...v, 'at': DateTime.now().millisecondsSinceEpoch};
    await _saveInsights();
    notifyListeners();
  }

  /// Earlier non-lab records of the same person, best comparison first.
  List<Report> comparableBefore(Report r) {
    final words = _bodyWords(r);
    int score(Report o) {
      var s = 0;
      if (o.category == r.category) s += 2;
      if (o.modality.isNotEmpty && o.modality.toLowerCase() == r.modality.toLowerCase()) s += 2;
      if (_bodyWords(o).intersection(words).isNotEmpty) s += 3;
      return s;
    }

    final list = allReports
        .where((o) =>
            o.id != r.id &&
            o.personId == r.personId &&
            !o.isLab &&
            (o.date.compareTo(r.date) < 0 || (o.date == r.date && o.added < r.added)))
        .toList();
    list.sort((a, b) {
      final c = score(b).compareTo(score(a));
      return c != 0 ? c : b.date.compareTo(a.date);
    });
    return list;
  }

  /// True when an earlier record looks like the same kind of test on the same body area.
  bool isSameStudy(Report a, Report b) {
    final same = a.category == b.category &&
        (a.modality.isEmpty || b.modality.isEmpty || a.modality.toLowerCase() == b.modality.toLowerCase());
    final wa = _bodyWords(a), wb = _bodyWords(b);
    return same && (wa.isEmpty && wb.isEmpty || wa.intersection(wb).isNotEmpty);
  }

  static const _stop = {'and', 'the', 'of', 'with', 'scan', 'report', 'study', 'test', 'left', 'right', 'both'};
  Set<String> _bodyWords(Report r) => '${r.bodyPart} ${r.title}'
      .toLowerCase()
      .split(RegExp(r'[^a-z]+'))
      .where((w) => w.length > 2 && !_stop.contains(w) && w != r.modality.toLowerCase())
      .toSet();

  // ---------- chat (one per person) ----------
  List<ChatMsg> get chat => _chats[active.id] ?? [];

  Future<void> setChat(List<ChatMsg> c) async {
    _chats[active.id] = c;
    await _saveChat();
    notifyListeners();
  }

  /// Text summary of one person's records (the active person by default), sent to the AI as context.
  String context([String? personId]) {
    final p = personById(personId ?? active.id) ?? active;
    final recs = allReports.where((r) => r.personId == p.id).toList();
    final lbs = recs.where((r) => r.isLab).toList();
    final mks = p.id == active.id ? markers : buildMarkers(lbs);
    final b = StringBuffer();
    final fromReport = lbs.isNotEmpty ? lbs.last.patient : (recs.isEmpty ? '' : recs.last.patient);
    b.writeln('Person: ${p.describe()}${fromReport.isNotEmpty ? '; report shows: $fromReport' : ''}.');
    b.writeln('Lab reports oldest to newest: ${lbs.map((r) => r.date).join(', ')}.');
    b.writeln('Markers (unit; lab reference range): values by date → status in latest report');
    for (final m in mks) {
      b.write('${m.name} [${m.cat}] (${m.unit}; ref ${m.range}): ');
      b.write(m.pts.map((p) => '${p.date}=${p.display}${p.orig.isNotEmpty ? ' (reported as ${p.orig})' : ''}').join(', '));
      b.write(m.other.map((o) => '; ${o.date}=${o.display} ${o.unit} (ref ${o.range}, other unit)').join());
      b.writeln(m.cur != null ? ' → ${m.st.label}' : ' (not in latest)');
    }
    final sc = recs.where((r) => !r.isLab).toList();
    if (sc.isNotEmpty) {
      b.writeln('\nScans and other reports (oldest to newest):');
      for (final r in sc) {
        b.write('- ${r.date} [${r.category}]: ${r.displayTitle}${r.lab.isNotEmpty ? ' (${r.lab})' : ''}.');
        if (r.impression.isNotEmpty) b.write(' Impression: ${r.impression}.');
        if (r.findings.isNotEmpty) b.write(' Findings: ${r.findings.join('; ')}.');
        if (r.results.isNotEmpty) {
          b.write(' Measurements: ${r.results.map((x) => '${x.name} ${x.display} ${x.unit}').join(', ')}.');
        }
        b.writeln();
      }
    }
    return b.toString();
  }

  // ---------- backup ----------
  String exportJson() => const JsonEncoder.withIndent(' ').convert({
        'app': 'medfolio',
        'version': 3,
        'exported': DateTime.now().toIso8601String(),
        'people': people.map((p) => p.toJson()).toList(),
        'reports': allReports.map((r) => r.toJson()).toList(),
        'insights': insights,
        'chats': _chats.map((k, v) => MapEntry(k, v.map((c) => c.toJson()).toList())),
      });

  /// Merges a backup into this device. Returns the number of records added.
  Future<int> importJson(String text) async {
    final d = jsonDecode(text);
    if (d is! Map || d['reports'] is! List) {
      throw const FormatException('This is not a medfolio backup file.');
    }
    if (d['people'] is List) {
      final have = people.map((p) => p.id).toSet();
      for (final e in (d['people'] as List).whereType<Map>()) {
        final p = Person.fromJson(Map<String, dynamic>.from(e));
        if (have.contains(p.id)) {
          // Keep the name given on this device, unless it is still the default.
          final mine = personById(p.id)!;
          if (mine.name == 'Me' && p.name.isNotEmpty) {
            mine.name = p.name;
            mine.sex = mine.sex.isEmpty ? p.sex : mine.sex;
            mine.birthYear ??= p.birthYear;
          }
          continue;
        }
        people.add(p);
        have.add(p.id);
      }
    }
    final have = allReports.map((r) => r.id).toSet();
    var n = 0;
    for (final e in (d['reports'] as List).whereType<Map>()) {
      final r = Report.fromJson(Map<String, dynamic>.from(e));
      if (r.date.isEmpty || !r.hasContent || have.contains(r.id)) continue;
      allReports.add(r);
      have.add(r.id);
      n++;
    }
    if (d['insights'] is Map) {
      (d['insights'] as Map).forEach((k, v) {
        if (v is Map) insights.putIfAbsent(k.toString(), () => Map<String, dynamic>.from(v));
      });
    }
    if (d['chats'] is Map) {
      (d['chats'] as Map).forEach((k, v) {
        final id = k.toString();
        if (v is! List || (_chats[id]?.isNotEmpty ?? false)) return;
        _chats[id] = v.whereType<Map>().map((e) => ChatMsg.fromJson(Map<String, dynamic>.from(e))).toList();
      });
    }
    _ensurePeople();
    _sort();
    await _saveReports();
    await _savePeople();
    await _saveInsights();
    await _saveChat();
    notifyListeners();
    return n;
  }

  Future<void> wipe() async {
    allReports = [];
    insights = {};
    _chats = {};
    _sort();
    await _p?.remove(_kReports);
    await _p?.remove(_kInsights);
    await _p?.remove(_kChat);
    notifyListeners();
  }
}
