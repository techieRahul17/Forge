import 'coach_context.dart';

/// The seam every AI feature in FORGE talks through.
///
/// Nothing in the UI knows whether an answer came from a cloud model or the
/// on-device coach. Swap the implementation in `aiClientProvider` and the
/// chat, the post-workout line and the meal ideas all follow.
abstract interface class AiClient {
  /// Human-readable name shown under the coach's title.
  String get displayName;

  /// False when no API key is configured, so the UI can offer to set one up.
  bool get isConfigured;

  /// One-shot completion.
  Future<AiReply> complete(AiRequest request);

  /// Token-by-token completion. Cancelling the subscription stops the work,
  /// including the network request.
  Stream<String> stream(AiRequest request);
}

/// What the answer is for. The on-device coach answers by task; the cloud
/// model only needs the prompt.
enum AiTask { chat, celebrate, daily, meal, splitReview }

/// A single call into the model.
///
/// [system] never changes between calls of the same task, and [context] does.
/// Keeping them apart lets the cloud client cache the first and lets the
/// on-device coach read the athlete's numbers instead of parsing prose.
class AiRequest {
  const AiRequest({
    required this.system,
    required this.context,
    required this.messages,
    this.task = AiTask.chat,
    this.effort = AiEffort.medium,
    this.timeout = const Duration(seconds: 60),
  });

  final String system;
  final CoachContext context;
  final List<AiMessage> messages;
  final AiTask task;
  final AiEffort effort;

  /// Longest silence to accept before giving up.
  final Duration timeout;
}

/// Maps to the API's `output_config.effort`. One-line messages are cheap and
/// fast; a plan critique deserves more.
enum AiEffort { low, medium, high }

class AiMessage {
  const AiMessage.user(this.text) : role = 'user';
  const AiMessage.assistant(this.text) : role = 'assistant';

  final String role;
  final String text;
}

class AiReply {
  const AiReply(this.text, {this.refused = false, this.usage = const AiUsage()});

  final String text;

  /// True when the model declined rather than answered. Show it plainly
  /// instead of retrying the same prompt.
  final bool refused;

  final AiUsage usage;
}

class AiUsage {
  const AiUsage({this.input = 0, this.output = 0, this.cacheRead = 0, this.cacheWrite = 0});

  final int input;
  final int output;

  /// Tokens served from the prompt cache at a fraction of the price.
  final int cacheRead;
  final int cacheWrite;
}

enum AiFailure { noConnection, timeout, auth, rateLimited, overloaded, rejected, refused }

class AiException implements Exception {
  const AiException(this.kind, {this.detail = '', this.statusCode});

  final AiFailure kind;

  /// For logs. Never shown as is.
  final String detail;
  final int? statusCode;

  /// Plain words for the athlete.
  String get reason => switch (kind) {
    AiFailure.noConnection => 'there is no internet connection',
    AiFailure.timeout => 'Claude took too long to answer',
    AiFailure.auth => 'the API key was not accepted',
    AiFailure.rateLimited => 'the API limit was reached',
    AiFailure.overloaded => 'Claude is busy right now',
    AiFailure.rejected => 'Claude could not process the question',
    AiFailure.refused => 'Claude declined to answer',
  };

  @override
  String toString() => 'AiException(${kind.name}, $statusCode): $detail';
}
