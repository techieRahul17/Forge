import 'dart:typed_data';

/// A chest strap, armband or watch that broadcasts heart rate.
class HeartSensor {
  const HeartSensor({required this.id, required this.name});

  final String id;
  final String name;

  Map<String, dynamic> toJson() => {'id': id, 'name': name};

  static HeartSensor? fromJson(Map<String, dynamic>? j) =>
      j == null ? null : HeartSensor(id: j['id'] as String, name: j['name'] as String);
}

enum SensorProblem { bluetoothOff, denied, notFound, dropped, unsupported }

class SensorException implements Exception {
  const SensorException(this.problem, [this.detail = '']);

  final SensorProblem problem;
  final String detail;

  @override
  String toString() => 'SensorException(${problem.name}): $detail';
}

/// Where live heart rate comes from. The app only talks to this, so tests and
/// previews can stand in for a strap.
abstract interface class HeartRateSource {
  /// False where the platform has no Bluetooth at all.
  bool get supported;

  /// True in a browser, which shows its own list instead of letting the app
  /// scan.
  bool get usesSystemPicker;

  /// Sensors nearby, as a list that grows. Cancel to stop scanning.
  Stream<List<HeartSensor>> scan();

  /// Opens the browser's list. Null when the person closes it.
  Future<HeartSensor?> pick();

  /// Connects and reports beats per minute until cancelled. Ends with a
  /// [SensorException] when the link fails. Null means connected, but not
  /// touching skin.
  Stream<int?> listen(HeartSensor sensor);
}

/// Reads one Heart Rate Measurement, Bluetooth characteristic 0x2A37.
///
/// Bit 0 of the first byte says whether the rate takes one byte or two. Bits 1
/// and 2 say whether the sensor can tell that it is being worn, and if it is.
/// Returns null when there is nothing to trust.
int? parseHeartRate(Uint8List data) {
  if (data.length < 2) return null;
  final flags = data[0];
  final wide = flags & 0x01 != 0;
  if (wide && data.length < 3) return null;
  final knowsContact = flags & 0x04 != 0;
  final contact = flags & 0x02 != 0;
  if (knowsContact && !contact) return null;
  final bpm = wide ? data[1] | data[2] << 8 : data[1];
  return bpm >= 25 && bpm <= 250 ? bpm : null;
}
