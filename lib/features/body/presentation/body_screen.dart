import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_x.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../core/widgets/gd_card.dart';
import '../../../core/widgets/gd_stats.dart';
import '../../../data/models/body_shape.dart';
import '../../../data/models/exercise_guide.dart';
import '../../../services/avatar/avatar_view.dart';
import '../../profile/providers/profile_provider.dart';
import '../../progress/providers/progress_provider.dart';
import '../providers/body_provider.dart';
import '../../../core/feedback/fx.dart';

/// The person's own body: drawn from their numbers, through time.
class BodyScreen extends ConsumerStatefulWidget {
  const BodyScreen({super.key});

  @override
  ConsumerState<BodyScreen> createState() => _BodyScreenState();
}

class _BodyScreenState extends ConsumerState<BodyScreen> {
  bool _back = false;
  bool _training = false;

  /// Position on the timeline. Null stays on today as weigh-ins are added.
  int? _at;

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(profileProvider);
    final moments = ref.watch(bodyTimelineProvider);
    if (profile == null || moments.isEmpty) return const Scaffold();

    final today = moments.indexWhere((m) => m.label == 'Today');
    final index = (_at ?? today).clamp(0, moments.length - 1);
    final shown = moments[index];
    final now = moments[today];
    final height = (MediaQuery.sizeOf(context).height * 0.56).clamp(340.0, 560.0);

    return Scaffold(
      appBar: AppBar(title: const Text('Your body')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.huge),
        children: [
          SizedBox(
            height: height,
            child: Row(
              children: [
                Expanded(
                  flex: 6,
                  child: LayoutBuilder(
                    builder: (context, box) => Semantics(
                      label:
                          'Your avatar ${_back ? 'from behind' : 'from the front'}, '
                          '${shown.label.toLowerCase()}',
                      image: true,
                      child: GestureDetector(
                        onTap: () => setState(() => _back = !_back),
                        child: FittedBox(
                          child: AvatarView(
                            spec: shown.spec,
                            size: height,
                            aspect: math.min(0.52, box.maxWidth / height + 0.06),
                            accent: AppColors.lime,
                            back: _back,
                            showTraining: _training && index == today,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Gap.w12,
                Expanded(
                  flex: 4,
                  child: _Numbers(moment: shown, now: now),
                ),
              ],
            ),
          ),
          Gap.h12,
          if (moments.length > 1) ...[
            _Timeline(
              moments: moments,
              index: index,
              onChanged: (i) => setState(() => _at = i == today ? null : i),
            ),
            Gap.h12,
          ],
          Wrap(
            spacing: Gap.sm,
            runSpacing: Gap.sm,
            alignment: WrapAlignment.center,
            children: [
              GdPill(
                label: _back ? 'Show front' : 'Show back',
                icon: Icons.flip_camera_android_rounded,
                selected: false,
                onTap: () => setState(() => _back = !_back),
              ),
              GdPill(
                label: 'Trained muscles',
                icon: Icons.local_fire_department_rounded,
                accent: AppColors.pink,
                selected: _training,
                onTap: () => setState(() {
                  _training = !_training;
                  if (_training) _at = null;
                }),
              ),
            ],
          ),
          if (_training) ...[Gap.h16, const _Recovery()],
          Gap.h32,
          GdSectionHeader(
            title: 'Measurements',
            subtitle: 'In centimetres. The avatar is drawn from these',
            action: 'Update',
            onAction: _measure,
          ),
          _Measurements(body: now.spec.body),
          Gap.h12,
          Text(
            'Only what you enter is measured. The rest is worked out from your height, weight, sex '
            'and body fat, so a tape around your waist makes the biggest difference. Muscles you '
            'train regularly also fill out a little.',
            style: AppType.body(13, h: 1.5, c: AppColors.textMid),
          ),
          Gap.h16,
          GdButton(
            label: 'Update measurements',
            icon: Icons.straighten_rounded,
            expanded: true,
            onPressed: _measure,
          ),
          Gap.h32,
          const _Photos(),
        ],
      ),
    );
  }

  void _measure() {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (_) => const _MeasureSheet(),
    );
  }
}

class _Numbers extends StatelessWidget {
  const _Numbers({required this.moment, required this.now});

  final BodyMoment moment;
  final BodyMoment now;

  @override
  Widget build(BuildContext context) {
    final m = moment;
    final body = m.spec.body;
    final bmi = m.weightKg / math.pow(body.heightCm / 100, 2);
    String? change(double a, double b, String unit) =>
        identical(m, now) || (a - b).abs() < 0.05 ? null : '${Fmt.signed(a - b)}$unit vs today';

    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Number(
          label: m.isGoal ? 'Goal weight' : 'Weight',
          value: Fmt.dec1(m.weightKg),
          unit: 'kg',
          note: change(m.weightKg, now.weightKg, ' kg'),
          lead: true,
        ),
        _Number(
          label: 'Body fat',
          value: Fmt.dec1(m.bodyFatPct),
          unit: '%',
          note: change(m.bodyFatPct, now.bodyFatPct, '%'),
        ),
        _Number(
          label: 'Lean mass',
          value: Fmt.dec1(m.leanKg),
          unit: 'kg',
          note: change(m.leanKg, now.leanKg, ' kg'),
        ),
        _Number(label: 'BMI', value: Fmt.dec1(bmi), note: _band(bmi)),
        _Number(label: 'Height', value: '${body.heightCm.round()}', unit: 'cm'),
        _Number(
          label: 'Waist to height',
          value: body.waistToHeight.toStringAsFixed(2),
          note: body.waistToHeight < 0.5 ? 'Under 0.50 is healthy' : 'Aim for under 0.50',
        ),
      ],
    );
  }

  static String _band(double bmi) => bmi < 18.5
      ? 'Underweight'
      : bmi < 25
      ? 'Healthy'
      : bmi < 30
      ? 'Overweight'
      : 'Obese';
}

class _Number extends StatelessWidget {
  const _Number({
    required this.label,
    required this.value,
    this.unit,
    this.note,
    this.lead = false,
  });

  final String label;
  final String value;
  final String? unit;
  final String? note;
  final bool lead;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: AppType.body(12.5, c: AppColors.textMid)),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text.rich(
          TextSpan(
            text: value,
            style: AppType.metric(lead ? 34 : 21, c: AppColors.textHi),
            children: [
              if (unit != null)
                TextSpan(
                  text: ' $unit',
                  style: AppType.body(13, c: AppColors.textMid),
                ),
            ],
          ),
        ),
      ),
      if (note != null)
        Text(
          note!,
          style: AppType.body(11.5, w: FontWeight.w600, c: AppColors.limeInk),
        ),
    ],
  );
}

/// First weigh-in, today and goal on one line. Dragging morphs the figure.
class _Timeline extends StatelessWidget {
  const _Timeline({required this.moments, required this.index, required this.onChanged});

  final List<BodyMoment> moments;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final m = moments[index];
    return Column(
      children: [
        Text(
          m.isGoal ? 'At your goal, an estimate' : m.label,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        Slider(
          value: index.toDouble(),
          max: (moments.length - 1).toDouble(),
          divisions: moments.length - 1,
          semanticFormatterCallback: (v) => moments[v.round()].label,
          onChanged: (v) {
            if (v.round() == index) return;
            Fx.toggle();
            onChanged(v.round());
          },
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.sm),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(moments.first.label, style: AppType.body(12.5, c: AppColors.textMid)),
              Text(moments.last.label, style: AppType.body(12.5, c: AppColors.textMid)),
            ],
          ),
        ),
      ],
    );
  }
}

/// Which muscles are still recovering, and for how long.
class _Recovery extends ConsumerWidget {
  const _Recovery();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fresh = ref.watch(muscleStateProvider).fresh.entries.where((e) => e.value > 0.05).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    if (fresh.isEmpty) {
      return Text(
        'Nothing trained in the last three days, so every muscle is rested.',
        textAlign: TextAlign.center,
        style: AppType.body(14, h: 1.45, c: AppColors.textMid),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final e in fresh.take(6))
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.sm),
            child: Row(
              children: [
                SizedBox(width: 110, child: Text(e.key.label, style: AppType.body(14))),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: e.value,
                      minHeight: 8,
                      color: AppColors.pink,
                      backgroundColor: AppColors.surfaceHi,
                    ),
                  ),
                ),
              ],
            ),
          ),
        Text(
          'Pink fades over three days as a muscle recovers.',
          style: AppType.body(13, c: AppColors.textMid),
        ),
      ],
    );
  }
}

class _Measurements extends ConsumerWidget {
  const _Measurements({required this.body});

  final BodyShape body;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logs = ref.watch(bodyLogsProvider);
    final rows = [
      ('Waist', body.waist, logs.any((l) => l.waistCm == body.waist)),
      ('Chest', body.chest, logs.any((l) => l.chestCm == body.chest)),
      ('Upper arm', body.arm, logs.any((l) => l.armCm == body.arm)),
      ('Hips', body.hips, false),
      ('Thigh', body.thigh, false),
      ('Calf', body.calf, false),
    ];
    return GdCard(
      child: Column(
        children: [
          for (final (label, value, measured) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                children: [
                  Expanded(child: Text(label, style: Theme.of(context).textTheme.bodyLarge)),
                  Text(
                    measured ? 'measured' : 'estimate',
                    style: AppType.body(13, c: measured ? AppColors.limeInk : AppColors.textMid),
                  ),
                  SizedBox(
                    width: 64,
                    child: Text(
                      value.round().toString(),
                      textAlign: TextAlign.end,
                      style: AppType.metric(19),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// --------------------------------------------------------------- entry sheet

class _MeasureSheet extends ConsumerStatefulWidget {
  const _MeasureSheet();

  @override
  ConsumerState<_MeasureSheet> createState() => _MeasureSheetState();
}

class _MeasureSheetState extends ConsumerState<_MeasureSheet> {
  final _form = GlobalKey<FormState>();
  late final _live = ref.read(liveBodyProvider)!;
  late final _log = ref.read(latestBodyLogProvider);

  late final _weight = TextEditingController(text: Fmt.dec1(_live.weightKg));
  late final _fat = TextEditingController(text: _text(_live.bodyFatPct));
  late final _waist = TextEditingController(text: _text(_log?.waistCm));
  late final _chest = TextEditingController(text: _text(_log?.chestCm));
  late final _arm = TextEditingController(text: _text(_log?.armCm));

  static String _text(double? v) => v == null ? '' : Fmt.dec1(v);

  /// Accepts a comma for people whose keyboard types one.
  static double? _read(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceAll(',', '.'));

  @override
  void dispose() {
    for (final c in [_weight, _fat, _waist, _chest, _arm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final navigator = Navigator.of(context);
    final kg = _read(_weight)!;
    final fat = _read(_fat);
    await ref
        .read(bodyLogsProvider.notifier)
        .record(
          weightKg: kg,
          bodyFatPct: fat,
          waistCm: _read(_waist),
          chestCm: _read(_chest),
          armCm: _read(_arm),
        );
    Fx.success();
    await ref
        .read(profileProvider.notifier)
        .update((p) => p.copyWith(weightKg: kg, bodyFatPct: fat));
    navigator.pop();
  }

  Widget _field(
    String label,
    String unit,
    TextEditingController c,
    double min,
    double max, {
    bool required = false,
    String? hint,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: Gap.md),
    child: TextFormField(
      controller: c,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textInputAction: TextInputAction.next,
      decoration: InputDecoration(labelText: label, suffixText: unit, helperText: hint),
      validator: (_) {
        if (c.text.trim().isEmpty) return required ? 'Enter your ${label.toLowerCase()}' : null;
        final v = _read(c);
        return v == null || v < min || v > max
            ? 'Use a number from ${min.round()} to ${max.round()}'
            : null;
      },
    ),
  );

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(Gap.xl),
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Update measurements', style: Theme.of(context).textTheme.headlineSmall),
            Gap.h4,
            Text(
              'Only weight is needed. Leave anything you have not measured empty.',
              style: AppType.body(14, h: 1.45, c: AppColors.textMid),
            ),
            Gap.h24,
            _field('Weight', 'kg', _weight, 30, 260, required: true),
            _field('Body fat', '%', _fat, 3, 60),
            _field('Waist', 'cm', _waist, 45, 200, hint: 'Level with your navel, relaxed'),
            _field('Chest', 'cm', _chest, 55, 190, hint: 'Around the fullest part'),
            _field('Upper arm', 'cm', _arm, 15, 65, hint: 'Halfway up, arm hanging'),
            Gap.h8,
            GdButton(label: 'Save', icon: Icons.check_rounded, expanded: true, onPressed: _save),
          ],
        ),
      ),
    ),
  );
}

// -------------------------------------------------------------------- photos

class _Photos extends ConsumerWidget {
  const _Photos();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final photos = ref.watch(bodyPhotosProvider);
    final first = photos.firstOrNull;
    final last = photos.lastOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const GdSectionHeader(
          title: 'Photos',
          subtitle: 'Stored only on this device. Not shared, not sent to the coach',
        ),
        if (first != null && last != null && first != last) ...[
          Row(
            children: [
              Expanded(child: _Photo(photo: first)),
              Gap.w8,
              Expanded(child: _Photo(photo: last)),
            ],
          ),
          if (photos.length > 2) ...[
            Gap.h8,
            SizedBox(
              height: 112,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: photos.length - 2,
                separatorBuilder: (_, _) => Gap.w8,
                itemBuilder: (_, i) => AspectRatio(
                  aspectRatio: 3 / 4,
                  child: _Photo(photo: photos[i + 1], small: true),
                ),
              ),
            ),
          ],
          Gap.h16,
        ] else if (first != null) ...[
          Row(
            children: [
              Expanded(child: _Photo(photo: first)),
              Gap.w16,
              Expanded(
                child: Text(
                  'Take the next one in a few weeks, same light and same spot, and they will show '
                  'here side by side.',
                  style: AppType.body(14, h: 1.5, c: AppColors.textMid),
                ),
              ),
            ],
          ),
          Gap.h16,
        ],
        Row(
          children: [
            Expanded(
              child: GdButton(
                label: 'Take photo',
                icon: Icons.photo_camera_rounded,
                style: GdButtonStyle.secondary,
                expanded: true,
                onPressed: () => _add(context, ref, ImageSource.camera),
              ),
            ),
            Gap.w8,
            Expanded(
              child: GdButton(
                label: 'Choose photo',
                icon: Icons.photo_library_rounded,
                style: GdButtonStyle.secondary,
                expanded: true,
                onPressed: () => _add(context, ref, ImageSource.gallery),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _add(BuildContext context, WidgetRef ref, ImageSource source) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(bodyPhotosProvider.notifier)
          .add(source, weightKg: ref.read(liveBodyProvider)?.weightKg);
    } on Object {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              source == ImageSource.camera
                  ? 'The camera did not open. Check that FORGE may use it in your settings.'
                  : 'That photo could not be opened. Try another one.',
            ),
          ),
        );
    }
  }
}

class _Photo extends ConsumerWidget {
  const _Photo({required this.photo, this.small = false});

  final BodyPhoto photo;
  final bool small;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bytes = ref.read(bodyPhotosProvider.notifier).bytes(photo.id);
    final date = Dates.friendly(photo.takenAt);
    final image = ClipRRect(
      borderRadius: Radii.rMd,
      child: AspectRatio(
        aspectRatio: 3 / 4,
        child: bytes == null
            ? ColoredBox(color: AppColors.surfaceHi)
            : Image.memory(
                bytes,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => ColoredBox(color: AppColors.surfaceHi),
              ),
      ),
    );
    return Semantics(
      button: true,
      label: 'Photo, $date',
      child: GestureDetector(
        onTap: () => _open(context, ref, bytes),
        child: small
            ? image
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  image,
                  Gap.h8,
                  Text(date, style: AppType.body(14, w: FontWeight.w700)),
                  if (photo.weightKg != null)
                    Text(
                      Fmt.weight(photo.weightKg!),
                      style: AppType.body(13, c: AppColors.textMid),
                    ),
                ],
              ),
      ),
    );
  }

  void _open(BuildContext context, WidgetRef ref, Uint8List? bytes) {
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        insetPadding: const EdgeInsets.all(Gap.lg),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (bytes != null)
                Flexible(
                  child: ClipRRect(
                    borderRadius: Radii.rMd,
                    child: InteractiveViewer(child: Image.memory(bytes, fit: BoxFit.contain)),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.all(Gap.md),
                child: Wrap(
                  spacing: Gap.sm,
                  runSpacing: Gap.sm,
                  alignment: WrapAlignment.center,
                  children: [
                    GdButton(
                      label: 'Delete photo',
                      style: GdButtonStyle.danger,
                      compact: true,
                      onPressed: () {
                        Fx.delete();
                        ref.read(bodyPhotosProvider.notifier).remove(photo.id);
                        Navigator.pop(context);
                      },
                    ),
                    GdButton(
                      label: 'Close',
                      style: GdButtonStyle.secondary,
                      compact: true,
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
