import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/local_store.dart';
import '../providers/app_providers.dart';

/// Touch, sound and vibration feedback, the same everywhere.
///
/// One place decides how each kind of moment feels, so a finished set always
/// feels like a finished set, and the Vibration and Sounds switches in
/// Settings cover the whole app. Everyday taps only vibrate. Sounds are kept
/// for moments that matter: a set, a PR, the end of a rest, a meal logged.
///
/// Every call is fire-and-forget and never throws.
abstract final class Fx {
  static bool haptics = true;
  static bool sounds = true;

  static bool _audioReady = false;
  static final _players = <_Sound, List<AudioPlayer>>{};
  static final _next = <_Sound, int>{};

  /// Prepares the sounds. Called once at start-up; before that, and in
  /// tests, Fx only vibrates.
  static Future<void> init() async {
    try {
      // Mix with the user's music instead of pausing it. Browsers always
      // mix, and have no such setting.
      if (!kIsWeb) {
        await AudioPlayer.global.setAudioContext(
          AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build(),
        );
      }
      _audioReady = true;
      // Load the workout sounds now so the first set isn't silent or late.
      for (final s in [_Sound.set, _Sound.rest, _Sound.success]) {
        unawaited(_load(s));
      }
    } catch (e) {
      debugPrint('Sounds off: $e');
    }
  }

  // ---- Everyday touch ----

  /// A tap on a card, tab or chip.
  static void tap() => _buzz([_H.select]);

  /// A main button.
  static void press() => _buzz([_H.light]);

  /// A switch, a selection or a stepper.
  static void toggle() => _buzz([_H.select]);

  /// A long press that opened something.
  static void hold() => _buzz([_H.medium]);

  /// A page or card snapped into place while swiping.
  static void snap() => _buzz([_H.select]);

  // ---- Moments ----

  /// Something saved or logged: a meal, water, a weigh-in, a post.
  static void success() {
    _buzz([_H.light, 70, _H.medium]);
    _play(_Sound.success);
  }

  /// One set ticked off.
  static void setDone() {
    _buzz([_H.medium]);
    _play(_Sound.set);
  }

  /// A personal record.
  static void pr() {
    _buzz([_H.heavy, 110, _H.heavy, 110, _H.heavy]);
    _play(_Sound.pr);
  }

  /// Rest is over: time to lift.
  static void restDone() {
    _buzz([_H.heavy, 180, _H.heavy]);
    _play(_Sound.rest);
  }

  /// 3, 2, 1 before a move or a run.
  static void countdown() {
    _buzz([_H.light]);
    _play(_Sound.count);
  }

  /// The start of a move, a run or an interval.
  static void go() {
    _buzz([_H.heavy]);
    _play(_Sound.go);
  }

  /// Something unlocked: a skill step, a trophy, a new tier.
  static void unlock() {
    _buzz([_H.heavy, 120, _H.medium, 120, _H.heavy]);
    _play(_Sound.unlock);
  }

  /// Something removed.
  static void delete() {
    _buzz([_H.medium]);
    _play(_Sound.delete);
  }

  /// Something went wrong, or can't be done.
  static void error() {
    _buzz([_H.heavy, 90, _H.light]);
    _play(_Sound.error);
  }

  /// Plays every sound once, for the Settings preview.
  static void preview() => success();

  // ---- Internals ----

  /// Steps are haptics, with ints as pauses in milliseconds between them.
  static void _buzz(List<Object> steps) {
    if (!haptics) return;
    unawaited(() async {
      try {
        for (final s in steps) {
          if (s is int) {
            await Future<void>.delayed(Duration(milliseconds: s));
          } else {
            await switch (s as _H) {
              _H.select => HapticFeedback.selectionClick(),
              _H.light => HapticFeedback.lightImpact(),
              _H.medium => HapticFeedback.mediumImpact(),
              _H.heavy => HapticFeedback.heavyImpact(),
            };
          }
        }
      } catch (_) {}
    }());
  }

  static Future<List<AudioPlayer>> _load(_Sound s) async {
    final ready = _players[s];
    if (ready != null) return ready;
    // Two players per sound, so quick repeats overlap instead of cutting off.
    final list = <AudioPlayer>[];
    for (var i = 0; i < 2; i++) {
      final p = AudioPlayer();
      await p.setReleaseMode(ReleaseMode.stop);
      if (!kIsWeb) await p.setPlayerMode(PlayerMode.lowLatency);
      await p.setVolume(s.volume);
      await p.setSource(AssetSource('sounds/${s.name}.wav'));
      list.add(p);
    }
    return _players[s] = list;
  }

  static void _play(_Sound s) {
    if (!sounds || !_audioReady) return;
    unawaited(() async {
      try {
        final list = await _load(s);
        final i = _next[s] ?? 0;
        _next[s] = (i + 1) % list.length;
        final p = list[i];
        await p.stop();
        await p.resume();
      } catch (e) {
        debugPrint('Sound ${s.name} failed: $e');
      }
    }());
  }
}

enum _H { select, light, medium, heavy }

enum _Sound {
  set(0.7),
  success(0.6),
  pr(0.8),
  rest(0.85),
  count(0.6),
  go(0.75),
  unlock(0.8),
  delete(0.5),
  error(0.55);

  const _Sound(this.volume);
  final double volume;
}

/// The two Settings switches.
class FxSettings {
  const FxSettings({this.haptics = true, this.sounds = true});

  final bool haptics;
  final bool sounds;
}

class FxSettingsNotifier extends StateNotifier<FxSettings> {
  FxSettingsNotifier(this._store)
    : super(
        FxSettings(
          haptics: _store.getBool(LocalStore.kHaptics, fallback: true),
          sounds: _store.getBool(LocalStore.kSounds, fallback: true),
        ),
      ) {
    _apply();
  }

  final LocalStore _store;

  void _apply() {
    Fx.haptics = state.haptics;
    Fx.sounds = state.sounds;
  }

  Future<void> setHaptics(bool on) async {
    state = FxSettings(haptics: on, sounds: state.sounds);
    _apply();
    if (on) Fx.toggle();
    await _store.putBool(LocalStore.kHaptics, on);
  }

  Future<void> setSounds(bool on) async {
    state = FxSettings(haptics: state.haptics, sounds: on);
    _apply();
    if (on) Fx.preview();
    await _store.putBool(LocalStore.kSounds, on);
  }
}

final fxSettingsProvider = StateNotifierProvider<FxSettingsNotifier, FxSettings>(
  (ref) => FxSettingsNotifier(ref.watch(localStoreProvider)),
);
