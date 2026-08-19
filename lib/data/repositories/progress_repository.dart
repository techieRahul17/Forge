import '../../core/utils/date_x.dart';
import '../models/progress.dart';
import 'local_store.dart';

class ProgressRepository {
  ProgressRepository(this._store);
  final LocalStore _store;

  List<BodyLog> loadLogs() {
    final list = _store.getList(LocalStore.kBodyLogs).map(BodyLog.fromJson).toList();
    list.sort((a, b) => a.dayKey.compareTo(b.dayKey));
    return list;
  }

  Future<void> saveLogs(List<BodyLog> logs) =>
      _store.putList(LocalStore.kBodyLogs, logs.map((l) => l.toJson()).toList());

  /// One weigh-in per day — logging again on the same day overwrites.
  Future<List<BodyLog>> upsert(BodyLog log) async {
    final logs = loadLogs()..removeWhere((l) => l.dayKey == log.dayKey);
    logs.add(log);
    logs.sort((a, b) => a.dayKey.compareTo(b.dayKey));
    await saveLogs(logs);
    return logs;
  }

  Future<List<BodyLog>> remove(String dayKey) async {
    final logs = loadLogs()..removeWhere((l) => l.dayKey == dayKey);
    await saveLogs(logs);
    return logs;
  }

  BodyLog? latest() {
    final logs = loadLogs();
    return logs.isEmpty ? null : logs.last;
  }

  /// Weight change over the trailing [days] days, or null when there is not
  /// enough history to say anything honest.
  double? weightDelta({int days = 30}) {
    final logs = loadLogs();
    if (logs.length < 2) return null;
    final cutoff = DateTime.now().subtract(Duration(days: days));
    final inWindow = logs.where((l) => l.date.isAfter(cutoff)).toList();
    final baseline = inWindow.isNotEmpty ? inWindow.first : logs.first;
    return logs.last.weightKg - baseline.weightKg;
  }

  List<ChartPoint> weightSeries({int days = 90}) {
    final logs = loadLogs();
    final cutoff = DateTime.now().subtract(Duration(days: days)).startOfDay;
    final inWindow = logs.where((l) => !l.date.isBefore(cutoff)).toList();
    return [
      for (var i = 0; i < inWindow.length; i++)
        ChartPoint(i.toDouble(), inWindow[i].weightKg, label: inWindow[i].dayKey),
    ];
  }

  List<ChartPoint> bodyFatSeries({int days = 180}) {
    final logs = loadLogs().where((l) => l.bodyFatPct != null).toList();
    final cutoff = DateTime.now().subtract(Duration(days: days)).startOfDay;
    final inWindow = logs.where((l) => !l.date.isBefore(cutoff)).toList();
    return [
      for (var i = 0; i < inWindow.length; i++)
        ChartPoint(i.toDouble(), inWindow[i].bodyFatPct!, label: inWindow[i].dayKey),
    ];
  }
}
