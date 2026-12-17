import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'ai_client.dart';

/// Claude-backed [AiClient], talking to the Messages API over raw HTTP.
///
/// Dart has no official Anthropic SDK, so this speaks `POST /v1/messages`
/// directly and does what an SDK would: it retries what is worth retrying,
/// gives up on silence, aborts when the listener leaves, and turns every
/// failure into an [AiException].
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
/// backend and point [baseUrl] at that instead. The request shape is the same.
class AnthropicClient implements AiClient {
  AnthropicClient({
    required String apiKey,
    this.model = defaultModel,
    this.baseUrl = directUrl,
    http.Client? httpClient,
    this.maxRetries = 2,
    this.backoff = const Duration(milliseconds: 600),
  }) : _apiKey = apiKey,
       _http = httpClient ?? http.Client();

  static const defaultModel = 'claude-opus-5-5';
  static const directUrl = 'https://api.anthropic.com';
  static const apiVersion = '2023-06-01';

  /// Room for thinking as well as the answer, since both count. Length is set
  /// in the prompt; this only stops a runaway.
  static const _maxTokens = 16000;

  final String _apiKey;
  final String model;
  final String baseUrl;
  final http.Client _http;
  final int maxRetries;
  final Duration backoff;

  /// What the last finished request cost, for checking that caching works.
  AiUsage lastUsage = const AiUsage();

  @override
  String get displayName => 'Claude';

  @override
  /// A key, or a proxy of your own that adds it on the server.
  bool get isConfigured => _apiKey.isNotEmpty || baseUrl != directUrl;

  /// Models that can decline a request and have a stand-in on the server.
  bool get _hasFallback =>
      const ['claude-opus-5', 'claude-sonnet-5-5', 'claude-fable-5'].any(model.startsWith);

  /// Haiku 4.5 predates adaptive thinking and effort, and rejects both.
  bool get _hasEffort => !model.startsWith('claude-haiku-4');

  Map<String, String> get _headers => {
    if (_apiKey.isNotEmpty) 'x-api-key': _apiKey,
    'anthropic-version': apiVersion,
    'content-type': 'application/json',
    if (_hasFallback) 'anthropic-beta': 'server-side-fallback-2026-07-01',
    // Browsers need this to call the API directly. It exposes the key to
    // whoever opens the page, so it is for local previews only.
    if (kIsWeb && kDebugMode) 'anthropic-dangerous-direct-browser-access': 'true',
  };

  @visibleForTesting
  Map<String, dynamic> bodyFor(AiRequest r) {
    const cache = {'type': 'ephemeral'};
    return {
      'model': model,
      'max_tokens': _maxTokens,
      'stream': true,
      'system': [
        // Never changes, so every question after the first reads it from cache.
        {'type': 'text', 'text': r.system, 'cache_control': cache},
        {'type': 'text', 'text': r.context.toBriefing()},
      ],
      'messages': [
        for (final (i, m) in r.messages.indexed)
          {
            'role': m.role,
            'content': [
              {
                'type': 'text',
                'text': m.text,
                // The next question reuses everything up to here.
                if (i == r.messages.length - 1) 'cache_control': cache,
              },
            ],
          },
      ],
      if (_hasEffort) ...{
        'thinking': {'type': 'adaptive'},
        'output_config': {'effort': r.effort.name},
      },
      if (_hasFallback) 'fallbacks': 'default',
    };
  }

  @override
  Future<AiReply> complete(AiRequest request) async {
    final out = StringBuffer();
    await for (final chunk in stream(request)) {
      out.write(chunk);
    }
    return AiReply(out.toString().trim(), usage: lastUsage);
  }

  @override
  Stream<String> stream(AiRequest request) {
    final abort = Completer<void>();
    late final StreamController<String> out;
    out = StreamController<String>(
      onListen: () async {
        try {
          await _run(request, out, abort);
        } on AiException catch (e) {
          if (!abort.isCompleted) out.addError(e);
        } catch (e) {
          if (!abort.isCompleted) {
            out.addError(AiException(AiFailure.noConnection, detail: '$e'));
          }
        } finally {
          if (!abort.isCompleted) abort.complete();
          unawaited(out.close());
        }
      },
      onCancel: () {
        if (!abort.isCompleted) abort.complete();
      },
    );
    return out.stream;
  }

  Future<void> _run(AiRequest request, StreamController<String> out, Completer<void> abort) =>
      _send(jsonEncode(bodyFor(request)), request.timeout, out, abort);

  /// The request body for [structured], separate so tests can check it.
  @visibleForTesting
  Map<String, dynamic> structuredBody({
    required String system,
    required String prompt,
    required Map<String, dynamic> schema,
    Uint8List? image,
    String mediaType = 'image/jpeg',
    AiEffort effort = AiEffort.medium,
  }) => {
    'model': model,
    'max_tokens': _maxTokens,
    'stream': true,
    'system': [
      {
        'type': 'text',
        'text': system,
        'cache_control': {'type': 'ephemeral'},
      },
    ],
    'messages': [
      {
        'role': 'user',
        'content': [
          if (image != null)
            {
              'type': 'image',
              'source': {'type': 'base64', 'media_type': mediaType, 'data': base64Encode(image)},
            },
          {'type': 'text', 'text': prompt},
        ],
      },
    ],
    if (_hasEffort) 'thinking': {'type': 'adaptive'},
    'output_config': {
      if (_hasEffort) 'effort': effort.name,
      // Guarantees the answer is JSON that matches [schema].
      'format': {'type': 'json_schema', 'schema': schema},
    },
    if (_hasFallback) 'fallbacks': 'default',
  };

  /// One answer as JSON matching [schema], optionally about an [image]: for
  /// features that need data back (a meal photo's foods) rather than words.
  Future<Map<String, dynamic>> structured({
    required String system,
    required String prompt,
    required Map<String, dynamic> schema,
    Uint8List? image,
    String mediaType = 'image/jpeg',
    AiEffort effort = AiEffort.medium,
    Duration timeout = const Duration(seconds: 90),
  }) async {
    final body = jsonEncode(
      structuredBody(
        system: system,
        prompt: prompt,
        schema: schema,
        image: image,
        mediaType: mediaType,
        effort: effort,
      ),
    );
    final abort = Completer<void>();
    final out = StreamController<String>();
    final text = StringBuffer();
    final sub = out.stream.listen(text.write);
    try {
      await _send(body, timeout, out, abort);
    } finally {
      if (!abort.isCompleted) abort.complete();
      await out.close();
      await sub.cancel();
    }
    try {
      return jsonDecode(text.toString()) as Map<String, dynamic>;
    } on FormatException catch (e) {
      throw AiException(AiFailure.rejected, detail: 'Not JSON: $e');
    }
  }

  Future<void> _send(
    String body,
    Duration timeout,
    StreamController<String> out,
    Completer<void> abort,
  ) async {
    if (!isConfigured) throw const AiException(AiFailure.auth, detail: 'No API key.');

    for (var attempt = 0; ; attempt++) {
      var started = false;
      try {
        final res = await _open(body, timeout, abort);
        await _read(res, timeout, abort, (text) {
          started = true;
          out.add(text);
        });
        return;
      } on _Retryable catch (e) {
        // Once words are on screen, starting again would repeat them.
        if (abort.isCompleted) return;
        if (started || attempt >= maxRetries) throw e.cause;
        final wait = e.after ?? backoff * math.pow(2, attempt).toInt();
        // Nobody watches a spinner for longer than this; say so instead.
        if (wait > const Duration(seconds: 8)) throw e.cause;
        await Future.any([Future<void>.delayed(wait), abort.future]);
        if (abort.isCompleted) return;
      }
    }
  }

  Future<http.StreamedResponse> _open(String body, Duration timeout, Completer<void> abort) async {
    final req =
        http.AbortableRequest('POST', Uri.parse('$baseUrl/v1/messages'), abortTrigger: abort.future)
          ..headers.addAll(_headers)
          ..body = body;

    final http.StreamedResponse res;
    try {
      res = await _http.send(req).timeout(timeout);
    } on TimeoutException {
      throw const AiException(AiFailure.timeout);
    } on http.ClientException catch (e) {
      throw _Retryable(AiException(AiFailure.noConnection, detail: '$e'));
    }
    if (res.statusCode == 200) return res;

    final detail = _errorMessage(await res.stream.bytesToString());
    final code = res.statusCode;
    AiException fail(AiFailure kind) => AiException(kind, detail: detail, statusCode: code);
    final after = int.tryParse(res.headers['retry-after'] ?? '');
    throw switch (code) {
      401 || 403 => fail(AiFailure.auth),
      429 => _Retryable(
        fail(AiFailure.rateLimited),
        after: after == null ? null : Duration(seconds: after),
      ),
      >= 500 => _Retryable(
        fail(AiFailure.overloaded),
        after: after == null ? null : Duration(seconds: after),
      ),
      _ => fail(AiFailure.rejected),
    };
  }

  /// Reads server-sent events until the message ends.
  Future<void> _read(
    http.StreamedResponse res,
    Duration timeout,
    Completer<void> abort,
    void Function(String text) onText,
  ) async {
    var usage = const AiUsage();
    var finished = false;
    final lines = res.stream
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .timeout(timeout);
    try {
      await for (final line in lines) {
        if (abort.isCompleted) return;
        if (!line.startsWith('data:')) continue;
        final event = jsonDecode(line.substring(5)) as Map<String, dynamic>;
        switch (event['type']) {
          case 'message_start':
            final u = (event['message'] as Map?)?['usage'] as Map? ?? const {};
            usage = AiUsage(
              input: _int(u['input_tokens']),
              cacheRead: _int(u['cache_read_input_tokens']),
              cacheWrite: _int(u['cache_creation_input_tokens']),
            );
          case 'content_block_delta':
            // Thinking arrives as its own delta type and stays out of the UI.
            final delta = event['delta'] as Map?;
            if (delta?['type'] == 'text_delta') onText(delta!['text'] as String);
          case 'message_delta':
            usage = AiUsage(
              input: usage.input,
              cacheRead: usage.cacheRead,
              cacheWrite: usage.cacheWrite,
              output: _int((event['usage'] as Map?)?['output_tokens']),
            );
            if ((event['delta'] as Map?)?['stop_reason'] == 'refusal') {
              throw const AiException(AiFailure.refused);
            }
          case 'message_stop':
            finished = true;
          case 'error':
            final err = event['error'] as Map?;
            final e = AiException(
              err?['type'] == 'rate_limit_error' ? AiFailure.rateLimited : AiFailure.overloaded,
              detail: '${err?['message']}',
            );
            throw _Retryable(e);
        }
        if (finished) break;
      }
    } on TimeoutException {
      throw const AiException(AiFailure.timeout);
    } on http.ClientException catch (e) {
      throw _Retryable(AiException(AiFailure.noConnection, detail: '$e'));
    }
    if (!finished && !abort.isCompleted) {
      throw const _Retryable(AiException(AiFailure.noConnection, detail: 'Stream ended early.'));
    }
    lastUsage = usage;
    if (kDebugMode) {
      debugPrint(
        'Coach: ${usage.input} in, ${usage.cacheRead} cached, '
        '${usage.cacheWrite} written, ${usage.output} out',
      );
    }
  }

  static int _int(Object? v) => (v as num?)?.toInt() ?? 0;

  static String _errorMessage(String body) {
    try {
      final err = (jsonDecode(body) as Map)['error'] as Map?;
      return err?['message'] as String? ?? body;
    } catch (_) {
      return body;
    }
  }

  void dispose() => _http.close();
}

/// Worth another try, if nothing has been shown yet.
class _Retryable implements Exception {
  const _Retryable(this.cause, {this.after});

  final AiException cause;
  final Duration? after;
}
