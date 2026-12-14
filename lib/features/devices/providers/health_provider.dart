import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/utils/calorie_math.dart';
import '../../../core/utils/date_x.dart';
import '../../../data/models/health_day.dart';
import '../../../data/models/workout.dart';
import '../../../data/repositories/local_store.dart';
import '../../../services/devices/health_store.dart';
import '../../../services/devices/heart_recorder.dart';
import '../../profile/providers/profile_provider.dart';
import '../../workout/providers/workout_provider.dart';

final healthStoreProvider = Provider<HealthStore>((ref) => PhoneHealthStore());

class HealthLink {
  const HealthLink({
    this.linked = false,
    this.busy = false,
    this.days = const [],
    this.message = '',
    this.needsInstall = false,
  });

  final bool linked;
  final bool busy;

  /// The last week, oldest first.
  final List<HealthDay> days;

  /// What went wrong, if something did.
  final String message;
  final bool needsInstall;

  bool get hasData => days.any((d) => !d.isEmpty);

  HealthLink copyWith({bool? linked, bool? busy, List<HealthDay>? days, String message = ''}) =>
      HealthLink(
        linked: linked ?? this.linked,
        busy: busy ?? this.busy,
        days: days ?? this.days,
        message: message,
      );
}

/// The connection to Apple Health or Health Connect.
class HealthNotifier extends StateNotifier<HealthLink> {
  HealthNotifier(this._ref, this._store, this._local) : super(_load(_local)) {
    if (state.linked && _store.supported) unawaited(refresh());
  }

  final Ref _ref;
  final HealthStore _store;
  final LocalStore _local;

  static HealthLink _load(LocalStore local) => HealthLink(
    linked: local.getBool(LocalStore.kHealthLinked),
    days: [for (final j in local.getList(LocalStore.kHealthDays)) HealthDay.fromJson(j)],
  );

  Future<void> connect() async {
    state = state.copyWith(busy: true);
    try {
      switch (await _store.connect()) {
        case HealthAccess.granted:
          await _local.putBool(LocalStore.kHealthLinked, true);
          state = state.copyWith(linked: true, busy: false);
          await refresh();
        case HealthAccess.denied:
          state = state.copyWith(
            busy: false,
            message: '${_store.name} did not give FORGE access. You can allow it in its settings.',
          );
        case HealthAccess.needsInstall:
          state = HealthLink(
            days: state.days,
            needsInstall: true,
            message: 'Health Connect is not on this phone yet. Install it, then connect again.',
          );
      }
    } catch (e) {
      debugPrint('Health connect failed: $e');
      state = state.copyWith(busy: false, message: 'Could not reach ${_store.name}. Try again.');
    }
  }

  Future<void> disconnect() async {
    state = const HealthLink();
    await _local.delete(LocalStore.kHealthLinked);
    await _local.delete(LocalStore.kHealthDays);
  }

  Future<void> refresh() async {
    if (!state.linked || state.busy) return;
    state = state.copyWith(busy: true);
    try {
      final days = await _store.days(7);
      if (!mounted || !state.linked) return;
      state = state.copyWith(busy: false, days: days);
      await _local.putList(LocalStore.kHealthDays, [for (final d in days) d.toJson()]);
      await _fillHeart();
    } catch (e) {
      debugPrint('Health refresh failed: $e');
      if (mounted) {
        state = state.copyWith(busy: false, message: 'Could not read ${_store.name} just now.');
      }
    }
  }

  /// A watch often syncs minutes after a workout ends, so recent sessions that
  /// had no strap are looked up again on every refresh.
  Future<void> _fillHeart() async {
    final since = DateTime.now().subtract(const Duration(days: 2));
    final waiting = [
      for (final s in _ref.read(sessionsProvider))
        if (s.isFinished && s.heart == null && s.startedAt.isAfter(since)) s,
    ];
    for (final s in waiting) {
      if (await readHeart(s)) await _ref.read(sessionsProvider.notifier).save(s);
    }
  }

  /// Adds what the watch recorded during [session]. True if it had anything.
  Future<bool> readHeart(WorkoutSession session) async {
    final profile = _ref.read(profileProvider);
    final end = session.endedAt;
    if (!state.linked || profile == null || end == null) return false;
    try {
      final recorder = HeartRecorder(profile);
      for (final p in await _store.heartRate(session.startedAt, end)) {
        recorder.add(p.bpm, p.at);
      }
      final summary = recorder.summary(_store.name);
      if (summary == null) return false;
      session.heart = summary;
      session.caloriesBurned = CalorieMath.bestForSession(session, profile);
      return true;
    } catch (e) {
      debugPrint('Watch heart rate skipped: $e');
      return false;
    }
  }

  Future<void> share(WorkoutSession session) async {
    if (!state.linked) return;
    try {
      await _store.saveWorkout(session);
    } catch (e) {
      debugPrint('Workout not shared: $e');
    }
  }

  Future<void> install() => _store.openInstall();
}

final healthLinkProvider = StateNotifierProvider<HealthNotifier, HealthLink>(
  (ref) => HealthNotifier(ref, ref.watch(healthStoreProvider), ref.watch(localStoreProvider)),
);

final todayHealthProvider = Provider<HealthDay?>((ref) {
  final today = Dates.today();
  final days = ref.watch(healthLinkProvider.select((h) => h.days));
  return days.where((d) => d.dayKey == today && !d.isEmpty).firstOrNull;
});
