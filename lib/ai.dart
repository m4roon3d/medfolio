// AI client: Gemini or Claude, called straight from the device with the user's own key.
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

class AiFile {
  final Uint8List bytes;
  final String mime;
  AiFile(this.bytes, this.mime);
}

class ChatMsg {
  final String role; // 'user' | 'assistant'
  final String text;
  ChatMsg(this.role, this.text);
  Map<String, dynamic> toJson() => {'role': role, 'text': text};
  static ChatMsg fromJson(Map<String, dynamic> j) =>
      ChatMsg(j['role']?.toString() ?? 'user', j['text']?.toString() ?? '');
}

class AiException implements Exception {
  final String message;
  AiException(this.message);
  @override
  String toString() => message;
}

enum Provider { gemini, claude }

class AiConfig {
  final Provider provider;
  final String geminiKey;
  final String claudeKey;
  final String geminiModel;
  final String claudeModel;
  const AiConfig({
    required this.provider,
    required this.geminiKey,
    required this.claudeKey,
    required this.geminiModel,
    required this.claudeModel,
  });
  String get key => provider == Provider.gemini ? geminiKey : claudeKey;
  bool get ready => key.trim().isNotEmpty;
  String get label => provider == Provider.gemini ? 'Gemini' : 'Claude';
}

const kDefaultGeminiModel = 'gemini-flash-latest';
const kDefaultClaudeModel = 'claude-sonnet-5-5';

const kRules =
    'You are a careful clinical educator helping a person understand their own blood test results. '
    'Be specific to their actual numbers, trends and how markers relate to each other. '
    'Present causes as common possibilities, never as a diagnosis. '
    'Give practical lifestyle, diet (Indian diet where relevant), sleep, exercise and follow-up-test suggestions. '
    'Never name medicine doses or tell them to start or stop a medicine or supplement; say what to discuss with a doctor instead. '
    'Mention when a value could need prompt medical attention. Use plain language.';

class AiClient {
  final AiConfig cfg;
  AiClient(this.cfg);

  static const _timeout = Duration(minutes: 4);

  /// Asks for a JSON object and parses it.
  Future<Map<String, dynamic>> json(String prompt, {List<AiFile> files = const [], int maxTokens = 8000}) async {
    final text = await _call([ChatMsg('user', prompt)], files: files, wantJson: true, maxTokens: maxTokens);
    return _parseJson(text);
  }

  /// Plain chat answer.
  Future<String> chat(List<ChatMsg> msgs) => _call(msgs, maxTokens: 3000);

  Future<String> _call(List<ChatMsg> msgs,
      {List<AiFile> files = const [], bool wantJson = false, int maxTokens = 4000}) async {
    if (!cfg.ready) {
      throw AiException('Add your ${cfg.label} API key in Settings to use AI features.');
    }
    // Phones drop connections when the network switches or the app is briefly in the background,
    // so a dropped connection is retried twice before giving up.
    for (var attempt = 0;; attempt++) {
      try {
        return cfg.provider == Provider.gemini
            ? await _gemini(msgs, files, wantJson)
            : await _claude(msgs, files, maxTokens);
      } on AiException {
        rethrow;
      } catch (e) {
        final dropped = isDroppedConnection(e);
        if (dropped && attempt < 2) {
          await Future.delayed(Duration(seconds: 2 + attempt * 3));
          continue;
        }
        if (dropped) {
          throw AiException('The connection to ${cfg.label} dropped while it was reading. '
              'Keep medfolio open on screen, check your internet, then tap Try again.');
        }
        throw AiException('Could not reach ${cfg.label}: $e');
      }
    }
  }

  /// True for network errors worth retrying: aborted, reset or closed connections and lookups that failed.
  static bool isDroppedConnection(Object e) {
    final t = e.toString().toLowerCase();
    return const [
      'connection abort',
      'connection reset',
      'connection closed',
      'connection terminated',
      'broken pipe',
      'failed host lookup',
      'network is unreachable',
      'socketexception',
      'handshakeexception',
      'xmlhttprequest error',
    ].any(t.contains);
  }

  Future<String> _gemini(List<ChatMsg> msgs, List<AiFile> files, bool wantJson) async {
    final model = cfg.geminiModel.trim().isEmpty ? kDefaultGeminiModel : cfg.geminiModel.trim();
    final contents = <Map<String, dynamic>>[];
    for (var i = 0; i < msgs.length; i++) {
      final m = msgs[i];
      final parts = <Map<String, dynamic>>[
        {'text': m.text}
      ];
      if (i == msgs.length - 1) {
        for (final f in files) {
          parts.add({
            'inline_data': {'mime_type': f.mime, 'data': base64Encode(f.bytes)}
          });
        }
      }
      contents.add({'role': m.role == 'assistant' ? 'model' : 'user', 'parts': parts});
    }
    final body = {
      'contents': contents,
      if (wantJson) 'generationConfig': {'responseMimeType': 'application/json'},
    };
    final res = await http
        .post(
          Uri.parse('https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent'),
          headers: {'content-type': 'application/json', 'x-goog-api-key': cfg.geminiKey.trim()},
          body: jsonEncode(body),
        )
        .timeout(_timeout);
    final j = _decode(res);
    if (res.statusCode != 200) {
      final msg = (j['error'] is Map ? j['error']['message'] : null) ?? res.reasonPhrase;
      throw AiException(_friendly('Gemini', res.statusCode, msg?.toString() ?? ''));
    }
    final cands = (j['candidates'] as List?) ?? [];
    if (cands.isEmpty) {
      final why = j['promptFeedback']?['blockReason'];
      throw AiException('Gemini returned no answer${why != null ? ' ($why)' : ''}. Try again or switch to Claude.');
    }
    final parts = (cands.first['content']?['parts'] as List?) ?? [];
    return parts.map((p) => (p is Map && p['thought'] != true) ? (p['text'] ?? '') : '').join();
  }

  Future<String> _claude(List<ChatMsg> msgs, List<AiFile> files, int maxTokens) async {
    final model = cfg.claudeModel.trim().isEmpty ? kDefaultClaudeModel : cfg.claudeModel.trim();
    final messages = <Map<String, dynamic>>[];
    for (var i = 0; i < msgs.length; i++) {
      final m = msgs[i];
      final content = <Map<String, dynamic>>[];
      if (i == msgs.length - 1) {
        for (final f in files) {
          final src = {'type': 'base64', 'media_type': f.mime, 'data': base64Encode(f.bytes)};
          content.add({'type': f.mime == 'application/pdf' ? 'document' : 'image', 'source': src});
        }
      }
      content.add({'type': 'text', 'text': m.text});
      messages.add({'role': m.role == 'assistant' ? 'assistant' : 'user', 'content': content});
    }
    final res = await http
        .post(
          Uri.parse('https://api.anthropic.com/v1/messages'),
          headers: {
            'content-type': 'application/json',
            'x-api-key': cfg.claudeKey.trim(),
            'anthropic-version': '2023-06-01',
            'anthropic-dangerous-direct-browser-access': 'true',
          },
          body: jsonEncode({'model': model, 'max_tokens': maxTokens, 'messages': messages}),
        )
        .timeout(_timeout);
    final j = _decode(res);
    if (res.statusCode != 200) {
      final msg = (j['error'] is Map ? j['error']['message'] : null) ?? res.reasonPhrase;
      throw AiException(_friendly('Claude', res.statusCode, msg?.toString() ?? ''));
    }
    final content = (j['content'] as List?) ?? [];
    return content.map((c) => (c is Map && c['type'] == 'text') ? (c['text'] ?? '') : '').join();
  }

  static Map<String, dynamic> _decode(http.Response res) {
    try {
      final d = jsonDecode(utf8.decode(res.bodyBytes));
      return d is Map<String, dynamic> ? d : {};
    } catch (_) {
      return {};
    }
  }

  static String _friendly(String who, int code, String msg) {
    if (code == 401 || code == 403) return '$who rejected the API key. Check it in Settings. ($msg)';
    if (code == 429) return '$who rate limit reached. Wait a minute and try again. ($msg)';
    if (code == 404) return '$who model not found. Check the model name in Settings. ($msg)';
    return '$who error $code: $msg';
  }

  static Map<String, dynamic> _parseJson(String text) {
    var t = text.trim();
    final fence = RegExp(r'```(?:json)?\s*([\s\S]*?)```').firstMatch(t);
    if (fence != null) t = fence.group(1)!.trim();
    final a = t.indexOf('{'), b = t.lastIndexOf('}');
    if (a < 0 || b <= a) throw AiException('The AI answer was not in the expected format. Try again.');
    try {
      final d = jsonDecode(t.substring(a, b + 1));
      if (d is Map<String, dynamic>) return d;
    } catch (_) {}
    throw AiException('The AI answer could not be read. Try again.');
  }
}
