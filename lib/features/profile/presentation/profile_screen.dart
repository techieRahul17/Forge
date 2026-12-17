import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../core/widgets/gd_card.dart';
import '../../../core/widgets/gd_stats.dart';
import '../../../data/models/account.dart';
import '../../../data/models/arena_tier.dart';
import '../../../data/models/exercise.dart';
import '../../../data/models/user_profile.dart';
import '../../../services/avatar/avatar_view.dart';
import '../../../services/avatar/athlete_portrait.dart';
import '../../activity/providers/activity_provider.dart';
import '../../arena/presentation/ladder_screen.dart';
import '../../auth/presentation/google_widgets.dart';
import '../../auth/providers/auth_provider.dart';
import '../../rewards/providers/rewards_provider.dart';
import '../../workout/presentation/gear_picker.dart';
import '../../workout/providers/workout_provider.dart';
import '../../arena/providers/arena_provider.dart';
import '../../body/presentation/look_editor.dart';
import '../../body/providers/body_provider.dart';
import '../../coach/providers/coach_provider.dart';
import '../../devices/providers/health_provider.dart';
import '../../devices/providers/heart_provider.dart';
import '../../diet/providers/diet_provider.dart';
import '../../progress/providers/progress_provider.dart';
import '../../social/providers/friends_provider.dart';
import '../../social/providers/social_provider.dart';
import '../../workout/providers/plan_provider.dart';
import '../providers/profile_provider.dart';
import '../../../core/feedback/fx.dart';

/// Who you are, how you look, and everything the app knows about your body.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);
    if (profile == null) return const Scaffold(body: SizedBox.shrink());

    final spec = ref.watch(avatarSpecProvider);
    final stats = ref.watch(lifetimeStatsProvider);
    final standing = ref.watch(ladderStandingProvider);
    final rewards = ref.watch(rewardsProvider);
    final unlocked = ref.watch(unlockedCountProvider);
    final client = ref.watch(aiClientProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.xxl),
        children: [
          // ------------------------------------------------------------ hero
          Center(
            child: Column(
              children: [
                Stack(
                  alignment: Alignment.bottomRight,
                  children: [
                    GestureDetector(
                      onTap: () => _appearanceSheet(context, ref, profile),
                      child: ForgeAvatar(spec: spec, dpId: profile.dpId, size: 168),
                    ),
                    // Affordance: without this nobody discovers the picker.
                    Positioned(
                      right: 4,
                      bottom: 4,
                      child: GdIconButton(
                        icon: Icons.palette_rounded,
                        tooltip: 'Change how you look',
                        accent: AppColors.pink,
                        filled: true,
                        size: 38,
                        onPressed: () => _appearanceSheet(context, ref, profile),
                      ),
                    ),
                  ],
                ),
                Gap.h12,
                Text(profile.name, style: AppType.display(24, w: FontWeight.w800)),
                Gap.h8,
                Wrap(
                  spacing: Gap.sm,
                  runSpacing: Gap.sm,
                  alignment: WrapAlignment.center,
                  children: [
                    _Chip(
                      icon: standing.arena.icon,
                      label: standing.arena.label,
                      color: standing.arena.accent,
                    ),
                    _Chip(
                      icon: Icons.emoji_events_rounded,
                      label: '${standing.trophies} trophies',
                      color: AppColors.lime,
                    ),
                    if (profile.favouriteMuscle != null)
                      _Chip(
                        icon: Icons.favorite_rounded,
                        label: profile.favouriteMuscle!.label,
                        color: AppColors.pink,
                      ),
                  ],
                ),
              ],
            ),
          ),
          Gap.h24,

          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: GdStatTile(
                    label: 'Sessions',
                    value: '${stats.totalWorkouts}',
                    accent: AppColors.lime,
                    dense: true,
                  ),
                ),
                Gap.w12,
                Expanded(
                  child: GdStatTile(
                    label: 'Streak',
                    value: '${stats.currentStreak}',
                    unit: 'd',
                    delta: 'best ${stats.longestStreak}',
                    accent: AppColors.pink,
                    dense: true,
                  ),
                ),
                Gap.w12,
                Expanded(
                  child: GdStatTile(
                    label: 'Lifted',
                    value: Fmt.compact(stats.totalVolumeKg),
                    unit: 'kg',
                    accent: AppColors.lime,
                    dense: true,
                  ),
                ),
              ],
            ),
          ),
          Gap.h24,

          // ----------------------------------------------------------- account
          const GdSectionHeader(title: 'Account'),
          const _AccountCard(),
          Gap.h24,

          // ------------------------------------------------------- progression
          const GdSectionHeader(title: 'Rank and rewards'),
          ArenaBanner(standing: standing, onTap: () => context.push(Routes.ladder)),
          Gap.h8,
          _Tile(
            icon: Icons.workspace_premium_rounded,
            color: AppColors.lime,
            title: 'Badges & cheats',
            subtitle:
                '$unlocked badges earned, '
                '${rewards.meals} cheat meals, ${rewards.days} cheat days banked',
            onTap: () => context.push(Routes.rewards),
          ),
          Gap.h8,
          _Tile(
            icon: Icons.calendar_month_rounded,
            color: AppColors.lime,
            title: 'My week',
            subtitle: 'Set which routine runs on which day',
            onTap: () => context.push(Routes.weekPlanner),
          ),
          Gap.h8,
          _Tile(
            icon: Icons.fitness_center_rounded,
            color: AppColors.lime,
            title: 'My equipment',
            subtitle: profile.gear.summary,
            onTap: () => showGearSheet(context),
          ),
          Gap.h24,

          // -------------------------------------------------------------- body
          GdSectionHeader(
            title: 'Body',
            action: 'Edit',
            onAction: () => _bodySheet(context, ref, profile),
          ),
          Row(
            children: [
              Expanded(
                child: GdStatTile(
                  label: 'Weight',
                  value: Fmt.dec1(profile.weightKg),
                  unit: 'kg',
                  accent: AppColors.lime,
                  dense: true,
                ),
              ),
              Gap.w12,
              Expanded(
                child: GdStatTile(
                  label: 'Height',
                  value: '${profile.heightCm.round()}',
                  unit: 'cm',
                  accent: AppColors.lime,
                  dense: true,
                ),
              ),
            ],
          ),
          Gap.h12,
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: GdStatTile(
                    label: 'BMI',
                    value: Fmt.dec1(profile.bmi),
                    delta: profile.bmiBand,
                    accent: AppColors.pink,
                    dense: true,
                  ),
                ),
                Gap.w12,
                Expanded(
                  child: GdStatTile(
                    label: 'Body fat',
                    value: Fmt.dec1(profile.estimatedBodyFat),
                    unit: '%',
                    accent: AppColors.pink,
                    dense: true,
                  ),
                ),
              ],
            ),
          ),
          Gap.h12,
          Row(
            children: [
              Expanded(
                child: GdStatTile(
                  label: 'Lean mass',
                  value: Fmt.dec1(profile.leanMassKg),
                  unit: 'kg',
                  accent: AppColors.lime,
                  dense: true,
                ),
              ),
              Gap.w12,
              Expanded(
                child: GdStatTile(
                  label: 'Maintenance',
                  value: Fmt.int0(profile.tdee),
                  unit: 'kcal',
                  accent: AppColors.pink,
                  dense: true,
                ),
              ),
            ],
          ),
          Gap.h24,

          // ------------------------------------------------- favourite workout
          const GdSectionHeader(
            title: 'Favourite workout',
            subtitle: 'Shown on your profile and nudged by the coach',
          ),
          GdCard(
            child: Wrap(
              spacing: Gap.sm,
              runSpacing: Gap.sm,
              children: [
                for (final g in MuscleGroup.values)
                  GdPill(
                    label: g.label,
                    selected: profile.favouriteMuscle == g,
                    accent: AppColors.pink,
                    onTap: () => ref
                        .read(profileProvider.notifier)
                        .update(
                          (p) => p.favouriteMuscle == g
                              ? p.copyWith(clearFavourites: true)
                              : p.copyWith(favouriteMuscle: g),
                        ),
                  ),
              ],
            ),
          ),
          Gap.h24,

          // ---------------------------------------------------------- targets
          const GdSectionHeader(title: 'Daily targets'),
          GdCard(
            child: Column(
              children: [
                _TargetRow(label: 'Calories', value: '${Fmt.int0(profile.calorieTarget)} kcal'),
                const Divider(height: Gap.xl),
                _TargetRow(label: 'Protein', value: '${profile.proteinTargetG} g'),
                const Divider(height: Gap.xl),
                _TargetRow(label: 'Carbs', value: '${profile.carbTargetG} g'),
                const Divider(height: Gap.xl),
                _TargetRow(label: 'Fat', value: '${profile.fatTargetG} g'),
                const Divider(height: Gap.xl),
                _TargetRow(label: 'Water', value: Fmt.water(profile.waterTargetMl)),
              ],
            ),
          ),
          Gap.h12,
          GdButton(
            label: 'Edit goal & activity',
            icon: Icons.tune_rounded,
            style: GdButtonStyle.secondary,
            expanded: true,
            onPressed: () => _editGoals(context, ref, profile),
          ),
          Gap.h24,

          // ------------------------------------------------------------ body
          _Tile(
            icon: Icons.accessibility_new_rounded,
            color: AppColors.lime,
            title: 'Your body',
            subtitle: 'Measurements, photos and how you have changed',
            onTap: () => context.push(Routes.body),
          ),
          Gap.h24,

          // -------------------------------------------------------- appearance
          const GdSectionHeader(title: 'Appearance'),
          const _ThemeSelector(),
          Gap.h8,
          _Tile(
            icon: Icons.face_retouching_natural_rounded,
            color: AppColors.pink,
            title: 'Display picture & look',
            subtitle: profile.dpId == photoDpId
                ? 'Your body photo'
                : profile.dpId == faceDpId
                ? 'Your face photo'
                : profile.dpId == bodyDpId
                ? 'Your body figure'
                : AthleteLook.byDpId(profile.dpId)?.name ?? 'Default athlete, in your colours',
            onTap: () => _appearanceSheet(context, ref, profile),
          ),
          Gap.h24,

          // ---------------------------------------------------------- settings
          const GdSectionHeader(title: 'Settings'),
          _Tile(
            icon: Icons.notifications_active_rounded,
            color: AppColors.lime,
            title: 'Reminders',
            subtitle: 'Workout times, meals, water and weigh-ins',
            onTap: () => context.push(Routes.reminders),
          ),
          Gap.h8,
          _Tile(
            icon: Icons.watch_rounded,
            color: AppColors.lime,
            title: 'Devices',
            subtitle: 'Watches, bands and heart-rate sensors',
            onTap: () => context.push(Routes.devices),
          ),
          Gap.h8,
          const _FeedbackSettings(),
          Gap.h8,
          _Tile(
            icon: Icons.sports_rounded,
            color: AppColors.pink,
            title: 'AI coach',
            subtitle: client.isConfigured
                ? client.displayName
                : 'Offline mode. Add an API key in .env for full answers',
            onTap: () => _aiInfo(context, client.displayName),
          ),
          Gap.h8,
          _Tile(
            icon: Icons.forum_rounded,
            color: AppColors.lime,
            title: 'Social',
            subtitle: 'Stories and private messages',
            onTap: () => context.push(Routes.social),
          ),
          Gap.h24,

          GdButton(
            label: 'Reset all data',
            icon: Icons.delete_forever_rounded,
            style: GdButtonStyle.danger,
            expanded: true,
            onPressed: () => _confirmReset(context, ref),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------ sheets

  void _appearanceSheet(BuildContext context, WidgetRef ref, UserProfile profile) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _AppearanceSheet(profile: profile),
    );
  }

  void _bodySheet(BuildContext context, WidgetRef ref, UserProfile profile) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _BodySheet(
        profile: profile,
        onSave: (weight, height, age, bodyFat, target) async {
          await ref
              .read(profileProvider.notifier)
              .update(
                (p) => p.copyWith(
                  weightKg: weight,
                  heightCm: height,
                  age: age,
                  bodyFatPct: bodyFat,
                  targetWeightKg: target,
                ),
              );
          if (context.mounted) Navigator.of(context).pop();
        },
      ),
    );
  }

  void _editGoals(BuildContext context, WidgetRef ref, UserProfile profile) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _GoalSheet(
        profile: profile,
        onSave: (goal, activity) async {
          await ref
              .read(profileProvider.notifier)
              .update((p) => p.copyWith(goal: goal, activity: activity));
          if (context.mounted) Navigator.of(context).pop();
        },
      ),
    );
  }

  void _aiInfo(BuildContext context, String name) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('AI coach'),
        content: Text(
          'Currently using: $name\n\n'
          'To enable full AI answers, create a .env file at the project root '
          'with ANTHROPIC_API_KEY=your-key and restart the app. '
          'Without one, the coach on your phone answers from your logs.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Got it'))],
      ),
    );
  }

  void _confirmReset(BuildContext context, WidgetRef ref) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset everything?'),
        content: const Text(
          'Your profile, routines, sessions, routes, diet logs, weigh-ins, photos, badges and '
          'banked cheats will be permanently deleted. This cannot be undone.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
            onPressed: () async {
              await ref.read(activityTrackerProvider.notifier).discard();
              await ref.read(notificationServiceProvider).cancelAll();
              await ref.read(authProvider.notifier).signOut();
              await ref.read(profileProvider.notifier).reset();
              // The store is empty now, but these still hold the old data in
              // memory and would write it back on their next save.
              for (final p in <ProviderOrFamily>[
                activePlanProvider,
                activeWorkoutProvider,
                activityTrackerProvider,
                arenaProvider,
                bodyLogsProvider,
                bodyPhotosProvider,
                chatProvider,
                coachChatProvider,
                dietDayProvider,
                friendsProvider,
                healthLinkProvider,
                heartProvider,
                reminderPrefsProvider,
                rewardsProvider,
                routinesProvider,
                sessionsProvider,
                storiesProvider,
              ]) {
                ref.invalidate(p);
              }
              if (context.mounted) context.go(Routes.signIn);
            },
            child: Text('Delete everything', style: TextStyle(color: AppColors.pinkInk)),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------- widgets

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.label, required this.color});

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Gap.md - 2, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.surfaceHi,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AppColors.ink(color)),
          Gap.w4,
          Text(
            label,
            style: AppType.body(11.5, w: FontWeight.w700, c: AppColors.ink(color)),
          ),
        ],
      ),
    );
  }
}

class _TargetRow extends StatelessWidget {
  const _TargetRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(label, style: Theme.of(context).textTheme.bodyLarge)),
        Text(
          value,
          style: AppType.body(14, w: FontWeight.w800, c: AppColors.limeInk),
        ),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.color,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tint = color ?? AppColors.lime;
    return GdCard(
      onTap: onTap,
      padding: const EdgeInsets.all(Gap.md),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: AppColors.surfaceHi, borderRadius: Radii.rSm),
            child: Icon(icon, size: 20, color: AppColors.ink(tint)),
          ),
          Gap.w12,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodySmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: AppColors.textLow),
        ],
      ),
    );
  }
}

class _ThemeSelector extends ConsumerWidget {
  const _ThemeSelector();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    const options = [
      (ThemeMode.light, 'Light', Icons.light_mode_rounded),
      (ThemeMode.dark, 'Dark', Icons.dark_mode_rounded),
      (ThemeMode.system, 'System', Icons.brightness_auto_rounded),
    ];

    return GdCard(
      padding: const EdgeInsets.all(Gap.sm),
      child: Row(
        children: [
          for (final (value, label, icon) in options)
            Expanded(
              child: GestureDetector(
                onTap: () => ref.read(themeModeProvider.notifier).set(value),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(vertical: Gap.md),
                  decoration: BoxDecoration(
                    color: mode == value ? AppColors.lime : Colors.transparent,
                    borderRadius: Radii.rSm,
                  ),
                  child: Column(
                    children: [
                      Icon(
                        icon,
                        size: 19,
                        color: mode == value ? AppColors.onAccent : AppColors.textMid,
                      ),
                      Gap.h4,
                      Text(
                        label,
                        style: AppType.body(
                          11.5,
                          w: FontWeight.w700,
                          c: mode == value ? AppColors.onAccent : AppColors.textMid,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// -------------------------------------------------------------- appearance

class _AppearanceSheet extends ConsumerWidget {
  const _AppearanceSheet({required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final spec = ref.watch(avatarSpecProvider);
    final notifier = ref.read(profileProvider.notifier);
    final live = ref.watch(profileProvider) ?? profile;
    final photo = ref.watch(latestPhotoProvider);
    final face = ref.watch(facePhotoProvider);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.82,
      maxChildSize: 0.95,
      builder: (context, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.xl, Gap.xl, Gap.xxl),
        children: [
          Center(
            child: Column(
              children: [
                ForgeAvatar(spec: spec, dpId: live.dpId, size: 132),
                Gap.h12,
                Text('How you look', style: Theme.of(context).textTheme.headlineMedium),
                Gap.h4,
                Text(
                  'Your avatar is drawn from your measurements and changes as you '
                  'train. Match its colours to a selfie, or pick them yourself.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Gap.h24,

          Text('Display picture', style: AppType.label()),
          Gap.h12,
          GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: Gap.md,
            crossAxisSpacing: Gap.md,
            childAspectRatio: 0.78,
            children: [
              _DpOption(
                selected: live.dpId == bodyDpId,
                label: 'My body',
                onTap: () => notifier.update((p) => p.copyWith(dpId: bodyDpId)),
                child: spec == null
                    ? const SizedBox.shrink()
                    : ClipOval(
                        child: OverflowBox(
                          maxWidth: 150,
                          maxHeight: 150,
                          alignment: Alignment.topCenter,
                          child: AvatarView(spec: spec, size: 150, animated: false),
                        ),
                      ),
              ),
              if (face != null)
                _DpOption(
                  selected: live.dpId == faceDpId,
                  label: 'My face',
                  onTap: () => notifier.update((p) => p.copyWith(dpId: faceDpId)),
                  child: Image.memory(face, fit: BoxFit.cover),
                ),
              if (photo != null)
                _DpOption(
                  selected: live.dpId == photoDpId,
                  label: 'My photo',
                  onTap: () => notifier.update((p) => p.copyWith(dpId: photoDpId)),
                  child: Image.memory(
                    photo,
                    fit: BoxFit.cover,
                    alignment: const Alignment(0, -0.6),
                  ),
                ),
              for (final a in athletesFor(live.sex))
                _DpOption(
                  selected:
                      live.dpId == a.dpId ||
                      (AthleteLook.byDpId(live.dpId) == null &&
                          !{bodyDpId, faceDpId, photoDpId}.contains(live.dpId) &&
                          a == AthleteLook.forSeed(0, sex: live.sex)),
                  label: a.name,
                  onTap: () => notifier.update((p) => p.copyWith(dpId: a.dpId)),
                  child: AthletePortrait(look: spec == null ? a : a.tintedFor(spec), size: 100),
                ),
            ],
          ),

          Gap.h24,
          LookEditor(
            look: live,
            onChanged: (next) => notifier.update(
              (p) => p.copyWith(
                skinTone: next.skinTone,
                skinColor: next.skinColor,
                clearSkinColor: next.skinColor == null,
                hairStyle: next.hairStyle,
                avatarSeed: next.avatarSeed,
                hairColor: next.hairColor,
                clearHairColor: next.hairColor == null,
                facialHair: next.facialHair,
                glasses: next.glasses,
              ),
            ),
            useFace: live.dpId == faceDpId,
            onUseFace: (on) => notifier.update(
              (p) => p.copyWith(dpId: on ? faceDpId : (p.dpId == faceDpId ? '' : p.dpId)),
            ),
          ),
          Gap.h24,
          GdButton(
            label: 'Done',
            icon: Icons.check_rounded,
            expanded: true,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}

class _DpOption extends StatelessWidget {
  const _DpOption({
    required this.selected,
    required this.label,
    required this.onTap,
    required this.child,
  });

  final bool selected;
  final String label;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.all(2.5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: selected ? AppColors.lime : AppColors.stroke,
                width: selected ? 2.5 : 1,
              ),
            ),
            child: ClipOval(
              child: SizedBox(
                width: 54,
                height: 54,
                child: FittedBox(fit: BoxFit.cover, child: child),
              ),
            ),
          ),
          Gap.h4,
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: AppType.body(
              9.5,
              w: FontWeight.w700,
              c: selected ? AppColors.limeInk : AppColors.textLow,
            ),
          ),
        ],
      ),
    );
  }
}

// -------------------------------------------------------------------- body

class _BodySheet extends StatefulWidget {
  const _BodySheet({required this.profile, required this.onSave});

  final UserProfile profile;
  final Future<void> Function(double weight, double height, int age, double? bf, double? target)
  onSave;

  @override
  State<_BodySheet> createState() => _BodySheetState();
}

class _BodySheetState extends State<_BodySheet> {
  late double _weight = widget.profile.weightKg;
  late double _height = widget.profile.heightCm;
  late int _age = widget.profile.age;
  late double _bodyFat = widget.profile.bodyFatPct ?? widget.profile.estimatedBodyFat;
  late bool _measuredBf = widget.profile.bodyFatPct != null;
  late double _target = widget.profile.targetWeightKg ?? widget.profile.weightKg;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: Gap.xl,
        right: Gap.xl,
        top: Gap.xl,
        bottom: MediaQuery.of(context).viewInsets.bottom + Gap.xl,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Your body', style: Theme.of(context).textTheme.headlineMedium),
            Gap.h4,
            Text(
              'These drive your calorie targets and the shape of your avatar.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            Gap.h24,

            _SliderRow(
              label: 'Weight',
              value: '${_weight.toStringAsFixed(1)} kg',
              slider: Slider(
                value: _weight.clamp(30, 200),
                min: 30,
                max: 200,
                onChanged: (v) => setState(() => _weight = v),
              ),
            ),
            _SliderRow(
              label: 'Height',
              value: '${_height.round()} cm',
              slider: Slider(
                value: _height.clamp(120, 220),
                min: 120,
                max: 220,
                onChanged: (v) => setState(() => _height = v),
              ),
            ),
            _SliderRow(
              label: 'Age',
              value: '$_age',
              slider: Slider(
                value: _age.toDouble().clamp(12, 90),
                min: 12,
                max: 90,
                onChanged: (v) => setState(() => _age = v.round()),
              ),
            ),
            _SliderRow(
              label: 'Goal weight',
              value: '${_target.toStringAsFixed(1)} kg',
              slider: Slider(
                value: _target.clamp(30, 200),
                min: 30,
                max: 200,
                onChanged: (v) => setState(() => _target = v),
              ),
            ),

            Gap.h8,
            Row(
              children: [
                Expanded(
                  child: Text(
                    'I have measured my body fat',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
                Switch(value: _measuredBf, onChanged: (v) => setState(() => _measuredBf = v)),
              ],
            ),
            if (_measuredBf)
              _SliderRow(
                label: 'Body fat',
                value: '${_bodyFat.toStringAsFixed(1)} %',
                slider: Slider(
                  value: _bodyFat.clamp(3, 60),
                  min: 3,
                  max: 60,
                  onChanged: (v) => setState(() => _bodyFat = v),
                ),
              )
            else
              Text(
                'Estimated from height, weight and age: '
                '${widget.profile.copyWith(weightKg: _weight, heightCm: _height, age: _age).estimatedBodyFat.toStringAsFixed(1)}%',
                style: Theme.of(context).textTheme.bodySmall,
              ),

            Gap.h24,
            GdButton(
              label: 'Save',
              icon: Icons.check_rounded,
              expanded: true,
              onPressed: () =>
                  widget.onSave(_weight, _height, _age, _measuredBf ? _bodyFat : null, _target),
            ),
          ],
        ),
      ),
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({required this.label, required this.value, required this.slider});

  final String label;
  final String value;
  final Widget slider;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(label, style: AppType.label()),
            const Spacer(),
            Text(
              value,
              style: AppType.body(13.5, w: FontWeight.w800, c: AppColors.limeInk),
            ),
          ],
        ),
        slider,
      ],
    );
  }
}

// ------------------------------------------------------------------- goals

class _GoalSheet extends StatefulWidget {
  const _GoalSheet({required this.profile, required this.onSave});

  final UserProfile profile;
  final Future<void> Function(FitnessGoal, ActivityLevel) onSave;

  @override
  State<_GoalSheet> createState() => _GoalSheetState();
}

class _GoalSheetState extends State<_GoalSheet> {
  late FitnessGoal _goal = widget.profile.goal;
  late ActivityLevel _activity = widget.profile.activity;

  @override
  Widget build(BuildContext context) {
    final preview = widget.profile.copyWith(goal: _goal, activity: _activity);
    return Padding(
      padding: const EdgeInsets.all(Gap.xl),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Goal & activity', style: Theme.of(context).textTheme.headlineMedium),
            Gap.h16,
            Text('Goal', style: AppType.label()),
            Gap.h8,
            Wrap(
              spacing: Gap.sm,
              runSpacing: Gap.sm,
              children: [
                for (final g in FitnessGoal.values)
                  GdPill(
                    label: g.label,
                    selected: _goal == g,
                    onTap: () => setState(() => _goal = g),
                  ),
              ],
            ),
            Gap.h24,
            Text('Activity', style: AppType.label()),
            Gap.h8,
            Wrap(
              spacing: Gap.sm,
              runSpacing: Gap.sm,
              children: [
                for (final a in ActivityLevel.values)
                  GdPill(
                    label: a.label,
                    selected: _activity == a,
                    onTap: () => setState(() => _activity = a),
                  ),
              ],
            ),
            Gap.h24,
            GdCard(
              child: Row(
                children: [
                  Expanded(
                    child: Text('New daily target', style: Theme.of(context).textTheme.bodyMedium),
                  ),
                  Text(
                    '${Fmt.int0(preview.calorieTarget)} kcal',
                    style: AppType.metric(20, c: AppColors.pinkInk),
                  ),
                ],
              ),
            ),
            Gap.h16,
            GdButton(
              label: 'Save',
              icon: Icons.check_rounded,
              expanded: true,
              onPressed: () => widget.onSave(_goal, _activity),
            ),
          ],
        ),
      ),
    );
  }
}

/// Who you are signed in as, and the way out.
class _AccountCard extends ConsumerWidget {
  const _AccountCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(authProvider);
    if (account == null) return const SizedBox.shrink();

    return GdCard(
      child: Column(
        children: [
          Row(
            children: [
              _AccountAvatar(account: account),
              Gap.w12,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(account.name, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      account.email.isNotEmpty ? account.email : 'Stored on this device only',
                      style: Theme.of(context).textTheme.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: Gap.sm, vertical: 3),
                decoration: BoxDecoration(
                  color: (account.isGuest ? AppColors.textLow : AppColors.lime).withValues(
                    alpha: 0.15,
                  ),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  account.provider.label,
                  style: AppType.body(
                    9,
                    w: FontWeight.w800,
                    c: account.isGuest ? AppColors.textMid : AppColors.limeInk,
                  ),
                ),
              ),
            ],
          ),
          if (!account.isGuest) ...[
            Gap.h16,
            GdButton(
              label: 'Sign out',
              icon: Icons.logout_rounded,
              style: GdButtonStyle.secondary,
              expanded: true,
              onPressed: () => _confirm(context, ref, account),
            ),
          ] else if (GoogleSignInButton.shows(ref)) ...[
            Gap.h16,
            Text(
              'Link Google to put your name and photo on this account. Your '
              'training stays exactly where it is.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            Gap.h12,
            GoogleSignInButton(onPressed: () => _link(context, ref)),
          ],
        ],
      ),
    );
  }

  Future<void> _link(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final account = await ref.read(authProvider.notifier).linkGoogle();
      Fx.success();
      messenger.showSnackBar(SnackBar(content: Text('Signed in as ${account.email}')));
    } on AuthException catch (e) {
      if (e.failure == AuthFailure.cancelled) return;
      Fx.error();
      messenger.showSnackBar(SnackBar(content: Text(e.failure.message)));
    }
  }

  void _confirm(BuildContext context, WidgetRef ref, ForgeAccount account) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text(
          'Your training history, routines and rewards stay on this device. '
          'Signing out only clears the account.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
          TextButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              await ref.read(authProvider.notifier).signOut();
              if (context.mounted) context.go(Routes.signIn);
            },
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
  }
}

class _AccountAvatar extends StatelessWidget {
  const _AccountAvatar({required this.account});

  final ForgeAccount account;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.surfaceHi),
      clipBehavior: Clip.antiAlias,
      child: account.hasPhoto
          ? Image.network(
              account.photoUrl,
              fit: BoxFit.cover,
              // A dead photo URL must not leave a broken-image box on the
              // profile — fall back to initials.
              errorBuilder: (_, _, _) => _Initials(account: account),
            )
          : _Initials(account: account),
    );
  }
}

class _Initials extends StatelessWidget {
  const _Initials({required this.account});

  final ForgeAccount account;

  @override
  Widget build(BuildContext context) => Center(
    child: Text(
      account.initials,
      style: AppType.display(16, w: FontWeight.w800, c: AppColors.textMid),
    ),
  );
}

/// The Vibration and Sounds switches.
class _FeedbackSettings extends ConsumerWidget {
  const _FeedbackSettings();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fx = ref.watch(fxSettingsProvider);
    final notifier = ref.read(fxSettingsProvider.notifier);
    Widget row(IconData icon, String title, String subtitle, bool on, ValueChanged<bool> set) =>
        MergeSemantics(
          child: InkWell(
            borderRadius: Radii.rMd,
            onTap: () => set(!on),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: Gap.sm),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(color: AppColors.surfaceHi, borderRadius: Radii.rSm),
                    child: Icon(icon, size: 20, color: AppColors.ink(AppColors.lime)),
                  ),
                  Gap.w12,
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 2),
                        Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
                      ],
                    ),
                  ),
                  Gap.w8,
                  Switch(value: on, onChanged: set),
                ],
              ),
            ),
          ),
        );
    return GdCard(
      padding: const EdgeInsets.symmetric(horizontal: Gap.md, vertical: Gap.xs),
      child: Column(
        children: [
          row(
            Icons.vibration_rounded,
            'Vibration',
            'A light tap on every button, stronger for sets, PRs and the end of a rest',
            fx.haptics,
            notifier.setHaptics,
          ),
          Divider(height: 1, color: AppColors.stroke),
          row(
            Icons.volume_up_rounded,
            'Sounds',
            'Short tones for sets, PRs, rest ending and logged meals. Your music keeps playing',
            fx.sounds,
            notifier.setSounds,
          ),
        ],
      ),
    );
  }
}
