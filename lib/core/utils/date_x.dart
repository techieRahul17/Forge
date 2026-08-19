import 'package:intl/intl.dart';

/// Day keys are `yyyy-MM-dd` in **local** time — every daily aggregate in the
/// app (diet, body logs, streaks) is bucketed by this string.
extension DateKeyX on DateTime {
  String get dayKey => DateFormat('yyyy-MM-dd').format(this);
  DateTime get startOfDay => DateTime(year, month, day);
  DateTime get startOfWeek => startOfDay.subtract(Duration(days: weekday - 1));

  bool isSameDay(DateTime other) =>
      year == other.year && month == other.month && day == other.day;
}

abstract final class Dates {
  static String keyFor(DateTime d) => d.dayKey;
  static String today() => DateTime.now().dayKey;

  static List<DateTime> lastNDays(int n, {DateTime? from}) {
    final end = (from ?? DateTime.now()).startOfDay;
    return List.generate(n, (i) => end.subtract(Duration(days: n - 1 - i)));
  }

  static String weekdayShort(int weekday) =>
      const ['M', 'T', 'W', 'T', 'F', 'S', 'S'][(weekday - 1) % 7];

  static String weekdayLabel(int weekday) =>
      const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][(weekday - 1) % 7];

  static String friendly(DateTime d) {
    final now = DateTime.now();
    if (d.isSameDay(now)) return 'Today';
    if (d.isSameDay(now.subtract(const Duration(days: 1)))) return 'Yesterday';
    if (d.isSameDay(now.add(const Duration(days: 1)))) return 'Tomorrow';
    return DateFormat('EEE, d MMM').format(d);
  }

  static String clock(DateTime d) => DateFormat('h:mm a').format(d);

  static String relative(DateTime d) {
    final diff = DateTime.now().difference(d);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return DateFormat('d MMM').format(d);
  }

  static String countdown(Duration d) {
    if (d.isNegative) return 'ended';
    if (d.inDays >= 1) return '${d.inDays}d ${d.inHours % 24}h left';
    if (d.inHours >= 1) return '${d.inHours}h ${d.inMinutes % 60}m left';
    return '${d.inMinutes}m left';
  }

  static String duration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes % 60;
    final s = d.inSeconds % 60;
    if (h > 0) return '${h}h ${m}m';
    if (m > 0) return '${m}m ${s}s';
    return '${s}s';
  }

  static String stopwatch(Duration d) {
    String two(int v) => v.toString().padLeft(2, '0');
    final h = d.inHours;
    final base = '${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}';
    return h > 0 ? '${two(h)}:$base' : base;
  }
}
