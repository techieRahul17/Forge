import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../data/models/activity.dart';
import '../../../data/repositories/local_store.dart';
import '../../../services/location/location_source.dart';
import '../../devices/presentation/heart_widgets.dart';
import '../providers/activity_provider.dart';
import 'route_map.dart';

/// The screen on your arm or your handlebars.
///
/// It speaks the same language as the follow-along player: lime is get ready,
/// black is moving, pink is paused, so one glance is enough.
class LiveActivityScreen extends ConsumerStatefulWidget {
  const LiveActivityScreen({super.key});

  @override
  ConsumerState<LiveActivityScreen> createState() => _LiveActivityScreenState();
}

class _LiveActivityScreenState extends ConsumerState<LiveActivityScreen> {
  late bool _streets;
  late bool _muted;
  bool _ending = false;

  /// 3, 2, 1 before the clock starts. Null when it is not counting.
  int? _count;
  Timer? _counter;

  late final ActivityTracker _tracker;

  @override
  void initState() {
    super.initState();
    // Now, because leaving the screen needs it when ref is already gone.
    _tracker = ref.read(activityTrackerProvider.notifier);
    final store = ref.read(localStoreProvider);
    _muted = store.getBool(LocalStore.kVoiceMuted);
    _streets = store.getMap(LocalStore.kActivityPrefs)?['streets'] as bool? ?? true;
    _awake(true);
    // Opened from a bookmark or a reload, with nothing to show.
    if (ref.read(activityTrackerProvider) == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go(Routes.home);
      });
    }
  }

  @override
  void dispose() {
    _counter?.cancel();
    _awake(false);
    super.dispose();
  }

  Future<void> _awake(bool on) async {
    try {
      await WakelockPlus.toggle(enable: on);
    } catch (e) {
      debugPrint('Wakelock skipped: $e');
    }
  }

  void _toggleVoice() {
    setState(() => _muted = !_muted);
    ref.read(localStoreProvider).putBool(LocalStore.kVoiceMuted, _muted);
  }

  void _toggleStreets() {
    setState(() => _streets = !_streets);
    final store = ref.read(localStoreProvider);
    store.putMap(LocalStore.kActivityPrefs, {
      ...?store.getMap(LocalStore.kActivityPrefs),
      'streets': _streets,
    });
  }

  void _countDown({bool withoutGps = false}) {
    if (_count != null) return;
    HapticFeedback.mediumImpact();
    setState(() => _count = 3);
    _counter = Timer.periodic(const Duration(seconds: 1), (t) {
      final next = _count! - 1;
      HapticFeedback.lightImpact();
      if (next > 0) {
        setState(() => _count = next);
        return;
      }
      t.cancel();
      setState(() => _count = null);
      HapticFeedback.heavyImpact();
      _tracker.begin(withoutGps: withoutGps);
    });
  }

  void _back() => context.canPop() ? context.pop() : context.go(Routes.home);

  Future<void> _finish(LiveActivity live) async {
    if (_ending) return;
    if (live.tooShort) {
      final drop = await _ask(
        title: 'Not much to save yet',
        body: live.gps
            ? 'Less than half a minute or fifty metres says very little. Keep going, or throw it away?'
            : 'Less than half a minute says very little. Keep going, or throw it away?',
        yes: 'Throw away',
        no: 'Keep going',
      );
      if (drop && mounted) {
        _back();
        await _tracker.discard();
      }
      return;
    }
    double? metres;
    if (!live.gps) {
      metres = await showDialog<double>(
        context: context,
        builder: (_) => _DistanceDialog(type: live.type),
      );
      if (metres == null || !mounted) return;
    }
    setState(() => _ending = true);
    final session = await _tracker.finish(distanceM: metres);
    if (!mounted) return;
    session == null
        ? context.go(Routes.home)
        : context.pushReplacement(Routes.activityDetail(session.id, fresh: true));
  }

  Future<void> _discard() async {
    final yes = await _ask(
      title: 'Delete this one?',
      body: 'The route and times so far will be gone for good.',
      yes: 'Delete',
      no: 'Keep it',
    );
    if (!yes || !mounted) return;
    _back();
    await _tracker.discard();
  }

  Future<bool> _ask({
    required String title,
    required String body,
    required String yes,
    required String no,
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: Text(no)),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(yes, style: TextStyle(color: AppColors.pinkInk)),
            ),
          ],
        ),
      ) ??
      false;

  @override
  Widget build(BuildContext context) {
    final live = ref.watch(activityTrackerProvider);
    if (live == null) return const Scaffold(body: SizedBox.shrink());

    final (bg, fg) = switch (live.phase) {
      ActivityPhase.ready => (AppColors.lime, AppColors.onAccent),
      ActivityPhase.recording => (AppColors.void0, AppColors.textHi),
      ActivityPhase.paused => (AppColors.pink, AppColors.onAccent),
    };
    final topIsDark = AppColors.isDark && (live.gps || live.phase == ActivityPhase.recording);

    final panel = AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      color: bg,
      child: _Panel(
        live: live,
        fg: fg,
        ending: _ending,
        onStart: _countDown,
        onWithoutGps: () => _countDown(withoutGps: true),
        onRetry: () => live.access == LocationAccess.denied || kIsWeb
            ? _tracker.findMe()
            : _tracker.openSettings(),
        onPause: _tracker.pause,
        onResume: _tracker.resume,
        onFinish: () => _finish(live),
        onDiscard: _discard,
      ),
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: topIsDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: PopScope(
        // Leaving a recording keeps it going; leaving before one cancels it.
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) unawaited(_tracker.leave());
        },
        child: Scaffold(
          backgroundColor: bg,
          body: Stack(
            children: [
              LayoutBuilder(
                builder: (context, box) {
                  if (!live.gps) return SizedBox.expand(child: panel);
                  final map = live.here == null && live.points.isEmpty
                      ? _Searching(live: live)
                      : RouteMap(
                          points: live.points,
                          here: live.here,
                          follow: true,
                          streets: _streets,
                        );
                  final wide = box.maxWidth > box.maxHeight && box.maxWidth >= 640;
                  return wide
                      ? Row(
                          children: [
                            Expanded(flex: 3, child: map),
                            Expanded(flex: 2, child: SizedBox.expand(child: panel)),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(child: map),
                            panel,
                          ],
                        );
                },
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(Gap.md),
                  child: Row(
                    children: [
                      GdIconButton(
                        icon: live.started ? Icons.expand_more_rounded : Icons.close_rounded,
                        tooltip: live.started ? 'Keep recording in the background' : 'Cancel',
                        size: 48,
                        onPressed: _back,
                      ),
                      const Spacer(),
                      if (live.gps) ...[
                        GdIconButton(
                          icon: _streets ? Icons.map_rounded : Icons.map_outlined,
                          tooltip: _streets ? 'Hide streets' : 'Show streets',
                          size: 48,
                          onPressed: _toggleStreets,
                        ),
                        Gap.w8,
                      ],
                      GdIconButton(
                        icon: _muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                        tooltip: _muted ? 'Turn voice on' : 'Turn voice off',
                        size: 48,
                        onPressed: _toggleVoice,
                      ),
                    ],
                  ),
                ),
              ),
              if (_count case final n?)
                Positioned.fill(
                  child: ColoredBox(
                    color: AppColors.lime,
                    child: Center(
                      child: Semantics(
                        liveRegion: true,
                        child: Text('$n', style: AppType.metric(190, c: AppColors.onAccent)),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Searching extends StatelessWidget {
  const _Searching({required this.live});

  final LiveActivity live;

  @override
  Widget build(BuildContext context) {
    final asking = live.access == LocationAccess.ready;
    return ColoredBox(
      color: AppColors.surface,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              asking ? Icons.satellite_alt_rounded : Icons.location_off_rounded,
              size: 40,
              color: AppColors.textMid,
            ),
            if (asking) ...[
              Gap.h16,
              SizedBox(
                width: 120,
                child: LinearProgressIndicator(
                  minHeight: 3,
                  color: AppColors.limeInk,
                  backgroundColor: AppColors.stroke,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({
    required this.live,
    required this.fg,
    required this.ending,
    required this.onStart,
    required this.onWithoutGps,
    required this.onRetry,
    required this.onPause,
    required this.onResume,
    required this.onFinish,
    required this.onDiscard,
  });

  final LiveActivity live;
  final Color fg;
  final bool ending;
  final VoidCallback onStart;
  final VoidCallback onWithoutGps;
  final VoidCallback onRetry;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final VoidCallback onFinish;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: !live.gps,
    child: Padding(
      padding: EdgeInsets.fromLTRB(Gap.xl, live.gps ? Gap.lg : 72, Gap.xl, Gap.lg),
      child: LayoutBuilder(
        builder: (context, box) {
          final content = live.started ? _numbers(context) : _ready(context);
          // Under the map the panel takes what it needs. Beside the map, or
          // with no map, it fills the side and must survive a short window.
          if (!box.hasBoundedHeight) return content;
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: content,
                ),
              ),
            ),
          );
        },
      ),
    ),
  );

  // ------------------------------------------------------------------- ready

  Widget _ready(BuildContext context) {
    final blocked = live.access != LocationAccess.ready;
    final found = live.signal == GpsSignal.good || live.signal == GpsSignal.weak;
    final canStart = found || !live.gps;
    final title = live.goal.isOpen ? live.type.label : '${live.goal.label} ${live.type.noun}';
    final line = switch ((live.access, live.signal)) {
      (LocationAccess.off, _) => 'Location is switched off on this phone.',
      (LocationAccess.blocked, _) => 'FORGE is not allowed to use your location.',
      (LocationAccess.denied, _) =>
        'FORGE needs your location to draw the route and measure distance. '
            'Your routes are saved only on this device.',
      (_, GpsSignal.off) =>
        'Your phone keeps the time. Type in the distance from the machine at the end.',
      (_, GpsSignal.searching) => 'Finding you. A clear view of the sky helps.',
      (_, GpsSignal.weak) =>
        (live.here?.accuracy ?? 0) > 300
            ? 'Only a rough position. Allow precise location for FORGE, or step outside.'
            : 'Weak signal. You can start, but the first metres may be off.',
      (_, GpsSignal.good) => 'Good signal. Ready when you are.',
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: AppType.display(38, c: fg, h: 0.95)),
        Gap.h8,
        Text(line, style: AppType.body(15, h: 1.4, c: fg)),
        Gap.h24,
        if (blocked)
          GdButton(
            label: live.access == LocationAccess.denied || kIsWeb
                ? 'Allow location'
                : 'Open phone settings',
            icon: Icons.my_location_rounded,
            style: GdButtonStyle.onAccent,
            expanded: true,
            onPressed: onRetry,
          )
        else
          GdButton(
            label: canStart ? 'Start' : 'Waiting for GPS',
            icon: canStart ? Icons.play_arrow_rounded : null,
            loading: !canStart,
            style: GdButtonStyle.onAccent,
            expanded: true,
            onPressed: canStart ? onStart : null,
          ),
        if (!canStart) ...[
          Gap.h8,
          Center(
            child: TextButton(
              onPressed: onWithoutGps,
              child: Text(
                'Start without GPS, time only',
                style: AppType.body(14, w: FontWeight.w700, c: fg),
              ),
            ),
          ),
        ],
      ],
    );
  }

  // ----------------------------------------------------------------- running

  Widget _numbers(BuildContext context) {
    final wheels = live.type.onWheels;
    final paused = live.phase == ActivityPhase.paused;
    final time = Fmt.clock(live.movingSec.floor());
    final String? status;
    if (paused) {
      status = 'Paused';
    } else if (!live.gps) {
      status = null;
    } else if (live.signal == GpsSignal.searching) {
      status = 'No signal. Distance catches up when it returns';
    } else if (live.still) {
      status = 'Standing still, so the clock is waiting';
    } else {
      status = live.signal == GpsSignal.weak ? 'Weak signal' : null;
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                status ?? live.type.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.body(14.5, w: FontWeight.w600, c: fg),
              ),
            ),
            HeartChip(color: fg),
          ],
        ),
        Gap.h4,
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(live.gps ? Fmt.km(live.distanceM) : time, style: AppType.metric(76, c: fg)),
              if (live.gps) ...[
                Gap.w8,
                Text(
                  'km',
                  style: AppType.body(20, w: FontWeight.w600, c: fg),
                ),
              ],
            ],
          ),
        ),
        // Without GPS the distance is only known at the end.
        if (!live.goal.isOpen && (live.gps || live.goal.kind == GoalKind.time)) ...[
          Gap.h8,
          _GoalBar(progress: live.goalProgress, label: live.goal.label, fg: fg, paused: paused),
        ],
        Gap.h16,
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (live.gps) ...[
              _Figure(value: time, label: 'Time', fg: fg),
              _Figure(
                value: wheels
                    ? Fmt.kmh(live.speed)
                    : Fmt.pace(live.speed <= 0.3 ? 0 : 1000 / live.speed),
                label: wheels ? 'km/h now' : 'Pace now',
                fg: fg,
              ),
              _Figure(
                value: wheels ? Fmt.kmh(live.averageSpeed) : Fmt.pace(live.secondsPerKm),
                label: 'Average',
                fg: fg,
              ),
            ],
            _Figure(value: Fmt.int0(live.kcal), label: 'kcal', fg: fg),
            if (live.gps && (wheels || live.type == ActivityType.hike))
              _Figure(value: '${live.climbM.round()}', label: 'm up', fg: fg),
          ],
        ),
        const SizedBox(height: 20),
        if (paused) ...[
          Row(
            children: [
              Expanded(
                child: GdButton(
                  label: 'Resume',
                  icon: Icons.play_arrow_rounded,
                  style: GdButtonStyle.onAccent,
                  expanded: true,
                  onPressed: ending ? null : onResume,
                ),
              ),
              Gap.w8,
              Expanded(
                child: GdButton(
                  label: 'Finish',
                  icon: Icons.flag_rounded,
                  style: GdButtonStyle.onAccent,
                  expanded: true,
                  loading: ending,
                  onPressed: onFinish,
                ),
              ),
            ],
          ),
          Center(
            child: TextButton(
              onPressed: ending ? null : onDiscard,
              child: Text(
                'Delete instead',
                style: AppType.body(14, w: FontWeight.w700, c: fg),
              ),
            ),
          ),
        ] else
          GdButton(
            label: 'Pause',
            icon: Icons.pause_rounded,
            accent: AppColors.pink,
            expanded: true,
            onPressed: onPause,
          ),
      ],
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.value, required this.label, required this.fg});

  final String value;
  final String label;
  final Color fg;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Padding(
      padding: const EdgeInsets.only(right: Gap.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: AppType.metric(24, c: fg)),
          ),
          Gap.h4,
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppType.body(12.5, c: fg),
          ),
        ],
      ),
    ),
  );
}

class _GoalBar extends StatelessWidget {
  const _GoalBar({
    required this.progress,
    required this.label,
    required this.fg,
    required this.paused,
  });

  final double progress;
  final String label;
  final Color fg;
  final bool paused;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: progress.clamp(0, 1),
            minHeight: 8,
            color: paused ? Colors.black : AppColors.limeInk,
            backgroundColor: paused ? Colors.black26 : AppColors.stroke,
          ),
        ),
      ),
      Gap.w12,
      Text(
        progress >= 1 ? '$label done' : '${(progress * 100).floor()}% of $label',
        style: AppType.body(13, w: FontWeight.w700, c: fg),
      ),
    ],
  );
}

class _DistanceDialog extends StatefulWidget {
  const _DistanceDialog({required this.type});

  final ActivityType type;

  @override
  State<_DistanceDialog> createState() => _DistanceDialogState();
}

class _DistanceDialogState extends State<_DistanceDialog> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  double? get _km {
    final v = double.tryParse(_text.text.trim().replaceAll(',', '.'));
    return v == null || v < 0 || v > 500 ? null : v;
  }

  void _save() => Navigator.pop(context, _km! * 1000);

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('How far did you go?'),
    content: TextField(
      controller: _text,
      autofocus: true,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: 'Distance',
        suffixText: 'km',
        helperText: widget.type.outdoor ? null : 'The machine shows it',
        errorText: _text.text.isEmpty || _km != null ? null : 'Enter kilometres, like 5.2',
      ),
      onChanged: (_) => setState(() {}),
      onSubmitted: (_) => _km == null ? null : _save(),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context, 0.0), child: const Text('Skip')),
      TextButton(onPressed: _km == null ? null : _save, child: const Text('Save')),
    ],
  );
}
