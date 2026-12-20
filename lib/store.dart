// App state, kept on this device with shared_preferences.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ai.dart';
import 'models.dart';

class Store extends ChangeNotifier {
  static const _kReports = 'mf.reports.v1';
  static const _kInsights = 'mf.insights.v1';
  static const _kSettings = 'mf.settings.v1';
  static const _kChat = 'mf.chat.v1';

  SharedPreferences? _p;
  bool loaded = false;

  List<Report> reports = [];
  Map<String, Map<String, dynamic>> insights = {};
  List<ChatMsg> chat = [];
  List<Marker> markers = [];

  Provider provider = Provider.gemini;
  String geminiKey = '';
  String claudeKey = '';
  String geminiModel = kDefaultGeminiModel;
  String claudeModel = kDefaultClaudeModel;
  ThemeMode themeMode = ThemeMode.system;

  AiConfig get aiConfig => AiConfig(
        provider: provider,
        geminiKey: geminiKey,
        claudeKey: claudeKey,
        geminiModel: geminiModel,
        claudeModel: claudeModel,
      );
  AiClient get ai => AiClient(aiConfig);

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

  Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    try {
      final r = jsonDecode(_p!.getString(_kReports) ?? '[]') as List;
      reports = r.whereType<Map>().map((e) => Report.fromJson(Map<String, dynamic>.from(e))).toList();
    } catch (_) {
      reports = [];
    }
    try {
      final i = jsonDecode(_p!.getString(_kInsights) ?? '{}') as Map;
      insights = i.map((k, v) => MapEntry(k.toString(), Map<String, dynamic>.from(v as Map)));
    } catch (_) {
      insights = {};
    }
    try {
      final c = jsonDecode(_p!.getString(_kChat) ?? '[]') as List;
      chat = c.whereType<Map>().map((e) => ChatMsg.fromJson(Map<String, dynamic>.from(e))).toList();
    } catch (_) {
      chat = [];
    }
    try {
      final s = jsonDecode(_p!.getString(_kSettings) ?? '{}') as Map;
      provider = s['provider'] == 'claude' ? Provider.claude : Provider.gemini;
      geminiKey = s['geminiKey']?.toString() ?? '';
      claudeKey = s['claudeKey']?.toString() ?? '';
      geminiModel = (s['geminiModel']?.toString() ?? '').isEmpty ? kDefaultGeminiModel : s['geminiModel'].toString();
      claudeModel = (s['claudeModel']?.toString() ?? '').isEmpty ? kDefaultClaudeModel : s['claudeModel'].toString();
      themeMode = ThemeMode.values.firstWhere((t) => t.name == s['theme'], orElse: () => ThemeMode.system);
    } catch (_) {}
    _sort();
    loaded = true;
    notifyListeners();
  }

  void _sort() {
    reports.sort((a, b) {
      final c = a.date.compareTo(b.date);
      return c != 0 ? c : a.added.compareTo(b.added);
    });
    markers = buildMarkers(labs);
  }

  Future<void> _saveReports() async =>
      _p?.setString(_kReports, jsonEncode(reports.map((r) => r.toJson()).toList()));
  Future<void> _saveInsights() async => _p?.setString(_kInsights, jsonEncode(insights));
  Future<void> _saveChat() async => _p?.setString(_kChat, jsonEncode(chat.map((c) => c.toJson()).toList()));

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
        }));
    notifyListeners();
  }

  Future<void> addReport(Report r) async {
    reports.add(r);
    _sort();
    await _saveReports();
    notifyListeners();
  }

  Future<void> deleteReport(String id) async {
    reports.removeWhere((r) => r.id == id);
    insights.removeWhere((k, _) => k.endsWith('-$id'));
    _sort();
    await _saveReports();
    await _saveInsights();
    notifyListeners();
  }

  String markerInsightId(Marker m) => 'm-${m.key}-${latest?.id ?? ''}';
  String scanInsightId(Report r) => 'scan-${r.id}';
  String briefId() => 'brief-${reports.isEmpty ? '' : reports.last.id}';
  Map<String, dynamic>? get brief => insights[briefId()];

  Future<void> putInsight(String id, Map<String, dynamic> v) async {
    insights[id] = {...v, 'at': DateTime.now().millisecondsSinceEpoch};
    await _saveInsights();
    notifyListeners();
  }

  Future<void> setChat(List<ChatMsg> c) async {
    chat = c;
    await _saveChat();
    notifyListeners();
  }

  /// Text summary of every marker across reports, sent to the AI as context.
  String context() {
    final b = StringBuffer();
    b.writeln('Patient: ${latest?.patient.isNotEmpty == true ? latest!.patient : 'adult'}.');
    b.writeln('Lab reports oldest to newest: ${labs.map((r) => r.date).join(', ')}.');
    b.writeln('Markers (unit; lab reference range): values by date → status in latest report');
    for (final m in markers) {
      b.write('${m.name} [${m.cat}] (${m.unit}; ref ${m.range}): ');
      b.write(m.pts.map((p) => '${p.date}=${p.display}').join(', '));
      b.writeln(m.cur != null ? ' → ${m.st.label}' : ' (not in latest)');
    }
    final sc = reports.where((r) => !r.isLab).toList();
    if (sc.isNotEmpty) {
      b.writeln('\nScans and other reports (oldest to newest):');
      for (final r in sc) {
        b.write('- ${r.date}: ${r.displayTitle}${r.lab.isNotEmpty ? ' (${r.lab})' : ''}.');
        if (r.impression.isNotEmpty) b.write(' Impression: ${r.impression}.');
        if (r.findings.isNotEmpty) b.write(' Findings: ${r.findings.join('; ')}.');
        if (r.results.isNotEmpty) b.write(' Measurements: ${r.results.map((x) => '${x.name} ${x.display} ${x.unit}').join(', ')}.');
        b.writeln();
      }
    }
    return b.toString();
  }

  // ---------- backup ----------
  String exportJson() => const JsonEncoder.withIndent(' ').convert({
        'app': 'medfolio',
        'version': 1,
        'exported': DateTime.now().toIso8601String(),
        'reports': reports.map((r) => r.toJson()).toList(),
        'insights': insights,
      });

  /// Merges a backup into this device. Returns the number of reports added.
  Future<int> importJson(String text) async {
    final d = jsonDecode(text);
    if (d is! Map || d['reports'] is! List) {
      throw const FormatException('This is not a medfolio backup file.');
    }
    final have = reports.map((r) => r.id).toSet();
    var n = 0;
    for (final e in (d['reports'] as List).whereType<Map>()) {
      final r = Report.fromJson(Map<String, dynamic>.from(e));
      if (r.date.isEmpty || !r.hasContent || have.contains(r.id)) continue;
      reports.add(r);
      have.add(r.id);
      n++;
    }
    if (d['insights'] is Map) {
      (d['insights'] as Map).forEach((k, v) {
        if (v is Map) insights.putIfAbsent(k.toString(), () => Map<String, dynamic>.from(v));
      });
    }
    _sort();
    await _saveReports();
    await _saveInsights();
    notifyListeners();
    return n;
  }

  Future<void> wipe() async {
    reports = [];
    insights = {};
    chat = [];
    _sort();
    await _p?.remove(_kReports);
    await _p?.remove(_kInsights);
    await _p?.remove(_kChat);
    notifyListeners();
  }
}
