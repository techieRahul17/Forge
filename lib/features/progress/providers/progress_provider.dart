import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/utils/date_x.dart';
import '../../../data/models/progress.dart';
import '../../../data/repositories/progress_repository.dart';

class BodyLogNotifier extends StateNotifier<List<BodyLog>> {
  BodyLogNotifier(this._repo) : super(_repo.loadLogs());

  final ProgressRepository _repo;

  Future<void> record({
    required double weightKg,
    double? bodyFatPct,
    double? waistCm,
    double? chestCm,
    double? armCm,
    String note = '',
    DateTime? on,
  }) async {
    final key = (on ?? DateTime.now()).dayKey;
    // A second entry on the same day adds to the first: weighing in again must
    // not lose a waist measured that morning.
    final same = state.where((l) => l.dayKey == key).firstOrNull;
    state = await _repo.upsert(
      BodyLog(
        dayKey: key,
        weightKg: weightKg,
        bodyFatPct: bodyFatPct ?? same?.bodyFatPct,
        waistCm: waistCm ?? same?.waistCm,
        chestCm: chestCm ?? same?.chestCm,
        armCm: armCm ?? same?.armCm,
        note: note,
      ),
    );
  }

  Future<void> remove(String dayKey) async {
    state = await _repo.remove(dayKey);
  }
}

final bodyLogsProvider = StateNotifierProvider<BodyLogNotifier, List<BodyLog>>(
  (ref) => BodyLogNotifier(ref.watch(progressRepositoryProvider)),
);

final latestBodyLogProvider = Provider<BodyLog?>((ref) {
  final logs = ref.watch(bodyLogsProvider);
  return logs.isEmpty ? null : logs.last;
});

/// Weight change over the last 30 days, or null when there is not enough
/// history to draw a conclusion.
final weightDeltaProvider = Provider<double?>((ref) {
  ref.watch(bodyLogsProvider); // rebuild when a weigh-in lands
  return ref.watch(progressRepositoryProvider).weightDelta();
});

final weightSeriesProvider = Provider.family<List<ChartPoint>, int>((ref, days) {
  ref.watch(bodyLogsProvider);
  return ref.watch(progressRepositoryProvider).weightSeries(days: days);
});

final bodyFatSeriesProvider = Provider.family<List<ChartPoint>, int>((ref, days) {
  ref.watch(bodyLogsProvider);
  return ref.watch(progressRepositoryProvider).bodyFatSeries(days: days);
});
