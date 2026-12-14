import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_x.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../core/widgets/gd_card.dart';
import '../../../core/widgets/gd_stats.dart';
import '../../../data/models/activity.dart';
import '../../../data/models/workout.dart';
import '../../../data/repositories/local_store.dart';
import '../../arena/presentation/trophies_earned.dart';
import '../../devices/presentation/heart_widgets.dart';
import '../../profile/providers/profile_provider.dart';
import '../../social/providers/social_provider.dart';
import '../../workout/providers/workout_provider.dart';
import '../providers/activity_provider.dart';
import 'activity_screen.dart';
import 'route_map.dart';
import 'track_chart.dart';

/// One outing: the map, the numbers, every kilometre, and any record it broke.
class ActivityDetailScreen extends ConsumerStatefulWidget {
  const ActivityDetailScreen({super.key, required this.id, this.fresh = false});

  final String id;

  /// Just finished, so records deserve confetti.
  final bool fresh;

  @override
  ConsumerState<ActivityDetailScreen> createState() => _ActivityDetailScreenState();
}

class _ActivityDetailScreenState extends ConsumerState<ActivityDetailScreen> {
  final _confetti = ConfettiController(duration: const Duration(seconds: 2));

  /// The spot picked on the chart, shown on the map too.
  final _spot = ValueNotifier<TrackPoint?>(null);
  late final bool _streets =
      ref.read(localStoreProvider).getMap(LocalStore.kActivityPrefs)?['streets'] as bool? ?? true;
  bool _shared = false;

  WorkoutSession? _find(List<WorkoutSession> all) =>
      all.where((s) => s.id == widget.id).firstOrNull;

  @override
  void initState() {
    super.initState();
    if (!widget.fresh) return;
    final all = ref.read(activitiesProvider);
    final s = _find(all);
    if (s != null && (recordsBrokenBy(s, all).isNotEmpty || all.length == 1)) _confetti.play();
  }

  @override
  void dispose() {
    _confetti.dispose();
    _spot.dispose();
    super.dispose();
  }

  Future<void> _share(WorkoutSession s) async {
    final name = ref.read(profileProvider)?.name ?? 'You';
    await ref.read(storiesProvider.notifier).shareWorkout(s, name);
    if (mounted) setState(() => _shared = true);
  }

  Future<void> _rename(WorkoutSession s) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _RenameDialog(title: s.title),
    );
    if (name == null || name.trim().isEmpty) return;
    await ref.read(sessionsProvider.notifier).save(s.copyWith(title: name.trim()));
  }

  Future<void> _delete(WorkoutSession s) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete ${s.title}?'),
        content: const Text('Its route, times and calories go with it. This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep it')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('Delete', style: TextStyle(color: AppColors.pinkInk)),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    final store = ref.read(localStoreProvider);
    final sessions = ref.read(sessionsProvider.notifier);
    context.canPop() ? context.pop() : context.go(Routes.activity);
    await sessions.delete(s.id);
    await store.delete('${LocalStore.kTracks}${s.id}');
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(activitiesProvider);
    final s = _find(all);
    if (s == null) {
      return Scaffold(
        appBar: AppBar(),
        body: GdEmptyState(
          icon: Icons.route_rounded,
          title: 'This outing is gone',
          message: 'It may have been deleted.',
          action: GdButton(
            label: 'See all outings',
            onPressed: () => context.pushReplacement(Routes.activity),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        actions: [
          PopupMenuButton<VoidCallback>(
            tooltip: 'More',
            icon: const Icon(Icons.more_horiz_rounded),
            onSelected: (run) => run(),
            itemBuilder: (_) => [
              PopupMenuItem(value: () => _rename(s), child: const Text('Rename')),
              PopupMenuItem(
                value: () => _delete(s),
                child: Text('Delete', style: TextStyle(color: AppColors.pinkInk)),
              ),
            ],
          ),
          Gap.w8,
        ],
      ),
      body: Stack(
        alignment: Alignment.topCenter,
        children: [
          _body(context, s, all),
          ConfettiWidget(
            confettiController: _confetti,
            blastDirectionality: BlastDirectionality.explosive,
            numberOfParticles: 18,
            maxBlastForce: 18,
            minBlastForce: 6,
            gravity: 0.25,
            colors: const [AppColors.lime, AppColors.pink, Colors.white],
          ),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, WorkoutSession s, List<WorkoutSession> all) {
    final a = s.activity!;
    final track = ref.watch(trackProvider(s.id));
    final broken = recordsBrokenBy(s, all);
    final (rate, unit) = rateOf(a);
    final reached = a.goal.progress(distanceM: a.distanceM, seconds: a.movingSec.toDouble()) >= 1;

    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.huge),
      children: [
        Text(s.title, style: AppType.display(34, h: 0.98)),
        Gap.h4,
        Text(
          '${Dates.friendly(s.startedAt)}, ${Dates.clock(s.startedAt)}',
          style: AppType.body(14, c: AppColors.textMid),
        ),
        Gap.h16,
        if (track.length > 1) ...[
          ClipRRect(
            borderRadius: Radii.rLg,
            child: SizedBox(
              height: 300,
              child: ValueListenableBuilder(
                valueListenable: _spot,
                builder: (_, spot, _) => RouteMap(points: track, streets: _streets, marker: spot),
              ),
            ),
          ),
          Gap.h24,
        ],
        if (a.distanceM >= 10) ...[
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: Gap.lg,
            children: [
              Text.rich(
                TextSpan(
                  text: Fmt.km(a.distanceM),
                  style: AppType.metric(58),
                  children: [
                    TextSpan(
                      text: '  km',
                      style: AppType.body(18, c: AppColors.textMid),
                    ),
                  ],
                ),
              ),
              if (reached) GdBadge('${a.goal.label} goal done', solid: true),
            ],
          ),
          Gap.h16,
        ],
        Wrap(
          spacing: Gap.xxl,
          runSpacing: Gap.lg,
          children: [
            _Stat(Fmt.clock(a.movingSec), 'moving'),
            if (a.distanceM >= 10) _Stat(rate, '$unit average'),
            _Stat(Fmt.int0(s.caloriesBurned), 'kcal'),
            if (a.climbM >= 3) _Stat('${a.climbM.round()}', 'm climbed'),
            if (s.duration.inSeconds - a.movingSec >= 60)
              _Stat(Fmt.clock(s.duration.inSeconds), 'with stops'),
          ],
        ),
        if (broken.isNotEmpty) ...[Gap.h24, _Records(broken)],
        if (widget.fresh) ...[Gap.h24, TrophiesEarned(sessionId: s.id)],
        if (a.splits.length > 1) ...[
          Gap.h32,
          GdSectionHeader(title: 'Every kilometre', subtitle: pacingNote(a)),
          _Splits(activity: a),
        ],
        if (track.length > 12) ...[
          Gap.h32,
          GdSectionHeader(
            title: a.type.onWheels ? 'Speed along the way' : 'Pace along the way',
            subtitle: 'Drag across it to see where you were',
          ),
          GdCard(
            child: TrackChart(track: track, type: a.type, spot: _spot),
          ),
        ],
        if (s.heart != null) ...[
          Gap.h32,
          const GdSectionHeader(title: 'Heart rate'),
          HeartCard(session: s),
        ],
        Gap.h32,
        GdButton(
          label: _shared ? 'Shared to your story' : 'Share to your story',
          icon: _shared ? Icons.check_rounded : Icons.ios_share_rounded,
          style: _shared ? GdButtonStyle.secondary : GdButtonStyle.primary,
          expanded: true,
          onPressed: _shared ? null : () => _share(s),
        ),
        if (widget.fresh) ...[
          Gap.h12,
          GdButton(
            label: 'Done',
            style: GdButtonStyle.secondary,
            expanded: true,
            onPressed: () => context.go(Routes.home),
          ),
        ],
      ],
    );
  }
}

/// One plain sentence about how the effort was spread.
String pacingNote(ActivitySummary a) {
  final full = a.splits.where((s) => s.full).toList();
  if (full.length < 3 || a.type.onWheels) return 'Moving time for each one';
  final half = full.length ~/ 2;
  double mean(Iterable<KmSplit> s) => s.fold(0.0, (v, x) => v + x.seconds) / s.length;
  final change = mean(full.skip(full.length - half)) - mean(full.take(half));
  if (change.abs() < 4) return 'Very even from start to finish';
  final by = change.abs().round();
  return change < 0
      ? 'You finished faster, by $by seconds a kilometre'
      : 'You slowed by $by seconds a kilometre, so start a little easier';
}

class _Stat extends StatelessWidget {
  const _Stat(this.value, this.label);

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(value, style: AppType.metric(26)),
      Text(label, style: AppType.body(13, c: AppColors.textMid)),
    ],
  );
}

class _Records extends StatelessWidget {
  const _Records(this.records);

  final List<ActivityRecord> records;

  @override
  Widget build(BuildContext context) => GdCard(
    fill: AppColors.lime,
    child: Row(
      children: [
        const Icon(Icons.emoji_events_rounded, size: 32, color: AppColors.onAccent),
        Gap.w16,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                records.length == 1 ? 'New record' : '${records.length} new records',
                style: AppType.display(20, c: AppColors.onAccent),
              ),
              for (final r in records)
                Text(
                  '${r.label}, ${r.value}',
                  style: AppType.body(14.5, w: FontWeight.w600, c: AppColors.onAccent),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Splits extends StatelessWidget {
  const _Splits({required this.activity});

  final ActivitySummary activity;

  @override
  Widget build(BuildContext context) {
    final splits = activity.splits;
    final speeds = [for (final s in splits) s.seconds <= 0 ? 0.0 : s.metres / s.seconds];
    final top = speeds.fold(0.01, (a, b) => a > b ? a : b);
    KmSplit? best;
    for (final s in splits.where((s) => s.full)) {
      if (best == null || s.seconds < best.seconds) best = s;
    }
    return Column(
      children: [
        for (final (i, s) in splits.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                SizedBox(
                  width: 44,
                  child: Text(
                    s.full ? '${i + 1}' : Fmt.km(s.metres),
                    style: AppType.body(14, w: FontWeight.w600, c: AppColors.textMid),
                  ),
                ),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      // The left edge is half the top speed, so kilometres a
                      // few seconds apart don't all look the same.
                      widthFactor: ((speeds[i] / top - 0.5) * 2).clamp(0.06, 1.0),
                      child: Container(
                        height: 24,
                        decoration: BoxDecoration(
                          color: identical(s, best) ? AppColors.lime : AppColors.surfaceHi,
                          borderRadius: Radii.rSm,
                        ),
                      ),
                    ),
                  ),
                ),
                Gap.w12,
                SizedBox(
                  width: 62,
                  child: Text(
                    activity.type.onWheels ? Fmt.kmh(speeds[i]) : Fmt.pace(s.secondsPerKm),
                    textAlign: TextAlign.right,
                    style: AppType.metric(
                      17,
                      c: identical(s, best) ? AppColors.limeInk : AppColors.textHi,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.title});

  final String title;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final _text = TextEditingController(text: widget.title);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Rename'),
    content: TextField(
      controller: _text,
      autofocus: true,
      maxLength: 40,
      onSubmitted: (v) => Navigator.pop(context, v),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      TextButton(onPressed: () => Navigator.pop(context, _text.text), child: const Text('Save')),
    ],
  );
}
