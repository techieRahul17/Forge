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

  static String water(int ml) =>
      ml >= 1000 ? '${dec1(ml / 1000)} L' : '$ml ml';
}
