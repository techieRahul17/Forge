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
import '../../../data/models/exercise.dart';
import '../../../data/models/user_profile.dart';
import '../../../data/models/workout.dart';
import '../../../data/seed/routine_seed.dart';
import '../../../services/avatar/avatar_view.dart';
import '../../../services/training/routine_adapter.dart';
import '../../auth/providers/auth_provider.dart';
import '../../profile/providers/profile_provider.dart';
import '../../progress/providers/progress_provider.dart';
import '../../workout/presentation/gear_picker.dart';
import '../../workout/providers/workout_provider.dart';

/// Six steps: who you are, your body, your goal, your gear, your plan, your
/// avatar.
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
  double? _bodyFat;
  FitnessGoal _goal = FitnessGoal.buildMuscle;
  ActivityLevel _activity = ActivityLevel.moderate;
  String _pack = 'Push / Pull / Legs';
  bool _saving = false;

  Set<Gear> _gear = {Gear.gym};

  static const _steps = 6;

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

    await ref
        .read(bodyLogsProvider.notifier)
        .record(weightKg: _weight, bodyFatPct: _bodyFat, note: 'Starting point');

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
                        color: AppColors.volt,
                      ),
                    ),
                  ),
                  Gap.w16,
                  SizedBox(
                    width: 40,
                    child: Text(
                      '${_index + 1}/$_steps',
                      style: AppType.overline(),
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
                    age: _age,
                    height: _height,
                    weight: _weight,
                    bodyFat: _bodyFat,
                    onAge: (v) => setState(() => _age = v),
                    onHeight: (v) => setState(() => _height = v),
                    onWeight: (v) => setState(() => _weight = v),
                    onBodyFat: (v) => setState(() => _bodyFat = v),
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
        Text('SEX (FOR CALORIE MATH)', style: AppType.overline()),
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

class _BodyStep extends StatelessWidget {
  const _BodyStep({
    required this.age,
    required this.height,
    required this.weight,
    required this.bodyFat,
    required this.onAge,
    required this.onHeight,
    required this.onWeight,
    required this.onBodyFat,
  });

  final int age;
  final double height;
  final double weight;
  final double? bodyFat;
  final ValueChanged<int> onAge;
  final ValueChanged<double> onHeight;
  final ValueChanged<double> onWeight;
  final ValueChanged<double?> onBodyFat;

  @override
  Widget build(BuildContext context) {
    return _StepScaffold(
      title: 'Your numbers',
      subtitle: 'These set your calorie targets and shape your avatar.',
      children: [
        _SliderRow(
          label: 'Age',
          value: age.toDouble(),
          min: 14,
          max: 80,
          display: '$age',
          onChanged: (v) => onAge(v.round()),
        ),
        Gap.h24,
        _SliderRow(
          label: 'Height',
          value: height,
          min: 130,
          max: 215,
          display: '${height.round()} cm',
          onChanged: onHeight,
        ),
        Gap.h24,
        _SliderRow(
          label: 'Weight',
          value: weight,
          min: 35,
          max: 180,
          display: Fmt.weight(weight),
          onChanged: onWeight,
        ),
        Gap.h24,
        _SliderRow(
          label: 'Body fat (optional)',
          value: bodyFat ?? 0,
          min: 0,
          max: 55,
          display: bodyFat == null ? 'Estimate it' : '${bodyFat!.round()}%',
          onChanged: (v) => onBodyFat(v < 3 ? null : v),
        ),
        Gap.h24,
        GdCard(
          accent: AppColors.aqua,
          child: Row(
            children: [
              Icon(Icons.insights_rounded, color: AppColors.aquaInk),
              Gap.w12,
              Expanded(
                child: Text(
                  'Leave body fat blank and we estimate it from your BMI, age and '
                  'sex. Measure it later for a sharper avatar.',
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
        Text('DAY-TO-DAY ACTIVITY', style: AppType.overline()),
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
                '${entry.value.length} routines · '
                '${entry.value.fold(0, (s, r) => s + r.weekdays.length)} days/week',
            icon: Icons.calendar_month_rounded,
            selected: pack == entry.key,
            onTap: () => onPack(entry.key),
            trailing: Text(
              entry.value.map((r) => r.name).join(' · '),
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
          child: AvatarView(spec: spec, size: 220)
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
                accent: AppColors.aqua,
                dense: true,
              ),
            ),
            Gap.w12,
            Expanded(
              child: GdStatTile(
                label: 'Body fat',
                value: Fmt.dec1(profile.estimatedBodyFat),
                unit: '%',
                accent: AppColors.ember,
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
                accent: AppColors.ember,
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
          accent: AppColors.volt,
          child: Row(
            children: [
              Icon(Icons.notifications_active_rounded, color: AppColors.voltInk),
              Gap.w12,
              Expanded(
                child: Text(
                  'We\'ll ask for notification permission next — that is how the '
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

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.display,
    required this.onChanged,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final String display;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(label.toUpperCase(), style: AppType.overline()),
            const Spacer(),
            Text(display, style: AppType.metric(20, c: AppColors.voltInk)),
          ],
        ),
        Slider(value: value.clamp(min, max), min: min, max: max, onChanged: onChanged),
      ],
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
          color: selected ? AppColors.volt.withValues(alpha: 0.14) : AppColors.surface,
          borderRadius: Radii.rMd,
          border: Border.all(
            color: selected ? AppColors.volt : AppColors.stroke,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Text(
          label,
          style: AppType.body(
            13.5,
            w: FontWeight.w600,
            c: selected ? AppColors.volt : AppColors.textMid,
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
      accent: selected ? AppColors.volt : null,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: (selected ? AppColors.volt : AppColors.textLow).withValues(alpha: 0.14),
              borderRadius: Radii.rMd,
            ),
            child: Icon(icon, color: selected ? AppColors.volt : AppColors.textMid, size: 22),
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
            child: Icon(Icons.check_circle_rounded, color: AppColors.voltInk),
          ),
        ],
      ),
    );
  }
}
