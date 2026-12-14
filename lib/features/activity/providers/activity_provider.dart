import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/utils/calorie_math.dart';
import '../../../core/utils/date_x.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/activity.dart';
import '../../../data/models/workout.dart';
import '../../../data/repositories/local_store.dart';
import '../../../services/location/location_source.dart';
import '../../../services/location/track_recorder.dart';
import '../../../services/voice/voice_coach.dart';
import '../../devices/providers/health_provider.dart';
import '../../devices/providers/heart_provider.dart';
import '../../profile/providers/profile_provider.dart';
import '../../workout/providers/workout_provider.dart';

final locationSourceProvider = Provider<LocationSource>((ref) => const PhoneLocation());

/// The clock, so tests can run an hour in a millisecond.
final nowProvider = Provider<DateTime Function()>((ref) => DateTime.now);

enum ActivityPhase { ready, recording, paused }

enum GpsSignal { off, searching, weak, good }

/// One look at the activity in progress. Replaced every second.
class LiveActivity {
  const LiveActivity({
    required this.id,
    required this.type,
    required this.goal,
    required this.phase,
    this.gps = true,
    this.access = LocationAccess.ready,
    this.signal = GpsSignal.searching,
    this.here,
    this.points = const [],
    this.distanceM = 0,
    this.movingSec = 0,
    this.speed = 0,
    this.climbM = 0,
    this.kcal = 0,
    this.still = false,
  });

  final String id;
  final ActivityType type;
  final ActivityGoal goal;
  final ActivityPhase phase;

  /// False when only time is recorded.
  final bool gps;
  final LocationAccess access;
  final GpsSignal signal;

  /// The latest fix, counted or not.
  final GpsFix? here;

  /// The same growing list every time: compare lengths, not identity.
  final List<TrackPoint> points;
  final double distanceM;
  final double movingSec;

  /// Metres a second, right now.
  final double speed;
  final double climbM;
  final double kcal;

  /// Waiting at a light. The clock stops by itself.
  final bool still;

  bool get started => phase != ActivityPhase.ready;
  double get secondsPerKm => distanceM < 20 ? 0 : movingSec / distanceM * 1000;
  double get averageSpeed => movingSec <= 0 ? 0 : distanceM / movingSec;
  double get goalProgress => goal.progress(distanceM: distanceM, seconds: movingSec);

  /// Too little to be worth keeping.
  bool get tooShort => movingSec < 30 || (gps && distanceM < 50);
}

/// Records one activity from "find me" to history.
///
/// It lives above the screens, so leaving the live screen or switching the
/// phone off never stops a run. Every few points go to disk, so a crash loses
/// seconds and not the route.
class ActivityTracker extends StateNotifier<LiveActivity?> {
  ActivityTracker(this._ref, this._source, this._store) : super(null) {
    _restore();
  }

  final Ref _ref;
  final LocationSource _source;
  final LocalStore _store;

  late TrackRecorder _rec;
  DateTime? _startedAt;
  StreamSubscription<GpsFix>? _fixes;
  Timer? _tick;
  GpsFix? _here;
  DateTime? _heardAt;
  LocationAccess _access = LocationAccess.ready;

  int _spokenKm = 0;
  bool _halfway = false;
  bool _goalDone = false;

  /// Points asked to be saved, and points safely on disk.
  int _saved = 0;
  int _written = 0;
  bool _saveAll = false;
  bool _saveQueued = false;
  bool _ending = false;
  Future<void> _saving = Future.value();

  static const _chunk = 200;

  DateTime get _now => _ref.read(nowProvider)();
  double get _weight => _ref.read(profileProvider)?.weightKg ?? 75;

  // ------------------------------------------------------------------ set up

  /// Opens the live screen's "ready" state and starts looking for satellites.
  Future<void> prepare(ActivityType type, ActivityGoal goal) async {
    if (state?.started ?? false) return;
    await _stopListening();
    _rec = TrackRecorder(type, gps: type.outdoor);
    _startedAt = null;
    _here = null;
    _heardAt = null;
    _access = LocationAccess.ready;
    _spokenKm = 0;
    _halfway = _goalDone = false;
    _saved = _written = 0;
    _ending = false;
    state = LiveActivity(
      id: const Uuid().v4(),
      type: type,
      goal: goal,
      phase: ActivityPhase.ready,
      gps: type.outdoor,
      signal: type.outdoor ? GpsSignal.searching : GpsSignal.off,
    );
    unawaited(
      _store.putMap(LocalStore.kActivityPrefs, {
        ...?_store.getMap(LocalStore.kActivityPrefs),
        'type': type.name,
        'goal': goal.toJson(),
      }),
    );
    if (type.outdoor) await findMe();
  }

  Future<void> findMe() async {
    final id = state?.id;
    if (id == null) return;
    try {
      _access = await _source.request();
    } catch (e) {
      debugPrint('Location request failed: $e');
      _access = LocationAccess.denied;
    }
    if (!mounted || state?.id != id) return;
    if (_access == LocationAccess.ready) await _listen();
    _show();
  }

  Future<void> openSettings() => _source.openSettings(_access);

  /// Backs out before anything was recorded.
  Future<void> leave() async {
    if (state?.started ?? true) return;
    await _stopListening();
    if (mounted) state = null;
  }

  Future<void> _listen() async {
    final live = state;
    if (live == null || _fixes != null) return;
    _fixes = _source
        .listen(title: '${live.type.label} in progress')
        .listen(
          _onFix,
          onError: (Object e) {
            debugPrint('GPS stream stopped: $e');
            unawaited(_fixes?.cancel());
            _fixes = null;
            _here = null;
            _heardAt = null;
            if (!mounted) return;
            // Browsers ask at this point and not before, so a refusal lands
            // here. Anything else is a dropped signal: keep trying.
            _show();
            Timer(const Duration(seconds: 3), () async {
              if (!mounted || state?.id != live.id || _fixes != null) return;
              await findMe();
            });
          },
          cancelOnError: true,
        );
  }

  Future<void> _stopListening() async {
    _tick?.cancel();
    _tick = null;
    final f = _fixes;
    _fixes = null;
    await f?.cancel();
  }

  // --------------------------------------------------------------- recording

  /// Starts the clock. With [withoutGps] only time is recorded.
  Future<void> begin({bool withoutGps = false}) async {
    final live = state;
    if (live == null || live.started) return;
    if (withoutGps && _rec.gps) {
      await _stopListening();
      _rec = TrackRecorder(live.type, gps: false);
      _here = null;
    }
    _startedAt = _now;
    _run();
    _say(
      live.goal.isOpen
          ? '${live.type.label} started'
          : '${live.type.label} started. ${live.goal.label.replaceAll('km', 'kilometres').replaceAll('min', 'minutes')} to go.',
    );
  }

  void _run() {
    final now = _now;
    _rec.start(now);
    // The fix on screen is where this starts, unless it has gone stale.
    if (_here case final h? when _heardAt != null && now.difference(_heardAt!).inSeconds < 5) {
      _rec.add(GpsFix(lat: h.lat, lng: h.lng, at: now, accuracy: h.accuracy, altitude: h.altitude));
    }
    _ref.read(heartProvider.notifier).begin(state!.id);
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
    _show(phase: ActivityPhase.recording);
    unawaited(_save(all: true));
  }

  void pause() {
    if (state?.phase != ActivityPhase.recording) return;
    _rec.pause(_now);
    _tick?.cancel();
    _tick = null;
    _show(phase: ActivityPhase.paused);
    unawaited(_save(all: true));
    _say('Paused');
  }

  Future<void> resume() async {
    if (state?.phase != ActivityPhase.paused) return;
    _run();
    _say('Resumed');
    if (_rec.gps && _fixes == null) await findMe();
  }

  void _onFix(GpsFix f) {
    _here = f;
    _heardAt = _now;
    if (_rec.add(f, bpm: _ref.read(heartProvider).bpm)) {
      _announce();
      if (_rec.points.length - _saved >= 10) unawaited(_save());
    }
    _show();
  }

  void _onTick() {
    _announce();
    _show();
  }

  void _show({ActivityPhase? phase}) {
    final live = state;
    if (live == null || !mounted) return;
    final now = _now;
    final moving = _rec.movingAt(now);
    state = LiveActivity(
      id: live.id,
      type: live.type,
      goal: live.goal,
      phase: phase ?? live.phase,
      gps: _rec.gps,
      access: _access,
      signal: _signal(now),
      here: _here,
      points: _rec.points,
      distanceM: _rec.distance,
      movingSec: moving,
      speed: _rec.speedAt(now),
      climbM: _rec.climb,
      kcal: _kcal(_rec.distance, moving),
      still: _rec.stillAt(now),
    );
  }

  double _kcal(double metres, double seconds) => _rec.gps || metres > 0
      ? TrackMath.kcal(
          type: _rec.type,
          metres: metres,
          seconds: seconds,
          climb: _rec.climb,
          weightKg: _weight,
        )
      // No distance yet, so assume an ordinary effort for the time spent.
      : CalorieMath.kcalPerMinute(_rec.type.onWheels ? 7 : (_rec.type.running ? 9 : 4), _weight) *
            seconds /
            60;

  GpsSignal _signal(DateTime now) {
    if (!_rec.gps) return GpsSignal.off;
    final h = _here, at = _heardAt;
    if (h == null || at == null || now.difference(at).inSeconds > 15) return GpsSignal.searching;
    return h.accuracy <= 20 ? GpsSignal.good : GpsSignal.weak;
  }

  // ------------------------------------------------------------------- voice

  void _say(String line) {
    final voice = _ref.read(voiceCoachProvider)..muted = _store.getBool(LocalStore.kVoiceMuted);
    unawaited(voice.say(line));
  }

  /// Every kilometre on foot and every fifth on a bike, then half-way and done.
  void _announce() {
    final live = state;
    if (live == null) return;
    final lines = <String>[];
    final every = live.type.onWheels ? 5 : 1;
    final km = _rec.distance ~/ 1000;
    if (km ~/ every > _spokenKm ~/ every && km > 0) {
      _spokenKm = km;
      lines.add('$km ${km == 1 ? 'kilometre' : 'kilometres'}.');
      if (live.type.onWheels) {
        final avg = _rec.distance / _rec.movingAt(_now);
        lines.add('Average ${(avg * 3.6).round()} kilometres an hour.');
      } else {
        final splits = TrackMath.splits(_rec.points).where((s) => s.full);
        if (splits.isNotEmpty) lines.add('Last one, ${_spoken(splits.last.secondsPerKm)}.');
        if (km > 1) {
          lines.add('Average ${_spoken(_rec.movingAt(_now) / _rec.distance * 1000)}.');
        }
      }
    }
    final progress = live.goal.progress(distanceM: _rec.distance, seconds: _rec.movingAt(_now));
    if (!_goalDone && progress >= 1) {
      _goalDone = _halfway = true;
      lines.add('That is your goal. Well done.');
    } else if (!_halfway && progress >= 0.5) {
      _halfway = true;
      lines.add('Halfway.');
    }
    if (lines.isNotEmpty) _say(lines.join(' '));
  }

  static String _spoken(double seconds) {
    final s = seconds.round(), m = s ~/ 60, r = s % 60;
    return '$m ${m == 1 ? 'minute' : 'minutes'}${r == 0 ? '' : ' $r'}';
  }

  // ------------------------------------------------------------------ ending

  /// Files the activity into history. [distanceM] is what the treadmill said,
  /// for activities with no GPS.
  Future<WorkoutSession?> finish({double? distanceM}) async {
    final live = state;
    final started = _startedAt;
    if (live == null || started == null) return null;
    final now = _now;
    _rec.pause(now);
    await _stopListening();

    final type = live.type;
    final distance = _rec.gps ? _rec.distance : (distanceM ?? 0);
    final moving = _rec.movingAt(now);
    final points = _rec.points;
    final session = WorkoutSession(
      id: live.id,
      routineId: '',
      title: titleFor(type, started),
      startedAt: started,
      endedAt: now,
      logs: [
        ExerciseLog(
          exerciseId: type.exerciseId,
          sets: [],
          durationMin: (moving / 60).round().clamp(1, 24 * 60),
        ),
      ],
      heart: _ref.read(heartProvider.notifier).end(),
      activity: ActivitySummary(
        type: type,
        distanceM: distance,
        movingSec: moving.round(),
        climbM: _rec.climb,
        splits: TrackMath.splits(points),
        bests: type.outdoor && _rec.gps ? TrackMath.bests(points) : const {},
        outline: TrackMath.outline(points),
        kcal: _kcal(distance, moving),
        goal: live.goal,
      ),
    );
    final profile = _ref.read(profileProvider);
    session.caloriesBurned = CalorieMath.bestForSession(session, profile);

    if (points.length > 1) {
      await _store.putMap(
        '${LocalStore.kTracks}${session.id}',
        TrackCodec.encode(TrackMath.thin(points)),
      );
    }
    final health = _ref.read(healthLinkProvider.notifier);
    if (session.heart == null) {
      await health.readHeart(session).timeout(const Duration(seconds: 3), onTimeout: () => false);
    }
    await _ref.read(sessionsProvider.notifier).save(session);
    await _clearSaved();
    if (mounted) state = null;
    unawaited(health.share(session));
    return session;
  }

  Future<void> discard() async {
    await _stopListening();
    _ref.read(heartProvider.notifier).end();
    await _clearSaved();
    if (mounted) state = null;
  }

  static String titleFor(ActivityType type, DateTime at) {
    final part = switch (at.hour) {
      < 5 => 'Night',
      < 12 => 'Morning',
      < 17 => 'Afternoon',
      < 21 => 'Evening',
      _ => 'Night',
    };
    return '$part ${type.noun}';
  }

  // ------------------------------------------------------------ crash safety

  /// The track goes to disk in pieces and only the last piece is rewritten, so
  /// a three-hour ride costs no more per save than a short walk.
  ///
  /// Saves run one at a time, and a save asked for while another is waiting is
  /// covered by that one.
  Future<void> _save({bool all = false}) {
    _saveAll |= all;
    _saved = _rec.points.length;
    if (_saveQueued) return _saving;
    _saveQueued = true;
    return _saving = _saving.then((_) async {
      _saveQueued = false;
      try {
        await _write();
      } catch (e) {
        debugPrint('Activity not saved yet: $e');
      }
    });
  }

  Future<void> _write() async {
    if (!mounted) return;
    final live = state;
    final started = _startedAt;
    if (live == null || started == null || _ending) return;
    final now = _now;
    final points = _rec.points;
    final count = points.length;
    final first = _saveAll ? 0 : _written ~/ _chunk;
    _saveAll = false;
    final meta = {
      'id': live.id,
      'type': live.type.name,
      'goal': live.goal.toJson(),
      'gps': _rec.gps,
      'startedAt': started.toIso8601String(),
      'active': _rec.activeAt(now),
      'moving': _rec.movingAt(now),
      'distance': _rec.distance,
      'climb': _rec.climb,
      'points': count,
    };
    final pieces = {
      for (var i = first; i * _chunk < count; i++)
        '${LocalStore.kLivePoints}$i': TrackCodec.encode(
          points.sublist(i * _chunk, math.min((i + 1) * _chunk, count)),
        ),
    };
    for (final e in pieces.entries) {
      await _store.putMap(e.key, e.value);
    }
    // Last, so a crash part-way leaves the previous totals and their points.
    await _store.putMap(LocalStore.kLiveActivity, meta);
    _written = count;
  }

  Future<void> _clearSaved() async {
    _ending = true;
    await _saving;
    await _store.deleteAll([LocalStore.kLiveActivity, ..._store.keysWith(LocalStore.kLivePoints)]);
  }

  /// Comes back paused after a crash, so nothing is recorded behind anybody's
  /// back, and one tap carries on.
  void _restore() {
    final j = _store.getMap(LocalStore.kLiveActivity);
    final at = DateTime.tryParse(j?['startedAt'] as String? ?? '');
    if (j == null || at == null) return;
    final type = ActivityType.values.asNameMap()[j['type']] ?? ActivityType.run;
    final count = (j['points'] as num?)?.toInt() ?? 0;
    final points = [
      for (var i = 0; i * _chunk < count; i++)
        ...TrackCodec.decode(_store.getMap('${LocalStore.kLivePoints}$i')),
    ].take(count).toList();
    double read(String key) => (j[key] as num?)?.toDouble() ?? 0;
    _rec = TrackRecorder(
      type,
      gps: j['gps'] as bool? ?? true,
      points: points,
      active: read('active'),
      moving: read('moving'),
      distance: read('distance'),
      climb: read('climb'),
    );
    _startedAt = at;
    _saved = _written = points.length;
    _spokenKm = _rec.distance ~/ 1000;
    final goal = ActivityGoal.fromJson(j['goal'] as Map?);
    final done = goal.progress(distanceM: _rec.distance, seconds: read('moving'));
    _halfway = done >= 0.5;
    _goalDone = done >= 1;
    state = LiveActivity(
      id: j['id'] as String,
      type: type,
      goal: goal,
      phase: ActivityPhase.paused,
      gps: _rec.gps,
      signal: _rec.gps ? GpsSignal.searching : GpsSignal.off,
      points: _rec.points,
      distanceM: _rec.distance,
      movingSec: read('moving'),
      climbM: _rec.climb,
      kcal: _kcal(_rec.distance, read('moving')),
    );
  }

  @override
  void dispose() {
    unawaited(_stopListening());
    super.dispose();
  }
}

final activityTrackerProvider = StateNotifierProvider<ActivityTracker, LiveActivity?>(
  (ref) => ActivityTracker(ref, ref.watch(locationSourceProvider), ref.watch(localStoreProvider)),
);

// ------------------------------------------------------------------- history

/// Runs, walks and rides, newest first.
final activitiesProvider = Provider<List<WorkoutSession>>(
  (ref) => [
    for (final s in ref.watch(sessionsProvider))
      if (s.isFinished && s.activity != null) s,
  ],
);

final trackProvider = Provider.autoDispose.family<List<TrackPoint>, String>(
  (ref, id) => TrackCodec.decode(ref.watch(localStoreProvider).getMap('${LocalStore.kTracks}$id')),
);

typedef ActivityWeek = ({
  List<double> metres,
  int count,
  double total,
  int movingSec,
  double before,
});

/// This week by day, Monday first, and the total for the week before it.
final activityWeekProvider = Provider<ActivityWeek>((ref) {
  final monday = DateTime.now().startOfWeek;
  final lastMonday = DateTime(monday.year, monday.month, monday.day - 7);
  final days = List<double>.filled(7, 0);
  var count = 0, moving = 0;
  var before = 0.0;
  for (final s in ref.watch(activitiesProvider)) {
    final a = s.activity!;
    if (!s.startedAt.isBefore(monday)) {
      days[s.startedAt.weekday - 1] += a.distanceM;
      count++;
      moving += a.movingSec;
    } else if (!s.startedAt.isBefore(lastMonday)) {
      before += a.distanceM;
    }
  }
  return (
    metres: days,
    count: count,
    total: days.fold(0.0, (a, b) => a + b),
    movingSec: moving,
    before: before,
  );
});

typedef ActivityRecord = ({String label, String value, WorkoutSession session});

/// Best times on foot, then the longest of each kind.
List<ActivityRecord> activityRecords(List<WorkoutSession> all) {
  final out = <ActivityRecord>[];
  for (final e in TrackMath.efforts.entries) {
    WorkoutSession? best;
    for (final s in all) {
      final t = s.activity!.type == ActivityType.run ? s.activity!.bests[e.key] : null;
      if (t != null && (best == null || t < best.activity!.bests[e.key]!)) best = s;
    }
    if (best != null) {
      out.add((
        label: 'Fastest ${e.value.replaceFirst(RegExp('^[A-Z]'), e.value[0].toLowerCase())}',
        value: Fmt.clock(best.activity!.bests[e.key]!),
        session: best,
      ));
    }
  }
  for (final (type, label) in const [
    (ActivityType.run, 'Longest run'),
    (ActivityType.ride, 'Longest ride'),
    (ActivityType.walk, 'Longest walk'),
    (ActivityType.hike, 'Longest hike'),
  ]) {
    WorkoutSession? best;
    for (final s in all) {
      if (s.activity!.type != type || s.activity!.distanceM < 100) continue;
      if (best == null || s.activity!.distanceM > best.activity!.distanceM) best = s;
    }
    if (best != null) {
      out.add((label: label, value: '${Fmt.km(best.activity!.distanceM)} km', session: best));
    }
  }
  return out;
}

final activityRecordsProvider = Provider<List<ActivityRecord>>(
  (ref) => activityRecords(ref.watch(activitiesProvider)),
);

/// Records [session] took from an earlier activity. A first run beats nobody,
/// so it sets baselines and not records.
List<ActivityRecord> recordsBrokenBy(WorkoutSession session, List<WorkoutSession> all) {
  final earlier = [
    for (final s in all)
      if (s.startedAt.isBefore(session.startedAt)) s,
  ];
  final had = {for (final r in activityRecords(earlier)) r.label};
  return [
    for (final r in activityRecords([...earlier, session]))
      if (r.session.id == session.id && had.contains(r.label)) r,
  ];
}
