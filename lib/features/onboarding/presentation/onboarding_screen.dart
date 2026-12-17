import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../core/widgets/gd_card.dart';
import '../../../core/widgets/gd_stats.dart';
import '../../../data/models/avatar.dart';
import '../../../data/models/body_shape.dart';
import '../../../data/models/exercise.dart';
import '../../../data/models/user_profile.dart';
import '../../../data/models/workout.dart';
import '../../../data/seed/routine_seed.dart';
import '../../../services/avatar/avatar_view.dart';
import '../../../services/training/routine_adapter.dart';
import '../../auth/providers/auth_provider.dart';
import '../../body/presentation/look_editor.dart';
import '../../body/providers/body_provider.dart';
import '../../profile/providers/profile_provider.dart';
import '../../progress/providers/progress_provider.dart';
import '../../workout/presentation/gear_picker.dart';
import '../../workout/providers/workout_provider.dart';

/// Seven steps: who you are, your body, how you look, your goal, your gear,
/// your plan, and the avatar all of that drew.
///
/// Each step collects the minimum needed to make the next screen useful — by
/// the end the app has calorie targets, a training split and a figure to show.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _page = PageController();
  int _index = 0;

  final _name = TextEditingController();
  Sex _sex = Sex.male;
  int _age = 24;
  double _height = 175;
  double _weight = 72;
  FatMode _fatMode = FatMode.estimate;
  double? _waist;
  double? _fatPicked;
  double _fatKnown = 18;
  bool _useFace = false;

  /// Skin, hair and face, edited on the look step. Only those fields are used.
  UserProfile _look = UserProfile(
    id: 'look',
    name: '',
    sex: Sex.male,
    age: 24,
    heightCm: 175,
    weightKg: 72,
    goal: FitnessGoal.buildMuscle,
    activity: ActivityLevel.moderate,
  );
  FitnessGoal _goal = FitnessGoal.buildMuscle;
  ActivityLevel _activity = ActivityLevel.moderate;
  String _pack = 'Push / Pull / Legs';
  bool _saving = false;

  Set<Gear> _gear = {Gear.gym};

  static const _steps = 7;

  @override
  void initState() {
    super.initState();
    // Prefill from the signed-in account so a Google user does not retype the
    // name Google already told us.
    final account = ref.read(authProvider);
    if (account != null && !account.isGuest) _name.text = account.name;
  }

  @override
  void dispose() {
    _page.dispose();
    _name.dispose();
    super.dispose();
  }

  /// Body fat as the person gave it, or null to let the profile estimate it.
  double? get _bodyFat => switch (_fatMode) {
    FatMode.estimate =>
      _waist == null ? null : relativeFatMass(sex: _sex, heightCm: _height, waistCm: _waist!),
    FatMode.look => _fatPicked,
    FatMode.know => _fatKnown,
  };

  bool get _canAdvance => switch (_index) {
    0 => _name.text.trim().length >= 2,
    _ => true,
  };

  void _next() {
    if (_index == _steps - 1) {
      _finish();
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _index++);
    _page.animateToPage(
      _index,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
  }

  void _back() {
    if (_index == 0) return;
    setState(() => _index--);
    _page.animateToPage(
      _index,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  /// Builds the profile, seeds routines and the first weigh-in, and asks for
  /// notification permission at the one moment the user understands why.
  Future<void> _finish() async {
    setState(() => _saving = true);

    await ref
        .read(profileProvider.notifier)
        .create(
          name: _name.text,
          sex: _sex,
          age: _age,
          heightCm: _height,
          weightKg: _weight,
          bodyFatPct: _bodyFat,
          goal: _goal,
          activity: _activity,
          gear: _gear,
        );

    // Give each seeded routine a fresh id so editing one never mutates a template,
    // and swap out anything that needs gear they don't have.
    final templates = RoutineSeed.packs[_pack] ?? RoutineSeed.pushPullLegs;
    await ref.read(routinesProvider.notifier).addAll([
      for (final r in templates)
        Routine(
          id: const Uuid().v4(),
          name: r.name,
          exercises: RoutineAdapter.adapt(r.exercises, _gear).exercises,
          weekdays: r.weekdays,
          accentIndex: r.accentIndex,
          note: r.note,
        ),
    ]);

    final look = _look;
    await ref
        .read(profileProvider.notifier)
        .update(
          (p) => p.copyWith(
            skinTone: look.skinTone,
            skinColor: look.skinColor,
            hairStyle: look.hairStyle,
            avatarSeed: look.avatarSeed,
            hairColor: look.hairColor,
            facialHair: look.facialHair,
            glasses: look.glasses,
            dpId: _useFace && ref.read(facePhotoProvider) != null ? faceDpId : '',
          ),
        );

    await ref
        .read(bodyLogsProvider.notifier)
        .record(weightKg: _weight, bodyFatPct: _bodyFat, waistCm: _waist, note: 'Starting point');

    // Keep the account label in step if they renamed themselves here.
    await ref.read(authProvider.notifier).rename(_name.text);

    await ref.read(notificationServiceProvider).requestPermission();
    await ref.read(profileProvider.notifier).finishOnboarding();

    if (!mounted) return;
    context.go(Routes.home);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.lg, Gap.xl, Gap.sm),
              child: Row(
                children: [
                  if (_index > 0)
                    GdIconButton(icon: Icons.arrow_back_rounded, onPressed: _back)
                  else
                    const SizedBox(width: 40),
                  Gap.w16,
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: (_index + 1) / _steps,
                        minHeight: 5,
                        backgroundColor: AppColors.stroke,
                        color: AppColors.lime,
                      ),
                    ),
                  ),
                  Gap.w16,
                  SizedBox(
                    width: 40,
                    child: Text(
                      '${_index + 1}/$_steps',
                      style: AppType.label(),
                      textAlign: TextAlign.end,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _page,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _NameStep(
                    controller: _name,
                    sex: _sex,
                    onSex: (s) => setState(() => _sex = s),
                    onChanged: () => setState(() {}),
                  ),
                  _BodyStep(
                    draft: _draft,
                    fatMode: _fatMode,
                    waist: _waist,
                    fatPicked: _fatPicked,
                    fatKnown: _fatKnown,
                    onAge: (v) => setState(() => _age = v.round()),
                    onHeight: (v) => setState(() => _height = v),
                    onWeight: (v) => setState(() => _weight = v),
                    onFatMode: (m) => setState(() => _fatMode = m),
                    onWaist: (v) => setState(() => _waist = v),
                    onFatPicked: (v) => setState(() => _fatPicked = v),
                    onFatKnown: (v) => setState(() => _fatKnown = v),
                  ),
                  _LookStep(
                    draft: _draft,
                    look: _look,
                    useFace: _useFace,
                    onLook: (l) => setState(() => _look = l),
                    onUseFace: (v) => setState(() => _useFace = v),
                  ),
                  _GoalStep(
                    goal: _goal,
                    activity: _activity,
                    onGoal: (g) => setState(() => _goal = g),
                    onActivity: (a) => setState(() => _activity = a),
                  ),
                  _StepScaffold(
                    title: 'What do you\nhave?',
                    subtitle: 'Your plan and exercise library adapt to it. Change it any time.',
                    children: [
                      GearChoices(gear: _gear, onChanged: (g) => setState(() => _gear = g)),
                    ],
                  ),
                  _PlanStep(gear: _gear, pack: _pack, onPack: (p) => setState(() => _pack = p)),
                  _AvatarStep(profile: _draft),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(Gap.xl),
              child: GdButton(
                label: _index == _steps - 1 ? 'Start training' : 'Continue',
                icon: _index == _steps - 1 ? Icons.bolt_rounded : Icons.arrow_forward_rounded,
                expanded: true,
                loading: _saving,
                onPressed: _canAdvance ? _next : null,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Live preview profile — lets the last step show real targets before save.
  UserProfile get _draft => UserProfile(
    id: 'draft',
    name: _name.text.trim().isEmpty ? 'Athlete' : _name.text.trim(),
    sex: _sex,
    age: _age,
    heightCm: _height,
    weightKg: _weight,
    bodyFatPct: _bodyFat,
    goal: _goal,
    activity: _activity,
    skinTone: _look.skinTone,
    skinColor: _look.skinColor,
    hairStyle: _look.hairStyle,
    avatarSeed: _look.avatarSeed,
    hairColor: _look.hairColor,
    facialHair: _look.facialHair,
    glasses: _look.glasses,
  );
}

// ------------------------------------------------------------------ steps

class _StepScaffold extends StatelessWidget {
  const _StepScaffold({required this.title, required this.subtitle, required this.children});

  final String title;
  final String subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.xl, Gap.xl, Gap.xl),
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.displaySmall,
        ).animate().fadeIn(duration: 350.ms).slideY(begin: 0.15, end: 0),
        Gap.h8,
        Text(
          subtitle,
          style: Theme.of(context).textTheme.bodyMedium,
        ).animate(delay: 80.ms).fadeIn(duration: 350.ms),
        Gap.h32,
        ...children,
      ],
    );
  }
}

class _NameStep extends StatelessWidget {
  const _NameStep({
    required this.controller,
    required this.sex,
    required this.onSex,
    required this.onChanged,
  });

  final TextEditingController controller;
  final Sex sex;
  final ValueChanged<Sex> onSex;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return _StepScaffold(
      title: 'What should we\ncall you?',
      subtitle: 'Your coach will use this. Nothing leaves your phone.',
      children: [
        TextField(
          controller: controller,
          onChanged: (_) => onChanged(),
          textCapitalization: TextCapitalization.words,
          style: AppType.display(20, w: FontWeight.w700, c: AppColors.textHi),
          decoration: const InputDecoration(hintText: 'Your name'),
        ),
        Gap.h32,
        Text('Sex, for calorie maths', style: AppType.label()),
        Gap.h12,
        Row(
          children: [
            for (final s in Sex.values) ...[
              Expanded(
                child: _ChoicePill(
                  label: switch (s) {
                    Sex.male => 'Male',
                    Sex.female => 'Female',
                    Sex.other => 'Other',
                  },
                  selected: sex == s,
                  onTap: () => onSex(s),
                ),
              ),
              if (s != Sex.other) Gap.w8,
            ],
          ],
        ),
      ],
    );
  }
}

enum FatMode { estimate, look, know }

class _BodyStep extends StatelessWidget {
  const _BodyStep({
    required this.draft,
    required this.fatMode,
    required this.waist,
    required this.fatPicked,
    required this.fatKnown,
    required this.onAge,
    required this.onHeight,
    required this.onWeight,
    required this.onFatMode,
    required this.onWaist,
    required this.onFatPicked,
    required this.onFatKnown,
  });

  final UserProfile draft;
  final FatMode fatMode;
  final double? waist;
  final double? fatPicked;
  final double fatKnown;
  final ValueChanged<double> onAge;
  final ValueChanged<double> onHeight;
  final ValueChanged<double> onWeight;
  final ValueChanged<FatMode> onFatMode;
  final ValueChanged<double?> onWaist;
  final ValueChanged<double?> onFatPicked;
  final ValueChanged<double> onFatKnown;

  @override
  Widget build(BuildContext context) {
    final spec = AvatarSpec.fromProfile(draft, waistCm: waist);
    final fat = draft.estimatedBodyFat;
    final how = switch (fatMode) {
      FatMode.estimate when waist != null => 'from your waist',
      FatMode.estimate => 'estimated from BMI',
      FatMode.look => fatPicked == null ? 'estimated from BMI' : 'picked by look',
      FatMode.know => 'measured',
    };

    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.lg, Gap.xl, Gap.xl),
      children: [
        Text('Your numbers', style: Theme.of(context).textTheme.displaySmall),
        Gap.h8,
        Text(
          'They set your calorie targets and draw your avatar. Tap a number to type it.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        Gap.h24,

        // The figure answers every change, so the numbers are easy to check.
        GdCard(
          padding: const EdgeInsets.fromLTRB(Gap.md, Gap.md, Gap.lg, Gap.md),
          child: Row(
            children: [
              SizedBox(
                width: 110,
                height: 200,
                child: AvatarView(spec: spec, size: 200, aspect: 0.55, animated: false),
              ),
              Gap.w12,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('BMI', style: AppType.body(12.5, c: AppColors.textMid)),
                    Text(Fmt.dec1(draft.bmi), style: AppType.metric(26)),
                    Text(
                      draft.bmiBand,
                      style: AppType.body(
                        12.5,
                        w: FontWeight.w700,
                        c: draft.bmiBand == 'Healthy' ? AppColors.limeInk : AppColors.pinkInk,
                      ),
                    ),
                    Gap.h12,
                    Text('Body fat', style: AppType.body(12.5, c: AppColors.textMid)),
                    Text('${Fmt.dec1(fat)}%', style: AppType.metric(26)),
                    Text(how, style: AppType.body(12.5, c: AppColors.textMid)),
                  ],
                ),
              ),
            ],
          ),
        ),
        Gap.h24,

        NumberRow(
          label: 'Age',
          value: draft.age.toDouble(),
          min: 14,
          max: 90,
          step: 1,
          unit: 'years',
          onChanged: onAge,
        ),
        NumberRow(
          label: 'Height',
          value: draft.heightCm,
          min: 120,
          max: 225,
          step: 1,
          unit: 'cm',
          onChanged: onHeight,
        ),
        NumberRow(
          label: 'Weight',
          value: draft.weightKg,
          min: 30,
          max: 250,
          step: 0.5,
          decimals: 1,
          unit: 'kg',
          onChanged: onWeight,
        ),
        Gap.h8,

        Text('Body fat', style: AppType.label()),
        Gap.h12,
        Row(
          children: [
            for (final m in FatMode.values) ...[
              Expanded(
                child: _ChoicePill(
                  label: switch (m) {
                    FatMode.estimate => 'Estimate',
                    FatMode.look => 'By look',
                    FatMode.know => 'I know it',
                  },
                  selected: fatMode == m,
                  onTap: () => onFatMode(m),
                ),
              ),
              if (m != FatMode.know) Gap.w8,
            ],
          ],
        ),
        Gap.h16,
        switch (fatMode) {
          FatMode.estimate => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (waist == null)
                GdCard(
                  onTap: () => onWaist(
                    BodyShape.estimate(
                      sex: draft.sex,
                      heightCm: draft.heightCm,
                      weightKg: draft.weightKg,
                      bodyFatPct: fat.toDouble(),
                    ).waist.roundToDouble(),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.straighten_rounded, color: AppColors.limeInk),
                      Gap.w12,
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Add your waist for a closer number',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Measure round your belly button, relaxed. Without it '
                              'we go by BMI, age and sex, which can be several points out.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                )
              else ...[
                NumberRow(
                  label: 'Waist at the navel',
                  value: waist!,
                  min: 50,
                  max: 180,
                  step: 1,
                  unit: 'cm',
                  onChanged: onWaist,
                ),
                Text(
                  'Body fat from height and waist (the Relative Fat Mass formula). '
                  'Usually within a few points of a scan.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                TextButton(onPressed: () => onWaist(null), child: const Text('Skip the waist')),
              ],
            ],
          ),
          FatMode.look => _FatByLook(draft: draft, picked: fatPicked, onPick: onFatPicked),
          FatMode.know => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              NumberRow(
                label: 'Body fat',
                value: fatKnown,
                min: 3,
                max: 60,
                step: 0.5,
                decimals: 1,
                unit: '%',
                onChanged: onFatKnown,
              ),
              Text(
                'From a smart scale, callipers or a DEXA scan.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        },
      ],
    );
  }
}

/// Six figures at your height and weight, from lean to soft. Most people can
/// say which one looks like them far better than they can guess a number.
class _FatByLook extends StatelessWidget {
  const _FatByLook({required this.draft, required this.picked, required this.onPick});

  final UserProfile draft;
  final double? picked;
  final ValueChanged<double?> onPick;

  @override
  Widget build(BuildContext context) {
    final start = switch (draft.sex) {
      Sex.male => 8.0,
      Sex.female => 16.0,
      Sex.other => 12.0,
    };
    final levels = [for (var i = 0; i < 6; i++) start + i * 6];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Which looks most like you? Same height and weight, different body fat.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        Gap.h12,
        SizedBox(
          height: 196,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: levels.length,
            separatorBuilder: (_, _) => Gap.w8,
            itemBuilder: (context, i) {
              final v = levels[i];
              final on = picked == v;
              return GestureDetector(
                onTap: () => onPick(on ? null : v),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 92,
                  padding: const EdgeInsets.symmetric(vertical: Gap.sm),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: Radii.rMd,
                    border: Border.all(
                      color: on ? AppColors.lime : AppColors.stroke,
                      width: on ? 2.5 : 1,
                    ),
                  ),
                  child: Column(
                    children: [
                      Expanded(
                        child: AvatarView(
                          spec: AvatarSpec.fromProfile(draft.copyWith(bodyFatPct: v)),
                          size: 150,
                          aspect: 0.58,
                          animated: false,
                        ),
                      ),
                      Gap.h4,
                      Text(
                        'about ${v.round()}%',
                        style: AppType.body(
                          12.5,
                          w: FontWeight.w700,
                          c: on ? AppColors.limeInk : AppColors.textMid,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _LookStep extends StatelessWidget {
  const _LookStep({
    required this.draft,
    required this.look,
    required this.useFace,
    required this.onLook,
    required this.onUseFace,
  });

  final UserProfile draft;
  final UserProfile look;
  final bool useFace;
  final ValueChanged<UserProfile> onLook;
  final ValueChanged<bool> onUseFace;

  @override
  Widget build(BuildContext context) {
    final spec = AvatarSpec.fromProfile(draft);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.lg, Gap.xl, Gap.md),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('How you look', style: Theme.of(context).textTheme.displaySmall),
                    Gap.h8,
                    Text(
                      'Your avatar changes as you pick. A selfie gets the colours exact.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              Gap.w12,
              AvatarHead(spec: spec, size: 104),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.sm, Gap.xl, Gap.xl),
            children: [
              LookEditor(look: look, onChanged: onLook, useFace: useFace, onUseFace: onUseFace),
            ],
          ),
        ),
      ],
    );
  }
}

class _GoalStep extends StatelessWidget {
  const _GoalStep({
    required this.goal,
    required this.activity,
    required this.onGoal,
    required this.onActivity,
  });

  final FitnessGoal goal;
  final ActivityLevel activity;
  final ValueChanged<FitnessGoal> onGoal;
  final ValueChanged<ActivityLevel> onActivity;

  @override
  Widget build(BuildContext context) {
    return _StepScaffold(
      title: 'What are you\nchasing?',
      subtitle: 'This sets your calorie delta and protein target.',
      children: [
        for (final g in FitnessGoal.values) ...[
          _ChoiceCard(
            title: g.label,
            subtitle: switch (g) {
              FitnessGoal.loseFat => 'Moderate deficit, protein kept high',
              FitnessGoal.buildMuscle => 'Small surplus, progressive overload',
              FitnessGoal.getStronger => 'Slight surplus, heavy low-rep work',
              FitnessGoal.stayHealthy => 'Maintenance, balanced training',
            },
            icon: switch (g) {
              FitnessGoal.loseFat => Icons.local_fire_department_rounded,
              FitnessGoal.buildMuscle => Icons.fitness_center_rounded,
              FitnessGoal.getStronger => Icons.trending_up_rounded,
              FitnessGoal.stayHealthy => Icons.favorite_rounded,
            },
            selected: goal == g,
            onTap: () => onGoal(g),
          ),
          Gap.h12,
        ],
        Gap.h16,
        Text('Day-to-day activity', style: AppType.label()),
        Gap.h12,
        Wrap(
          spacing: Gap.sm,
          runSpacing: Gap.sm,
          children: [
            for (final a in ActivityLevel.values)
              _ChoicePill(
                label: a.label,
                selected: activity == a,
                onTap: () => onActivity(a),
                expand: false,
              ),
          ],
        ),
      ],
    );
  }
}

class _PlanStep extends StatelessWidget {
  const _PlanStep({required this.gear, required this.pack, required this.onPack});

  final Set<Gear> gear;
  final String pack;
  final ValueChanged<String> onPack;

  @override
  Widget build(BuildContext context) {
    return _StepScaffold(
      title: 'Pick a starting\nplan',
      subtitle: gear.hasGym
          ? 'Every routine is editable. Nothing here is locked in.'
          : 'Moves are swapped to fit your gear: ${gear.summary}. Every routine is editable.',
      children: [
        for (final entry in RoutineSeed.packs.entries) ...[
          _ChoiceCard(
            title: entry.key,
            subtitle:
                '${entry.value.length} routines, '
                '${entry.value.fold(0, (s, r) => s + r.weekdays.length)} days/week',
            icon: Icons.calendar_month_rounded,
            selected: pack == entry.key,
            onTap: () => onPack(entry.key),
            trailing: Text(
              entry.value.map((r) => r.name).join(', '),
              style: AppType.body(11.5, c: AppColors.textLow),
            ),
          ),
          Gap.h12,
        ],
      ],
    );
  }
}

class _AvatarStep extends StatelessWidget {
  const _AvatarStep({required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final spec = AvatarSpec.fromProfile(profile);
    return _StepScaffold(
      title: 'Meet your\navatar',
      subtitle: 'It is built from your real measurements. Train and it changes.',
      children: [
        Center(
          child: AvatarView(spec: spec, size: 340, aspect: 0.52)
              .animate()
              .fadeIn(duration: 600.ms)
              .scale(begin: const Offset(0.85, 0.85), curve: Curves.easeOutBack),
        ),
        Gap.h24,
        Row(
          children: [
            Expanded(
              child: GdStatTile(
                label: 'BMI',
                value: Fmt.dec1(profile.bmi),
                delta: profile.bmiBand,
                accent: AppColors.lime,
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
        Gap.h12,
        Row(
          children: [
            Expanded(
              child: GdStatTile(
                label: 'Daily calories',
                value: Fmt.int0(profile.calorieTarget),
                unit: 'kcal',
                accent: AppColors.pink,
                dense: true,
              ),
            ),
            Gap.w12,
            Expanded(
              child: GdStatTile(
                label: 'Protein',
                value: '${profile.proteinTargetG}',
                unit: 'g',
                accent: AppColors.protein,
                dense: true,
              ),
            ),
          ],
        ),
        Gap.h16,
        GdCard(
          child: Row(
            children: [
              Icon(Icons.notifications_active_rounded, color: AppColors.limeInk),
              Gap.w12,
              Expanded(
                child: Text(
                  'We\'ll ask for notification permission next. That is how the '
                  'reminders and daily motivation reach you.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------ small parts

/// A number with a minus, a plus and a slider. Tap the number to type it.
class NumberRow extends StatelessWidget {
  const NumberRow({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.step,
    required this.unit,
    required this.onChanged,
    this.decimals = 0,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final double step;
  final String unit;
  final int decimals;
  final ValueChanged<double> onChanged;

  String get _shown => value.toStringAsFixed(decimals);

  void _set(double v) =>
      onChanged(((v.clamp(min, max) / step).round() * step).clamp(min, max).toDouble());

  Future<void> _type(BuildContext context) async {
    // Selected, so typing replaces the number instead of adding to it.
    final field = TextEditingController(text: _shown)
      ..selection = TextSelection(baseOffset: 0, extentOffset: _shown.length);
    final typed = await showDialog<double>(
      context: context,
      builder: (context) {
        void done() {
          final v = double.tryParse(field.text.replaceAll(',', '.').trim());
          if (v != null && v >= min && v <= max) Navigator.pop(context, v);
        }

        return AlertDialog(
          title: Text(label),
          content: TextField(
            controller: field,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => done(),
            decoration: InputDecoration(
              suffixText: unit,
              helperText: 'Between ${min.round()} and ${max.round()}',
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            TextButton(onPressed: done, child: const Text('Set')),
          ],
        );
      },
    );
    field.dispose();
    if (typed != null) onChanged(typed);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: AppType.label())),
              GdIconButton(
                icon: Icons.remove_rounded,
                tooltip: 'Less',
                size: 36,
                onPressed: value <= min ? null : () => _set(value - step),
              ),
              Semantics(
                button: true,
                label: '$label $_shown $unit. Tap to type',
                child: InkWell(
                  borderRadius: Radii.rSm,
                  onTap: () => _type(context),
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 96),
                    padding: const EdgeInsets.symmetric(horizontal: Gap.sm, vertical: Gap.xs),
                    alignment: Alignment.center,
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: _shown,
                            style: AppType.metric(22, c: AppColors.limeInk),
                          ),
                          TextSpan(
                            text: ' $unit',
                            style: AppType.body(12.5, w: FontWeight.w600, c: AppColors.textMid),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              GdIconButton(
                icon: Icons.add_rounded,
                tooltip: 'More',
                size: 36,
                onPressed: value >= max ? null : () => _set(value + step),
              ),
            ],
          ),
          Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            divisions: ((max - min) / step).round(),
            onChanged: _set,
          ),
        ],
      ),
    );
  }
}

class _ChoicePill extends StatelessWidget {
  const _ChoicePill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.expand = true,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.md),
        alignment: expand ? Alignment.center : null,
        decoration: BoxDecoration(
          color: selected ? AppColors.lime : AppColors.surfaceHi,
          borderRadius: Radii.rMd,
        ),
        child: Text(
          label,
          style: AppType.body(
            13.5,
            w: FontWeight.w600,
            c: selected ? AppColors.onAccent : AppColors.textMid,
          ),
        ),
      ),
    );
  }
}

class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
    this.trailing,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return GdCard(
      onTap: onTap,
      selected: selected,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: selected ? AppColors.lime : AppColors.surfaceHi,
              borderRadius: Radii.rMd,
            ),
            child: Icon(icon, color: selected ? AppColors.onAccent : AppColors.textMid, size: 22),
          ),
          Gap.w16,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
                if (trailing != null) ...[Gap.h4, trailing!],
              ],
            ),
          ),
          AnimatedScale(
            duration: const Duration(milliseconds: 200),
            scale: selected ? 1 : 0,
            child: Icon(Icons.check_circle_rounded, color: AppColors.limeInk),
          ),
        ],
      ),
    );
  }
}
