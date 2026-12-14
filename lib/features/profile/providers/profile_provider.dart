import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/providers/app_providers.dart';
import '../../../data/models/avatar.dart';
import '../../../data/models/exercise.dart';
import '../../../data/models/settings.dart';
import '../../../data/models/user_profile.dart';
import '../../../data/repositories/profile_repository.dart';
import '../../progress/providers/progress_provider.dart';
import '../../workout/providers/workout_provider.dart';

/// The athlete. Null until onboarding completes — the router uses that to
/// decide whether to show onboarding or the shell.
class ProfileNotifier extends StateNotifier<UserProfile?> {
  ProfileNotifier(this._repo) : super(_repo.load());

  final ProfileRepository _repo;

  Future<void> create({
    required String name,
    required Sex sex,
    required int age,
    required double heightCm,
    required double weightKg,
    required FitnessGoal goal,
    required ActivityLevel activity,
    double? bodyFatPct,
    double? targetWeightKg,
    int weeklyWorkoutTarget = 4,
    Set<Gear> gear = const {Gear.gym},
  }) async {
    final profile = UserProfile(
      id: const Uuid().v4(),
      name: name.trim(),
      sex: sex,
      age: age,
      heightCm: heightCm,
      weightKg: weightKg,
      bodyFatPct: bodyFatPct,
      targetWeightKg: targetWeightKg,
      goal: goal,
      activity: activity,
      createdAt: DateTime.now(),
      weeklyWorkoutTarget: weeklyWorkoutTarget,
      gear: gear,
    );
    await _repo.save(profile);
    state = profile;
  }

  Future<void> update(UserProfile Function(UserProfile) mutate) async {
    final current = state;
    if (current == null) return;
    final next = mutate(current);
    await _repo.save(next);
    state = next;
  }

  Future<void> finishOnboarding() => _repo.markOnboarded();

  bool get isOnboarded => _repo.isOnboarded && state != null;

  Future<void> reset() async {
    await _repo.resetEverything();
    state = null;
  }
}

final profileProvider =
    StateNotifierProvider<ProfileNotifier, UserProfile?>(
  (ref) => ProfileNotifier(ref.watch(profileRepositoryProvider)),
);

/// Equipment the athlete has. A full gym until they say otherwise.
final gearProvider = Provider<Set<Gear>>(
  (ref) => ref.watch(profileProvider.select((p) => p?.gear)) ?? const {Gear.gym},
);

/// Convenience for the many screens that only run once a profile exists.
final requireProfileProvider = Provider<UserProfile>((ref) {
  final p = ref.watch(profileProvider);
  if (p == null) throw StateError('No profile yet — guard this screen behind onboarding.');
  return p;
});

/// Light / dark / follow-system, persisted so the choice survives a restart.
class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  ThemeModeNotifier(this._repo) : super(_parse(_repo.themeMode));

  final ProfileRepository _repo;

  static ThemeMode _parse(String raw) => switch (raw) {
        'light' => ThemeMode.light,
        'system' => ThemeMode.system,
        _ => ThemeMode.dark,
      };

  Future<void> set(ThemeMode mode) async {
    await _repo.saveThemeMode(mode.name);
    state = mode;
  }

  /// Bottom-nav long-press and the profile toggle both use this.
  Future<void> toggle() =>
      set(state == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark);
}

final themeModeProvider = StateNotifierProvider<ThemeModeNotifier, ThemeMode>(
  (ref) => ThemeModeNotifier(ref.watch(profileRepositoryProvider)),
);

class ReminderNotifier extends StateNotifier<ReminderPrefs> {
  ReminderNotifier(this._repo) : super(_repo.loadReminders());

  final ProfileRepository _repo;

  Future<void> update(ReminderPrefs Function(ReminderPrefs) mutate) async {
    final next = mutate(state);
    await _repo.saveReminders(next);
    state = next;
  }
}

final reminderPrefsProvider =
    StateNotifierProvider<ReminderNotifier, ReminderPrefs>(
  (ref) => ReminderNotifier(ref.watch(profileRepositoryProvider)),
);

/// The avatar spec, derived from body composition plus training history.
///
/// Every screen that shows the figure watches this, so a weigh-in or a finished
/// workout morphs the avatar everywhere at once.
final avatarSpecProvider = Provider<AvatarSpec?>((ref) {
  final profile = ref.watch(profileProvider);
  if (profile == null) return null;

  final stats = ref.watch(lifetimeStatsProvider);
  final latest = ref.watch(latestBodyLogProvider);

  // Prefer the most recent weigh-in over the onboarding number.
  final live = latest == null
      ? profile
      : profile.copyWith(weightKg: latest.weightKg, bodyFatPct: latest.bodyFatPct);

  // Trailing week of training, so the figure responds to *this* week and not
  // only to lifetime totals.
  final recent = ref
      .watch(workoutRepositoryProvider)
      .volumeSince(ref.watch(sessionsProvider), const Duration(days: 7));

  return AvatarSpec.fromProfile(
    live,
    lifetimeVolumeKg: stats.totalVolumeKg,
    streak: stats.currentStreak,
    recentVolumeKg: recent,
  );
});
