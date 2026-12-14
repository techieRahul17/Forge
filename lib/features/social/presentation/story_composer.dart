import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../core/widgets/gd_card.dart';
import '../../../data/models/social.dart';
import '../../auth/providers/auth_provider.dart';
import '../../diet/providers/diet_provider.dart';
import '../../progress/providers/progress_provider.dart';
import '../../workout/providers/workout_provider.dart';
import '../providers/social_provider.dart';

/// Compose and post a story.
///
/// Opens on **quick picks built from real logged data** — your last session,
/// your latest weigh-in, today's nutrition — because a story in FORGE is meant
/// to be evidence rather than a claim. Free text is available underneath for
/// everything the templates do not cover.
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
  int _accent = 0;
  bool _posting = false;

  static const _accents = [
    AppColors.volt,
    AppColors.ember,
    AppColors.plasma,
    AppColors.aqua,
    AppColors.rose,
  ];

  @override
  void dispose() {
    _headline.dispose();
    _stat.dispose();
    _statLabel.dispose();
    _body.dispose();
    super.dispose();
  }

  bool get _valid => _headline.text.trim().isNotEmpty && _stat.text.trim().isNotEmpty;

  void _apply({
    required StoryKind kind,
    required String headline,
    required String stat,
    required String statLabel,
    required int accent,
  }) {
    setState(() {
      _kind = kind;
      _headline.text = headline;
      _stat.text = stat;
      _statLabel.text = statLabel;
      _accent = accent;
    });
  }

  Future<void> _post() async {
    setState(() => _posting = true);
    await ref
        .read(storiesProvider.notifier)
        .post(
          Story(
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
          ),
        );
    if (!mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Story posted. It expires in 24 hours.')));
  }

  @override
  Widget build(BuildContext context) {
    final lastSession = ref.watch(lastSessionProvider);
    final delta = ref.watch(weightDeltaProvider);
    final summary = ref.watch(macroSummaryProvider);
    final stats = ref.watch(lifetimeStatsProvider);
    final tint = _accents[_accent % _accents.length];

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.88,
      maxChildSize: 0.95,
      builder: (context, controller) => ListView(
        controller: controller,
        padding: EdgeInsets.only(
          left: Gap.xl,
          right: Gap.xl,
          top: Gap.xl,
          bottom: MediaQuery.of(context).viewInsets.bottom + Gap.xl,
        ),
        children: [
          Text('Post a story', style: Theme.of(context).textTheme.headlineMedium),
          Gap.h4,
          Text('Visible for 24 hours.', style: Theme.of(context).textTheme.bodySmall),
          Gap.h24,

          // ---- Quick picks from real data ----
          Text('FROM YOUR LOG', style: AppType.overline()),
          Gap.h12,
          Wrap(
            spacing: Gap.sm,
            runSpacing: Gap.sm,
            children: [
              if (lastSession != null)
                GdPill(
                  label: 'Last workout',
                  icon: Icons.fitness_center_rounded,
                  selected: _kind == StoryKind.workout,
                  onTap: () => _apply(
                    kind: StoryKind.workout,
                    headline: '${lastSession.title} done',
                    stat: Fmt.kg(lastSession.totalVolume, compactStyle: true),
                    statLabel: 'total volume',
                    accent: 0,
                  ),
                ),
              if (delta != null)
                GdPill(
                  label: 'Weigh-in',
                  icon: Icons.monitor_weight_rounded,
                  accent: AppColors.aqua,
                  selected: _kind == StoryKind.weighIn,
                  onTap: () => _apply(
                    kind: StoryKind.weighIn,
                    headline: delta < 0
                        ? 'Down ${Fmt.dec1(delta.abs())} kg'
                        : 'Up ${Fmt.dec1(delta)} kg',
                    stat: '${Fmt.signed(delta)} kg',
                    statLabel: 'last 30 days',
                    accent: 3,
                  ),
                ),
              if (summary != null)
                GdPill(
                  label: 'Nutrition',
                  icon: Icons.restaurant_rounded,
                  accent: AppColors.ember,
                  selected: _kind == StoryKind.meal,
                  onTap: () => _apply(
                    kind: StoryKind.meal,
                    headline: 'Protein hit',
                    stat: '${summary.protein.round()} g',
                    statLabel: 'of ${summary.proteinTarget} g target',
                    accent: 1,
                  ),
                ),
              if (stats.currentStreak > 0)
                GdPill(
                  label: 'Streak',
                  icon: Icons.local_fire_department_rounded,
                  accent: AppColors.rose,
                  selected: _kind == StoryKind.pr,
                  onTap: () => _apply(
                    kind: StoryKind.pr,
                    headline: 'Still going',
                    stat: '${stats.currentStreak}',
                    statLabel: 'day streak',
                    accent: 4,
                  ),
                ),
              GdPill(
                label: 'Blank',
                icon: Icons.edit_rounded,
                selected: _kind == StoryKind.text,
                onTap: () =>
                    _apply(kind: StoryKind.text, headline: '', stat: '', statLabel: '', accent: 2),
              ),
            ],
          ),

          Gap.h24,
          Text('PREVIEW', style: AppType.overline()),
          Gap.h12,
          _Preview(
            headline: _headline.text,
            stat: _stat.text,
            statLabel: _statLabel.text,
            accent: tint,
          ),

          Gap.h24,
          TextField(
            controller: _headline,
            maxLength: 40,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: 'Headline', hintText: 'Push day done'),
          ),
          Row(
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
                  decoration: const InputDecoration(labelText: 'Caption', hintText: 'total volume'),
                ),
              ),
            ],
          ),
          TextField(
            controller: _body,
            maxLength: 160,
            maxLines: 3,
            minLines: 2,
            decoration: const InputDecoration(
              labelText: 'Say something (optional)',
              alignLabelWithHint: true,
            ),
          ),

          Gap.h16,
          Text('COLOUR', style: AppType.overline()),
          Gap.h12,
          Row(
            children: [
              for (var i = 0; i < _accents.length; i++) ...[
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _accent = i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      height: 38,
                      decoration: BoxDecoration(
                        color: _accents[i],
                        borderRadius: Radii.rSm,
                        border: Border.all(
                          color: _accent == i ? AppColors.textHi : Colors.transparent,
                          width: 2.5,
                        ),
                      ),
                      child: _accent == i
                          ? Icon(Icons.check_rounded, size: 17, color: AppColors.on(_accents[i]))
                          : null,
                    ),
                  ),
                ),
                if (i < _accents.length - 1) Gap.w8,
              ],
            ],
          ),

          Gap.h24,
          GdButton(
            label: 'Post story',
            icon: Icons.send_rounded,
            expanded: true,
            accent: tint,
            loading: _posting,
            // Disabled until there is something to show — an empty card is not
            // a story.
            onPressed: _valid && !_posting ? _post : null,
          ),
          if (!_valid) ...[
            Gap.h8,
            Text(
              'Add a headline and a big number to post.',
              textAlign: TextAlign.center,
              style: AppType.body(11.5, c: AppColors.textLow),
            ),
          ],
        ],
      ),
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview({
    required this.headline,
    required this.stat,
    required this.statLabel,
    required this.accent,
  });

  final String headline;
  final String stat;
  final String statLabel;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return GdCard(
      padding: EdgeInsets.zero,
      accent: accent,
      child: ClipRRect(
        borderRadius: Radii.rLg,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: Gap.xl, horizontal: Gap.lg),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [accent.withValues(alpha: 0.28), accent.withValues(alpha: 0.06)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                headline.isEmpty ? 'YOUR HEADLINE' : headline.toUpperCase(),
                style: AppType.overline(c: headline.isEmpty ? AppColors.textLow : AppColors.textHi),
              ),
              Gap.h8,
              Text(
                stat.isEmpty ? '0' : stat,
                style: AppType.metric(40, c: stat.isEmpty ? AppColors.textLow : AppColors.textHi),
              ),
              Gap.h4,
              Text(
                statLabel.isEmpty ? 'caption' : statLabel,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
