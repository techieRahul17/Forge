import 'package:intl/intl.dart';

/// Number formatting used across metric tiles. Kept in one place so a
/// "12,480 kg" on the home screen looks identical to the one in a story card.
abstract final class Fmt {
  static final _thousands = NumberFormat('#,##0');
  static final _oneDp = NumberFormat('#,##0.0');

  static String int0(num v) => _thousands.format(v.round());

  static String dec1(num v) => _oneDp.format(v);

  /// Big numbers get abbreviated so they never wrap inside a tile.
  static String compact(num v) {
    final a = v.abs();
    if (a >= 1000000) return '${_oneDp.format(v / 1000000)}M';
    if (a >= 10000) return '${_oneDp.format(v / 1000)}k';
    return _thousands.format(v.round());
  }

  static String kg(num v, {bool compactStyle = false}) =>
      '${compactStyle ? compact(v) : int0(v)} kg';

  static String kcal(num v) => '${int0(v)} kcal';

  static String grams(num v) => '${v.round()} g';

  static String pct(num v) => '${v.round()}%';

  static String weight(num v) => '${dec1(v)} kg';

  static String signed(num v, {int decimals = 1}) {
    final s = decimals == 0 ? int0(v.abs()) : dec1(v.abs());
    if (v > 0) return '+$s';
    if (v < 0) return '-$s';
    return s;
  }

  /// Metres as "5.23". Two places, because ten metres matter on a run.
  static String km(num metres) =>
      metres >= 99950 ? _oneDp.format(metres / 1000) : (metres / 1000).toStringAsFixed(2);

  /// Seconds per kilometre as "5:42", or a dash when there is no pace.
  static String pace(num secondsPerKm) {
    if (secondsPerKm <= 0 || secondsPerKm > 3600 || !secondsPerKm.isFinite) return '-:--';
    final s = secondsPerKm.round();
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  /// Metres a second as km/h.
  static String kmh(num speed) => (speed * 3.6).toStringAsFixed(1);

  /// "42:07", or "1:02:07" past the hour.
  static String clock(num seconds) {
    final s = seconds.round();
    String two(int v) => v.toString().padLeft(2, '0');
    return s >= 3600
        ? '${s ~/ 3600}:${two(s ~/ 60 % 60)}:${two(s % 60)}'
        : '${s ~/ 60}:${two(s % 60)}';
  }

  static String water(int ml) => ml >= 1000 ? '${dec1(ml / 1000)} L' : '$ml ml';
}
