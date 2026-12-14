import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:universal_ble/universal_ble.dart';

import 'heart_rate_source.dart';

/// Heart rate over the standard Bluetooth service that nearly every strap
/// uses: Polar, Garmin, Wahoo, Coospo, Magene, and watches set to broadcast.
class BleHeartRate implements HeartRateSource {
  const BleHeartRate();

  static const _service = '0000180d-0000-1000-8000-00805f9b34fb';
  static const _measurement = '00002a37-0000-1000-8000-00805f9b34fb';

  @override
  bool get supported => true;

  @override
  bool get usesSystemPicker => kIsWeb;

  Future<void> _ready() async {
    if (!kIsWeb) {
      try {
        await UniversalBle.requestPermissions();
      } catch (e) {
        throw SensorException(SensorProblem.denied, '$e');
      }
    }
    switch (await UniversalBle.getBluetoothAvailabilityState()) {
      case AvailabilityState.unsupported:
        throw const SensorException(SensorProblem.unsupported);
      case AvailabilityState.unauthorized:
        throw const SensorException(SensorProblem.denied);
      case AvailabilityState.poweredOff:
        throw const SensorException(SensorProblem.bluetoothOff);
      default:
        break;
    }
  }

  @override
  Stream<List<HeartSensor>> scan() {
    final found = <String, HeartSensor>{};
    StreamSubscription<BleDevice>? results;
    late final StreamController<List<HeartSensor>> out;
    out = StreamController(
      onListen: () async {
        try {
          await _ready();
          results = UniversalBle.scanStream.listen((d) {
            final name = d.name?.trim() ?? '';
            final known = found[d.deviceId];
            if (known != null && (known.name == name || name.isEmpty)) return;
            found[d.deviceId] = HeartSensor(
              id: d.deviceId,
              name: name.isEmpty ? 'Heart rate sensor' : name,
            );
            if (!out.isClosed) out.add(found.values.toList());
          });
          await UniversalBle.startScan(scanFilter: ScanFilter(withServices: [_service]));
          // The sheet can be closed while the radio is still starting.
          if (out.isClosed || !out.hasListener) await UniversalBle.stopScan();
        } on SensorException catch (e) {
          if (!out.isClosed) out.addError(e);
        } catch (e) {
          if (!out.isClosed) out.addError(SensorException(SensorProblem.notFound, '$e'));
        }
      },
      onCancel: () async {
        await results?.cancel();
        try {
          await UniversalBle.stopScan();
        } catch (_) {
          // Nothing was scanning.
        }
      },
    );
    return out.stream;
  }

  @override
  Future<HeartSensor?> pick() async {
    await _ready();
    try {
      final d = await UniversalBle.requestDevice(
        scanFilter: ScanFilter(withServices: [_service]),
        platformConfig: PickerPlatformConfig(web: WebOptions(optionalServices: [_service])),
      );
      final name = d.name?.trim() ?? '';
      return HeartSensor(id: d.deviceId, name: name.isEmpty ? 'Heart rate sensor' : name);
    } catch (e) {
      debugPrint('Sensor picker closed: $e');
      return null;
    }
  }

  @override
  Stream<int?> listen(HeartSensor sensor) {
    final subs = <StreamSubscription<Object?>>[];
    var cancelled = false;
    late final StreamController<int?> out;

    void fail(SensorProblem problem, [Object? e]) {
      if (cancelled || out.isClosed) return;
      out.addError(SensorException(problem, '${e ?? ''}'));
      unawaited(out.close());
    }

    out = StreamController(
      onListen: () async {
        try {
          await _ready();
          if (cancelled) return;
          await UniversalBle.connect(sensor.id, timeout: const Duration(seconds: 15));
          if (cancelled) {
            await UniversalBle.disconnect(sensor.id);
            return;
          }
          subs
            ..add(
              UniversalBle.connectionStream(sensor.id).listen((up) {
                if (!up) fail(SensorProblem.dropped);
              }),
            )
            ..add(
              UniversalBle.characteristicValueStream(sensor.id, _measurement).listen((data) {
                if (!out.isClosed) out.add(parseHeartRate(data));
              }),
            );
          await UniversalBle.discoverServices(sensor.id);
          await UniversalBle.subscribeNotifications(sensor.id, _service, _measurement);
        } on SensorException catch (e) {
          fail(e.problem, e.detail);
        } catch (e) {
          fail(SensorProblem.notFound, e);
        }
      },
      onCancel: () async {
        cancelled = true;
        for (final s in subs) {
          await s.cancel();
        }
        try {
          await UniversalBle.disconnect(sensor.id);
        } catch (_) {
          // Already gone.
        }
      },
    );
    return out.stream;
  }
}
