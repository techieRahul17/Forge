/// The seam every AI feature in FORGE talks through.
///
/// Nothing in the UI knows whether an answer came from a cloud model or the
/// offline rule engine — swap the implementation in `aiClientProvider` and the
/// coach, the post-workout hype and the meal suggestions all follow.
abstract interface class AiClient {
  /// Human-readable name shown in Settings ("Claude Opus 5", "Offline coach").
  String get displayName;

  /// False when no API key is configured, so the UI can offer to set one up.
  bool get isConfigured;

  /// One-shot completion.
  Future<AiReply> complete(AiRequest request);

  /// Token-by-token completion. Implementations that cannot stream should
  /// simply yield the whole reply once.
  Stream<String> stream(AiRequest request);
}

/// A single call into the model: a system prompt, the running conversation and
/// the structured snapshot of the athlete's data.
class AiRequest {
  const AiRequest({
    required this.system,
    required this.messages,
    this.maxTokens = 1024,
    this.effort = AiEffort.medium,
  });

  final String system;
  final List<AiMessage> messages;
  final int maxTokens;
  final AiEffort effort;

  AiRequest copyWith({List<AiMessage>? messages, int? maxTokens, AiEffort? effort}) =>
      AiRequest(
        system: system,
        messages: messages ?? this.messages,
        maxTokens: maxTokens ?? this.maxTokens,
        effort: effort ?? this.effort,
      );
}

/// Maps to the API's `output_config.effort`. Short motivational lines are cheap
/// and fast; a full program critique deserves more.
enum AiEffort { low, medium, high }

class AiMessage {
  const AiMessage.user(this.text) : role = 'user';
  const AiMessage.assistant(this.text) : role = 'assistant';

  final String role;
  final String text;

  Map<String, dynamic> toJson() => {'role': role, 'content': text};
}

class AiReply {
  const AiReply(this.text, {this.refused = false, this.inputTokens = 0, this.outputTokens = 0});

  final String text;

  /// True when the model declined rather than answered — surface it plainly
  /// instead of retrying the same prompt.
  final bool refused;

  final int inputTokens;
  final int outputTokens;
}

class AiException implements Exception {
  const AiException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;

  bool get isRateLimited => statusCode == 429;
  bool get isAuthFailure => statusCode == 401 || statusCode == 403;

  @override
  String toString() => 'AiException($statusCode): $message';
}
