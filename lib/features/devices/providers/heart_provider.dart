import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../../../data/models/heart.dart';
import '../../../data/repositories/local_store.dart';
import '../../../services/devices/ble_heart_rate.dart';
import '../../../services/devices/heart_rate_source.dart';
import '../../../services/devices/heart_recorder.dart';
import '../../profile/providers/profile_provider.dart';

final heartSourceProvider = Provider<HeartRateSource>((ref) => const BleHeartRate());

enum SensorLink { off, connecting, live, retrying }

class HeartState {
  const HeartState({this.sensor, this.link = SensorLink.off, this.bpm, this.problem});

  /// The sensor to use, remembered between workouts.
  final HeartSensor? sensor;
  final SensorLink link;

  /// Null until the first reading, or while the sensor is not on skin.
  final int? bpm;
  final SensorProblem? problem;

  String get status => switch ((link, problem)) {
    (SensorLink.live, _) when bpm == null => 'Connected. Waiting for your pulse',
    (SensorLink.live, _) => 'Connected',
    (SensorLink.connecting, _) => 'Connecting',
    (_, SensorProblem.bluetoothOff) => 'Turn Bluetooth on to connect',
    (_, SensorProblem.denied) => 'Allow Bluetooth for FORGE in your phone settings',
    (_, SensorProblem.unsupported) => 'This device has no Bluetooth',
    (SensorLink.retrying, _) => 'Signal lost. Trying again',
    (_, SensorProblem.notFound || SensorProblem.dropped) =>
      'Not found. Wear it, wet the strap, and close other apps using it',
    _ => 'Connects when you start a workout',
  };
}

/// Live heart rate from a Bluetooth sensor.
///
/// The radio is only on during a workout or while the devices screen is open.
/// A dropped link is retried, and whatever was recorded before it is kept.
class HeartNotifier extends StateNotifier<HeartState> {
  HeartNotifier(this._ref, this._source, this._local)
    : super(HeartState(sensor: HeartSensor.fromJson(_local.getMap(LocalStore.kHeartSensor))));

  final Ref _ref;
  final HeartRateSource _source;
  final LocalStore _local;

  StreamSubscription<int?>? _beats;
  Timer? _retry;
  int _tries = 0;
  String? _workout;
  HeartRecorder? _recorder;

  static const _maxTries = 12;

  Future<void> use(HeartSensor sensor) async {
    await _close();
    state = HeartState(sensor: sensor);
    await _local.putMap(LocalStore.kHeartSensor, sensor.toJson());
    connect();
  }

  Future<void> forget() async {
    await _close();
    state = const HeartState();
    await _local.delete(LocalStore.kHeartSensor);
  }

  void connect() {
    final sensor = state.sensor;
    if (sensor == null || _beats != null) return;
    _retry?.cancel();
    state = HeartState(
      sensor: sensor,
      link: _tries == 0 ? SensorLink.connecting : SensorLink.retrying,
    );
    _beats = _source
        .listen(sensor)
        .listen(
          (bpm) {
            _tries = 0;
            if (bpm == null) {
              _recorder?.breakHere();
            } else {
              _recorder?.add(bpm, DateTime.now());
            }
            state = HeartState(sensor: sensor, link: SensorLink.live, bpm: bpm);
          },
          onError: (Object e) => _lost(e is SensorException ? e.problem : SensorProblem.dropped),
          cancelOnError: true,
        );
  }

  void _lost(SensorProblem problem) {
    unawaited(_beats?.cancel());
    _beats = null;
    _recorder?.breakHere();
    final hopeless =
        problem == SensorProblem.denied ||
        problem == SensorProblem.unsupported ||
        // A browser asks the person again, so never do it behind their back.
        _source.usesSystemPicker ||
        ++_tries > _maxTries;
    if (hopeless || !mounted) {
      _tries = 0;
      if (mounted) state = HeartState(sensor: state.sensor, problem: problem);
      return;
    }
    state = HeartState(sensor: state.sensor, link: SensorLink.retrying, problem: problem);
    _retry = Timer(Duration(seconds: (_tries * 2).clamp(2, 15)), connect);
  }

  /// Turns the radio off, unless a workout is using it.
  void release() {
    if (_workout != null) return;
    unawaited(_close());
    state = HeartState(sensor: state.sensor);
  }

  Future<void> _close() async {
    _retry?.cancel();
    _tries = 0;
    final beats = _beats;
    _beats = null;
    await beats?.cancel();
  }

  // ---------------------------------------------------------------- workouts

  /// Starts recording for a workout. Safe to call again for the same one.
  void begin(String workoutId) {
    if (_workout != workoutId) {
      final profile = _ref.read(profileProvider);
      _workout = workoutId;
      _recorder = profile == null ? null : HeartRecorder(profile);
    }
    connect();
  }

  /// Ends the recording and returns what it heard, or null if too little.
  HeartSummary? end() {
    final summary = _recorder?.summary(state.sensor?.name ?? '');
    _workout = null;
    _recorder = null;
    release();
    return summary;
  }

  @override
  void dispose() {
    unawaited(_close());
    super.dispose();
  }
}

final heartProvider = StateNotifierProvider<HeartNotifier, HeartState>(
  (ref) => HeartNotifier(ref, ref.watch(heartSourceProvider), ref.watch(localStoreProvider)),
);
