import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../data/models/social.dart';
import '../../../data/models/activity.dart';
import '../../activity/presentation/route_map.dart';
import '../../auth/providers/auth_provider.dart';
import '../../diet/providers/diet_provider.dart';
import '../../profile/providers/profile_provider.dart';
import '../../progress/providers/progress_provider.dart';
import '../../workout/providers/workout_provider.dart';
import '../providers/social_provider.dart';
import 'story_card.dart';
import '../../../core/feedback/fx.dart';

/// Compose and post a story.
///
/// Opens on **quick picks built from real logged data** (your last session or
/// outing, your weigh-in, today's protein, your streak, your body) because a
/// story in FORGE is evidence rather than a claim. The preview is the real
/// card, so what you see is what gets posted and shared.
Future<void> showStoryComposer(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => const _StoryComposer(),
  );
}

class _StoryComposer extends ConsumerStatefulWidget {
  const _StoryComposer();

  @override
  ConsumerState<_StoryComposer> createState() => _StoryComposerState();
}

class _StoryComposerState extends ConsumerState<_StoryComposer> {
  final _headline = TextEditingController();
  final _stat = TextEditingController();
  final _statLabel = TextEditingController();
  final _body = TextEditingController();

  StoryKind _kind = StoryKind.text;
  StoryBackground _background = StoryBackground.plain;
  int _accent = 0;
  Uint8List? _photo;
  bool _posting = false;

  /// Which quick pick filled the fields, so only that pill shows as chosen.
  String? _pick;

  @override
  void dispose() {
    _headline.dispose();
    _stat.dispose();
    _statLabel.dispose();
    _body.dispose();
    super.dispose();
  }

  bool get _valid => _headline.text.trim().isNotEmpty && _stat.text.trim().isNotEmpty;

  Story get _draft => Story(
    id: 'draft',
    authorId: 'me',
    authorName: ref.read(myDisplayNameProvider),
    kind: _kind,
    createdAt: DateTime.now(),
    headline: _headline.text.trim(),
    stat: _stat.text.trim(),
    statLabel: _statLabel.text.trim(),
    body: _body.text.trim(),
    accentIndex: _accent,
    background: _background,
  );

  void _apply(
    String pick, {
    required StoryKind kind,
    required String headline,
    required String stat,
    required String statLabel,
    required int accent,
    StoryBackground? background,
  }) {
    setState(() {
      _pick = pick;
      _kind = kind;
      _headline.text = headline;
      _stat.text = stat;
      _statLabel.text = statLabel;
      _accent = accent;
      if (background != null) _background = background;
    });
  }

  Future<void> _pickPhoto(ImageSource source) async {
    final file = await ImagePicker().pickImage(
      source: source,
      maxWidth: 1080,
      maxHeight: 1350,
      imageQuality: 85,
      requestFullMetadata: false,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    setState(() {
      _photo = bytes;
      _background = StoryBackground.photo;
    });
  }

  Future<void> _post() async {
    setState(() => _posting = true);
    final story = Story(
      id: const Uuid().v4(),
      authorId: 'me',
      authorName: ref.read(myDisplayNameProvider),
      kind: _kind,
      createdAt: DateTime.now(),
      headline: _headline.text.trim(),
      stat: _stat.text.trim(),
      statLabel: _statLabel.text.trim(),
      body: _body.text.trim(),
      accentIndex: _accent,
      background: _background == StoryBackground.photo && _photo == null
          ? StoryBackground.plain
          : _background,
    );
    await ref
        .read(storiesProvider.notifier)
        .post(story, photo: story.background == StoryBackground.photo ? _photo : null);
    if (!mounted) return;
    Fx.success();
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Story posted for 24 hours. Open it to share it to other apps.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lastSession = ref.watch(lastSessionProvider);
    final delta = ref.watch(weightDeltaProvider);
    final summary = ref.watch(macroSummaryProvider);
    final stats = ref.watch(lifetimeStatsProvider);
    final body = ref.watch(liveBodyProvider);
    final spec = ref.watch(avatarSpecProvider);
    final outing = lastSession?.activity;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.92,
      maxChildSize: 0.95,
      builder: (context, controller) => ListView(
        controller: controller,
        padding: EdgeInsets.only(
          left: Gap.xl,
          right: Gap.xl,
          top: Gap.xl,
          bottom: MediaQuery.viewInsetsOf(context).bottom + Gap.xl,
        ),
        children: [
          Text('Post a story', style: Theme.of(context).textTheme.headlineMedium),
          Gap.h4,
          Text(
            'It stays up for 24 hours. Pick something you logged, or write your own.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          Gap.h24,

          // ---- Quick picks from real data ----
          Wrap(
            spacing: Gap.sm,
            runSpacing: Gap.sm,
            children: [
              if (lastSession != null)
                GdPill(
                  label: outing != null ? 'Last ${outing.type.noun}' : 'Last workout',
                  icon: outing != null ? activityIcon(outing.type) : Icons.fitness_center_rounded,
                  selected: _pick == 'session',
                  onTap: () => _apply(
                    'session',
                    kind: StoryKind.workout,
                    headline: '${lastSession.title} done',
                    stat: switch (outing) {
                      final a? when a.distanceM >= 10 => '${Fmt.km(a.distanceM)} km',
                      final a? => Fmt.clock(a.movingSec),
                      null => Fmt.kg(lastSession.totalVolume, compactStyle: true),
                    },
                    statLabel: switch (outing) {
                      final a? when a.distanceM >= 10 => 'in ${Fmt.clock(a.movingSec)}',
                      _? => 'moving',
                      null => 'total volume',
                    },
                    accent: 0,
                  ),
                ),
              if (delta != null)
                GdPill(
                  label: 'Weigh-in',
                  icon: Icons.monitor_weight_rounded,
                  selected: _pick == 'weigh',
                  onTap: () => _apply(
                    'weigh',
                    kind: StoryKind.weighIn,
                    headline: delta < 0
                        ? 'Down ${Fmt.dec1(delta.abs())} kg'
                        : 'Up ${Fmt.dec1(delta)} kg',
                    stat: '${Fmt.signed(delta)} kg',
                    statLabel: 'last 30 days',
                    accent: 0,
                  ),
                ),
              if (summary != null)
                GdPill(
                  label: 'Protein',
                  icon: Icons.restaurant_rounded,
                  accent: AppColors.pink,
                  selected: _pick == 'protein',
                  onTap: () => _apply(
                    'protein',
                    kind: StoryKind.meal,
                    headline: 'Protein today',
                    stat: '${summary.protein.round()} g',
                    statLabel: 'of ${summary.proteinTarget} g target',
                    accent: 1,
                  ),
                ),
              if (stats.currentStreak > 0)
                GdPill(
                  label: 'Streak',
                  icon: Icons.local_fire_department_rounded,
                  accent: AppColors.pink,
                  selected: _pick == 'streak',
                  onTap: () => _apply(
                    'streak',
                    kind: StoryKind.pr,
                    headline: 'Still going',
                    stat: '${stats.currentStreak}',
                    statLabel: stats.currentStreak == 1 ? 'day streak' : 'days in a row',
                    accent: 1,
                  ),
                ),
              if (body != null && spec != null)
                GdPill(
                  label: 'My body',
                  icon: Icons.accessibility_new_rounded,
                  selected: _pick == 'body',
                  onTap: () => _apply(
                    'body',
                    kind: StoryKind.text,
                    headline: 'Where I am now',
                    stat: '${Fmt.dec1(body.weightKg)} kg',
                    statLabel: '${Fmt.dec1(body.estimatedBodyFat)}% body fat',
                    accent: 0,
                    background: StoryBackground.avatar,
                  ),
                ),
              GdPill(
                label: 'Write my own',
                icon: Icons.edit_rounded,
                selected: _pick == 'own',
                onTap: () => _apply(
                  'own',
                  kind: StoryKind.text,
                  headline: '',
                  stat: '',
                  statLabel: '',
                  accent: 2,
                ),
              ),
            ],
          ),
          Gap.h24,

          // ---- The card, as it will look ----
          Center(
            child: SizedBox(
              width: 220,
              height: 220 * 16 / 9,
              child: ClipRRect(
                borderRadius: Radii.rLg,
                child: DecoratedBox(
                  position: DecorationPosition.foreground,
                  decoration: BoxDecoration(
                    borderRadius: Radii.rLg,
                    border: Border.all(color: AppColors.stroke),
                  ),
                  child: StoryCard(story: _draft, photo: _photo, spec: spec, placeholder: true),
                ),
              ),
            ),
          ),
          Gap.h24,

          // ---- Behind the words ----
          Text('Background', style: AppType.label()),
          Gap.h12,
          Wrap(
            spacing: Gap.sm,
            runSpacing: Gap.sm,
            children: [
              GdPill(
                label: 'Plain',
                selected: _background == StoryBackground.plain,
                onTap: () => setState(() => _background = StoryBackground.plain),
              ),
              if (spec != null)
                GdPill(
                  label: 'My avatar',
                  icon: Icons.accessibility_new_rounded,
                  selected: _background == StoryBackground.avatar,
                  onTap: () => setState(() => _background = StoryBackground.avatar),
                ),
              if (_photo != null)
                GdPill(
                  label: 'My photo',
                  icon: Icons.image_rounded,
                  selected: _background == StoryBackground.photo,
                  onTap: () => setState(() => _background = StoryBackground.photo),
                ),
              if (!kIsWeb)
                GdPill(
                  label: 'Take a photo',
                  icon: Icons.photo_camera_rounded,
                  selected: false,
                  onTap: () => _pickPhoto(ImageSource.camera),
                ),
              GdPill(
                label: _photo == null ? 'Add a photo' : 'Change photo',
                icon: Icons.photo_library_rounded,
                selected: false,
                onTap: () => _pickPhoto(ImageSource.gallery),
              ),
            ],
          ),
          Gap.h24,

          TextField(
            controller: _headline,
            maxLength: 40,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: 'Headline', hintText: 'Push day done'),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 2,
                child: TextField(
                  controller: _stat,
                  maxLength: 12,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(labelText: 'Big number', hintText: '8.4k kg'),
                ),
              ),
              Gap.w12,
              Expanded(
                flex: 3,
                child: TextField(
                  controller: _statLabel,
                  maxLength: 24,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Under it',
                    hintText: 'total volume',
                  ),
                ),
              ),
            ],
          ),
          TextField(
            controller: _body,
            maxLength: 160,
            maxLines: 3,
            minLines: 2,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Say something (optional)',
              alignLabelWithHint: true,
            ),
          ),
          Gap.h12,

          Text('Number colour', style: AppType.label()),
          Gap.h12,
          Row(
            children: [
              for (var i = 0; i < storyAccents.length; i++) ...[
                Semantics(
                  button: true,
                  selected: _accent == i,
                  label: ['Lime', 'Pink', 'White'][i],
                  child: GestureDetector(
                    onTap: () => setState(() => _accent = i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: storyAccents[i],
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _accent == i ? AppColors.textHi : AppColors.stroke,
                          width: _accent == i ? 3 : 1,
                        ),
                      ),
                      child: _accent == i
                          ? Icon(
                              Icons.check_rounded,
                              size: 18,
                              color: AppColors.on(storyAccents[i]),
                            )
                          : null,
                    ),
                  ),
                ),
                Gap.w12,
              ],
            ],
          ),

          Gap.h24,
          GdButton(
            label: 'Post story',
            icon: Icons.send_rounded,
            expanded: true,
            loading: _posting,
            // An empty card is not a story.
            onPressed: _valid && !_posting ? _post : null,
          ),
          if (!_valid) ...[
            Gap.h8,
            Text(
              'Add a headline and a big number to post.',
              textAlign: TextAlign.center,
              style: AppType.body(12, c: AppColors.textLow),
            ),
          ],
        ],
      ),
    );
  }
}
