import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../core/widgets/gd_card.dart';
import '../../../core/widgets/gd_stats.dart';
import '../../../data/models/health_day.dart';
import '../../../data/models/heart.dart';
import '../../../services/devices/heart_rate_source.dart';
import '../../profile/providers/profile_provider.dart';
import '../providers/health_provider.dart';
import '../providers/heart_provider.dart';

/// Watches, bands and heart-rate sensors.
class DevicesScreen extends ConsumerStatefulWidget {
  const DevicesScreen({super.key});

  @override
  ConsumerState<DevicesScreen> createState() => _DevicesScreenState();
}

class _DevicesScreenState extends ConsumerState<DevicesScreen> {
  late final HeartNotifier _heart;

  @override
  void initState() {
    super.initState();
    _heart = ref.read(heartProvider.notifier);
    Future.microtask(() {
      if (!mounted) return;
      // Connect while the page is open, so the person can see that it works.
      // A browser would ask again, so there it waits for a tap.
      if (!ref.read(heartSourceProvider).usesSystemPicker) _heart.connect();
      ref.read(healthLinkProvider.notifier).refresh();
    });
  }

  @override
  void dispose() {
    final heart = _heart;
    Future.microtask(heart.release);
    super.dispose();
  }

  Future<void> _findSensor() async {
    final source = ref.read(heartSourceProvider);
    if (!source.usesSystemPicker) {
      final picked = await showModalBottomSheet<HeartSensor>(
        context: context,
        useRootNavigator: true,
        useSafeArea: true,
        builder: (_) => const _ScanSheet(),
      );
      if (picked != null) await _heart.use(picked);
      return;
    }
    try {
      final picked = await source.pick();
      if (picked != null) await _heart.use(picked);
    } on SensorException {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('This browser has no Bluetooth. Try Chrome or Edge.')),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final heart = ref.watch(heartProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Devices')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.huge),
        children: [
          const GdSectionHeader(
            title: 'Heart-rate sensor',
            subtitle: 'Live beats and zones while you train',
          ),
          if (heart.sensor == null)
            GdCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Works with Bluetooth chest straps and armbands from Polar, Garmin, Wahoo, '
                    'Coospo and others, and with watches that can broadcast heart rate.',
                    style: AppType.body(14.5, h: 1.5, c: AppColors.textMid),
                  ),
                  Gap.h16,
                  GdButton(
                    label: 'Find a sensor',
                    icon: Icons.bluetooth_searching_rounded,
                    onPressed: _findSensor,
                  ),
                ],
              ),
            )
          else
            _SensorCard(heart: heart, onChange: _findSensor),
          Gap.h32,
          const _HealthSection(),
        ],
      ),
    );
  }
}

class _SensorCard extends ConsumerWidget {
  const _SensorCard({required this.heart, required this.onChange});

  final HeartState heart;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(heartProvider.notifier);
    final bpm = heart.bpm;
    final age = ref.watch(profileProvider.select((p) => p?.age)) ?? 30;
    final zone = bpm == null ? null : HeartMath.zone(bpm, HeartMath.maxFor(age));
    return GdCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(heart.sensor!.name, style: Theme.of(context).textTheme.titleLarge),
          Gap.h4,
          Text(heart.status, style: AppType.body(13.5, h: 1.4, c: AppColors.textMid)),
          if (bpm != null) ...[
            Gap.h16,
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _Pulse(bpm: bpm),
                Gap.w12,
                Text('$bpm', style: AppType.metric(56, c: AppColors.textHi)),
                Gap.w8,
                Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: Text(
                    'bpm, ${zone!.label.toLowerCase()}',
                    style: AppType.body(15, c: AppColors.textMid),
                  ),
                ),
              ],
            ),
          ],
          Gap.h16,
          Wrap(
            spacing: Gap.sm,
            runSpacing: Gap.sm,
            children: [
              if (heart.link == SensorLink.off)
                GdButton(label: 'Connect', compact: true, onPressed: notifier.connect),
              GdButton(
                label: 'Use another',
                style: GdButtonStyle.secondary,
                compact: true,
                onPressed: onChange,
              ),
              GdButton(
                label: 'Forget',
                style: GdButtonStyle.danger,
                compact: true,
                onPressed: notifier.forget,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A heart that beats at the measured rate.
class _Pulse extends StatefulWidget {
  const _Pulse({required this.bpm});

  final int bpm;

  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: _beat)..repeat(reverse: true);

  Duration get _beat => Duration(milliseconds: 30000 ~/ widget.bpm);

  @override
  void didUpdateWidget(_Pulse old) {
    super.didUpdateWidget(old);
    if (old.bpm != widget.bpm) {
      _c
        ..duration = _beat
        ..repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: ScaleTransition(
      scale: Tween(
        begin: 0.86,
        end: 1.08,
      ).animate(CurvedAnimation(parent: _c, curve: Curves.easeOut)),
      child: Icon(Icons.favorite_rounded, size: 34, color: AppColors.pinkInk),
    ),
  );
}

/// Sensors nearby, filling in as they are heard.
class _ScanSheet extends ConsumerStatefulWidget {
  const _ScanSheet();

  @override
  ConsumerState<_ScanSheet> createState() => _ScanSheetState();
}

class _ScanSheetState extends ConsumerState<_ScanSheet> {
  StreamSubscription<List<HeartSensor>>? _scan;
  List<HeartSensor> _found = const [];
  SensorProblem? _problem;

  @override
  void initState() {
    super.initState();
    _start();
  }

  void _start() {
    _problem = null;
    _scan = ref
        .read(heartSourceProvider)
        .scan()
        .listen(
          (list) => setState(() => _found = list),
          onError: (Object e) =>
              setState(() => _problem = e is SensorException ? e.problem : SensorProblem.notFound),
        );
  }

  @override
  void dispose() {
    unawaited(_scan?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final problem = _problem;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.xl, Gap.xl, Gap.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Sensors nearby', style: Theme.of(context).textTheme.headlineSmall),
          Gap.h8,
          Text(
            problem == null
                ? 'Put the sensor on first. Most only switch on against skin.'
                : HeartState(problem: problem).status,
            style: AppType.body(14, h: 1.45, c: AppColors.textMid),
          ),
          Gap.h16,
          if (problem != null)
            GdButton(
              label: 'Try again',
              expanded: true,
              onPressed: () => setState(() {
                unawaited(_scan?.cancel());
                _start();
              }),
            )
          else if (_found.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: Gap.xl),
              child: Center(child: CircularProgressIndicator()),
            )
          else
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final s in _found)
                    Padding(
                      padding: const EdgeInsets.only(bottom: Gap.sm),
                      child: GdCard(
                        elevated: true,
                        onTap: () => Navigator.pop(context, s),
                        child: Row(
                          children: [
                            Icon(Icons.favorite_rounded, color: AppColors.pinkInk, size: 20),
                            Gap.w12,
                            Expanded(
                              child: Text(s.name, style: Theme.of(context).textTheme.titleMedium),
                            ),
                          ],
                        ),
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

class _HealthSection extends ConsumerWidget {
  const _HealthSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(healthStoreProvider);
    final link = ref.watch(healthLinkProvider);
    final notifier = ref.read(healthLinkProvider.notifier);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GdSectionHeader(
          title: store.supported ? 'Watch, through ${store.name}' : 'Watch or fitness band',
          subtitle: 'Steps, sleep and heart rate from what you already wear',
        ),
        GdCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                !store.supported
                    ? 'Open FORGE on your phone to connect a watch. Apple Health and Health '
                          'Connect are only on phones.'
                    : link.linked
                    ? 'Connected. Finished workouts are saved to ${store.name}, and your coach '
                          'can see your sleep and steps.'
                    : 'One connection covers every watch that shares with ${store.name}: Apple '
                          'Watch, Garmin, Fitbit, Samsung, Wear OS, Oura and more. FORGE reads '
                          'steps, sleep and heart rate, and writes your workouts. It all stays on '
                          'this phone unless you ask the cloud coach a question.',
                style: AppType.body(14.5, h: 1.5, c: AppColors.textMid),
              ),
              if (link.message.isNotEmpty) ...[
                Gap.h12,
                Text(
                  link.message,
                  style: AppType.body(13.5, h: 1.4, w: FontWeight.w600, c: AppColors.pinkInk),
                ),
              ],
              if (store.supported) ...[
                Gap.h16,
                Wrap(
                  spacing: Gap.sm,
                  runSpacing: Gap.sm,
                  children: [
                    if (link.needsInstall)
                      GdButton(
                        label: 'Get Health Connect',
                        icon: Icons.download_rounded,
                        onPressed: notifier.install,
                      ),
                    if (!link.linked)
                      GdButton(
                        label: 'Connect ${store.name}',
                        icon: Icons.watch_rounded,
                        style: link.needsInstall ? GdButtonStyle.secondary : GdButtonStyle.primary,
                        loading: link.busy,
                        onPressed: notifier.connect,
                      )
                    else ...[
                      GdButton(
                        label: 'Refresh',
                        icon: Icons.refresh_rounded,
                        style: GdButtonStyle.secondary,
                        compact: true,
                        loading: link.busy,
                        onPressed: notifier.refresh,
                      ),
                      GdButton(
                        label: 'Disconnect',
                        style: GdButtonStyle.danger,
                        compact: true,
                        onPressed: notifier.disconnect,
                      ),
                    ],
                  ],
                ),
              ],
            ],
          ),
        ),
        if (link.linked) ...[
          Gap.h12,
          if (link.hasData)
            _HealthWeek(days: link.days)
          else if (!link.busy)
            Text(
              'Nothing in ${store.name} yet. Make sure your watch app is set to share with it.',
              style: AppType.body(13.5, h: 1.4, c: AppColors.textMid),
            ),
        ],
      ],
    );
  }
}

class _HealthWeek extends StatelessWidget {
  const _HealthWeek({required this.days});

  final List<HealthDay> days;

  @override
  Widget build(BuildContext context) {
    final today = days.last;
    Widget tile(String label, String? value) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value ?? 'No data', style: AppType.metric(value == null ? 16 : 22)),
          Text(label, style: AppType.body(13, c: AppColors.textMid)),
        ],
      ),
    );
    final most = days.fold(1, (m, d) => (d.steps ?? 0) > m ? d.steps! : m);
    return GdCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              tile('steps today', today.steps == null ? null : Fmt.int0(today.steps!)),
              tile('sleep', today.sleepLabel),
              tile('resting bpm', today.restingBpm?.toString()),
            ],
          ),
          Gap.h24,
          SizedBox(
            height: 72,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final d in days)
                  Expanded(
                    child: Semantics(
                      label: '${d.dayKey}: ${d.steps ?? 'no'} steps',
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        height: 4 + 68 * (d.steps ?? 0) / most,
                        decoration: BoxDecoration(
                          color: d == today ? AppColors.lime : AppColors.surfaceHi,
                          borderRadius: const BorderRadius.vertical(top: Radii.sm),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Gap.h8,
          Text('Steps, last seven days', style: AppType.body(13, c: AppColors.textMid)),
        ],
      ),
    );
  }
}
