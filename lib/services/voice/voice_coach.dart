import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../training/follow_engine.dart';

/// Says the follow-along cues out loud with the device's own voice.
///
/// Speech is an extra: a device without a voice, or a plugin that fails, must
/// never interrupt a workout, so every call swallows its errors.
class VoiceCoach {
  FlutterTts? _tts;
  Future<void>? _ready;
  bool muted = false;

  Future<void> _init() async {
    final tts = _tts = FlutterTts();
    await tts.setLanguage('en-US');
    await tts.setSpeechRate(kIsWeb ? 1.0 : 0.5);
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      // Talk over the athlete's music instead of stopping it.
      await tts.setIosAudioCategory(IosTextToSpeechAudioCategory.playback, [
        IosTextToSpeechAudioCategoryOptions.mixWithOthers,
        IosTextToSpeechAudioCategoryOptions.duckOthers,
      ], IosTextToSpeechAudioMode.voicePrompt);
    }
  }

  void cue(FollowCue cue) {
    final line = lineFor(cue);
    if (line != null) say(line);
  }

  Future<void> say(String line) async {
    if (muted) return;
    try {
      await (_ready ??= _init());
      // The newest cue wins: a late "three" is worse than a clipped sentence.
      await _tts!.stop();
      if (!muted) await _tts!.speak(line);
    } catch (e) {
      debugPrint('Voice cue skipped: $e');
    }
  }

  Future<void> stop() async {
    try {
      await _tts?.stop();
    } catch (_) {}
  }

  /// What to say for a cue, or null to stay quiet.
  static String? lineFor(FollowCue cue) => switch (cue) {
    StepCue(:final step, :final newExercise) => _step(step, newExercise),
    CountdownCue(:final seconds) => '$seconds',
    RepCue(:final rep, :final total, :final period) => _rep(rep, total, period),
    HalfwayCue() => 'Halfway',
    FinishedCue() => 'Workout complete. Well done.',
  };

  static String? _rep(int rep, int total, Duration period) {
    // The last rep runs straight into "Rest", so it needs no word of its own.
    if (rep == total) return null;
    final slow = period.inMilliseconds >= 1500;
    if (slow && rep == total - 1 && total > 3) return 'Last one';
    // Fast moves can't be counted aloud one by one, so call every fifth.
    return slow || rep % 5 == 0 ? '$rep' : null;
  }

  static String _step(FollowStep s, bool newExercise) {
    final name = s.exercise.name;
    final amount = s.counted ? '${s.reps} ${s.reps == 1 ? 'rep' : 'reps'}' : _time(s.holdSec);
    return switch (s.phase) {
      FollowPhase.ready => 'Get ready. $name, $amount.',
      FollowPhase.work => 'Go',
      FollowPhase.rest when s.duration.inSeconds < 15 => 'Rest',
      FollowPhase.rest =>
        'Rest. ${newExercise ? 'Next up, $name, $amount.' : 'Set ${s.setIndex + 1} is next.'}',
      FollowPhase.done => '',
    };
  }

  static String _time(int s) {
    if (s < 60) return '$s seconds';
    final m = s ~/ 60, r = s % 60;
    return '$m ${m == 1 ? 'minute' : 'minutes'}${r == 0 ? '' : ' $r'}';
  }
}

final voiceCoachProvider = Provider((ref) {
  final v = VoiceCoach();
  ref.onDispose(v.stop);
  return v;
});
