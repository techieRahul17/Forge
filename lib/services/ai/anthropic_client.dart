import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'ai_client.dart';

/// Claude-backed [AiClient], talking to the Messages API over raw HTTP.
///
/// Dart has no official Anthropic SDK, so this speaks the REST endpoint
/// directly — `POST /v1/messages` with `x-api-key` and `anthropic-version`.
///
/// ## Wiring up a key
/// Put it in `.env` at the project root (already gitignored):
///
/// ```
/// ANTHROPIC_API_KEY=sk-ant-...
/// ```
///
/// Shipping a key inside a mobile binary means shipping it to every user who
/// unzips the APK. For a real release, proxy these calls through your own
/// backend and point [baseUrl] at that instead — the request shape is the same.
class AnthropicClient implements AiClient {
  AnthropicClient({
    required String apiKey,
    this.model = defaultModel,
    this.baseUrl = 'https://api.anthropic.com',
    http.Client? httpClient,
  })  : _apiKey = apiKey,
        _http = httpClient ?? http.Client();

  /// Latest Opus. Fast, cheap alternatives if the coach gets chatty:
  /// `claude-sonnet-5`, or `claude-haiku-4-5` for one-line hype messages.
  static const defaultModel = 'claude-opus-5';
  static const apiVersion = '2023-06-01';

  final String _apiKey;
  final String model;
  final String baseUrl;
  final http.Client _http;

  @override
  String get displayName => 'Claude ($model)';

  @override
  bool get isConfigured => _apiKey.isNotEmpty;

  Map<String, String> get _headers => {
        'x-api-key': _apiKey,
        'anthropic-version': apiVersion,
        'content-type': 'application/json',
      };

  Map<String, dynamic> _body(AiRequest r, {required bool stream}) => {
        'model': model,
        'max_tokens': r.maxTokens,
        'system': r.system,
        'messages': r.messages.map((m) => m.toJson()).toList(),
        // Adaptive thinking lets Claude decide how much to reason per request.
        // There is no token budget to tune — depth is controlled by `effort`.
        'thinking': {'type': 'adaptive'},
        'output_config': {'effort': r.effort.name},
        if (stream) 'stream': true,
      };

  @override
  Future<AiReply> complete(AiRequest request) async {
    if (!isConfigured) {
      throw const AiException('No ANTHROPIC_API_KEY configured.', statusCode: 401);
    }

    final res = await _http.post(
      Uri.parse('$baseUrl/v1/messages'),
      headers: _headers,
      body: jsonEncode(_body(request, stream: false)),
    );

    if (res.statusCode != 200) {
      throw AiException(_errorMessage(res.body), statusCode: res.statusCode);
    }

    final json = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;

    // A refusal comes back as a normal 200 — check before reading content.
    if (json['stop_reason'] == 'refusal') {
      return const AiReply(
        'I can\'t help with that one. Ask me something about your training or nutrition.',
        refused: true,
      );
    }

    final blocks = (json['content'] as List?) ?? const [];
    final text = blocks
        .whereType<Map<String, dynamic>>()
        .where((b) => b['type'] == 'text')
        .map((b) => b['text'] as String? ?? '')
        .join();

    final usage = json['usage'] as Map<String, dynamic>? ?? const {};
    return AiReply(
      text.trim(),
      inputTokens: (usage['input_tokens'] as num?)?.toInt() ?? 0,
      outputTokens: (usage['output_tokens'] as num?)?.toInt() ?? 0,
    );
  }

  @override
  Stream<String> stream(AiRequest request) async* {
    if (!isConfigured) {
      throw const AiException('No ANTHROPIC_API_KEY configured.', statusCode: 401);
    }

    final req = http.Request('POST', Uri.parse('$baseUrl/v1/messages'))
      ..headers.addAll(_headers)
      ..body = jsonEncode(_body(request, stream: true));

    final res = await _http.send(req);

    if (res.statusCode != 200) {
      final body = await res.stream.bytesToString();
      throw AiException(_errorMessage(body), statusCode: res.statusCode);
    }

    // Server-sent events: `data: {...}` lines separated by blank lines.
    final lines = res.stream.transform(utf8.decoder).transform(const LineSplitter());

    await for (final line in lines) {
      if (!line.startsWith('data:')) continue;
      final payload = line.substring(5).trim();
      if (payload.isEmpty || payload == '[DONE]') continue;

      final event = jsonDecode(payload) as Map<String, dynamic>;
      switch (event['type']) {
        case 'content_block_delta':
          final delta = event['delta'] as Map<String, dynamic>?;
          // Thinking deltas are omitted by default; only text reaches the UI.
          if (delta?['type'] == 'text_delta') {
            yield delta!['text'] as String;
          }
        case 'message_delta':
          final stop = (event['delta'] as Map<String, dynamic>?)?['stop_reason'];
          if (stop == 'refusal') {
            yield '\n\nI can\'t help with that one.';
          }
        case 'error':
          final err = event['error'] as Map<String, dynamic>?;
          throw AiException(err?['message'] as String? ?? 'Stream error');
      }
    }
  }

  String _errorMessage(String body) {
    try {
      final json = jsonDecode(body) as Map<String, dynamic>;
      final err = json['error'] as Map<String, dynamic>?;
      return err?['message'] as String? ?? body;
    } catch (_) {
      return body;
    }
  }

  void dispose() => _http.close();
}
