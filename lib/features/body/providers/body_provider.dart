import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/utils/date_x.dart';
import '../../../data/models/avatar.dart';
import '../../../data/models/progress.dart';
import '../../../data/repositories/local_store.dart';
import '../../profile/providers/profile_provider.dart';
import '../../progress/providers/progress_provider.dart';
import '../../workout/providers/workout_provider.dart';

/// The body at one point in time: a weigh-in, today, or the goal.
class BodyMoment {
  const BodyMoment({
    required this.label,
    required this.spec,
    required this.weightKg,
    required this.bodyFatPct,
    this.isGoal = false,
  });

  final String label;
  final AvatarSpec spec;
  final double weightKg;
  final double bodyFatPct;

  /// A guess about the future, not a record.
  final bool isGoal;

  double get leanKg => weightKg * (1 - bodyFatPct / 100);
}

/// Body fat at [targetKg], assuming steady training and enough protein: about
/// four fifths of lost weight is fat, and about half of gained weight.
double projectedBodyFat({
  required double weightKg,
  required double bodyFatPct,
  required double targetKg,
}) {
  final change = targetKg - weightKg;
  final fat = weightKg * bodyFatPct / 100 + change * (change < 0 ? 0.8 : 0.5);
  return (fat / targetKg * 100).clamp(5.0, 60.0);
}

/// First weigh-in to goal, oldest first. At most eight weigh-ins are kept,
/// spread evenly, so the slider stays easy to use after a year.
final bodyTimelineProvider = Provider<List<BodyMoment>>((ref) {
  final profile = ref.watch(profileProvider);
  final now = ref.watch(avatarSpecProvider);
  if (profile == null || now == null) return const [];

  final logs = ref.watch(bodyLogsProvider);
  final sessions = ref.watch(sessionsProvider);

  final today = DateTime.now();
  final past = [
    for (final l in logs)
      if (!l.date.isSameDay(today) && l != logs.last) l,
  ];
  final kept = past.length <= 8
      ? past
      : [for (var i = 0; i < 8; i++) past[(i * (past.length - 1) / 7).round()]];

  double? fatAt(BodyLog at) {
    double? found;
    for (final l in logs) {
      if (l.dayKey.compareTo(at.dayKey) > 0) break;
      found = l.bodyFatPct ?? found;
    }
    return found;
  }

  BodyMoment moment(BodyLog l) {
    final body = profile.copyWith(weightKg: l.weightKg, bodyFatPct: fatAt(l));
    final before = l.date.add(const Duration(days: 1));
    return BodyMoment(
      label: Dates.friendly(l.date),
      weightKg: l.weightKg,
      bodyFatPct: body.estimatedBodyFat.toDouble(),
      spec: AvatarSpec.fromProfile(
        body,
        waistCm: l.waistCm,
        chestCm: l.chestCm,
        armCm: l.armCm,
        lifetimeVolumeKg: sessions
            .where((s) => s.startedAt.isBefore(before))
            .fold(0.0, (v, s) => v + s.totalVolume),
      ),
    );
  }

  final live = ref.watch(liveBodyProvider)!;
  final fat = live.estimatedBodyFat.toDouble();
  final target = profile.targetWeightKg;
  final goalFat = target == null
      ? null
      : projectedBodyFat(weightKg: live.weightKg, bodyFatPct: fat, targetKg: target);

  return [
    for (final l in kept) moment(l),
    BodyMoment(label: 'Today', spec: now, weightKg: live.weightKg, bodyFatPct: fat),
    if (target != null && (target - live.weightKg).abs() >= 0.5)
      BodyMoment(
        label: 'Goal',
        isGoal: true,
        weightKg: target,
        bodyFatPct: goalFat!,
        spec: AvatarSpec.fromProfile(
          profile.copyWith(weightKg: target, bodyFatPct: goalFat),
          lifetimeVolumeKg: ref.watch(lifetimeStatsProvider).totalVolumeKg,
          streak: now.hasBand ? 7 : 0,
          muscles: ref.watch(muscleStateProvider),
        ),
      ),
  ];
});

/// A photo the person took of themselves. Kept in the app's own storage on this
/// device and never sent anywhere.
class BodyPhoto {
  const BodyPhoto({required this.id, required this.takenAt, this.weightKg});

  final String id;
  final DateTime takenAt;
  final double? weightKg;

  Map<String, dynamic> toJson() => {
    'id': id,
    'takenAt': takenAt.toIso8601String(),
    if (weightKg != null) 'weightKg': weightKg,
  };

  factory BodyPhoto.fromJson(Map<String, dynamic> j) => BodyPhoto(
    id: j['id'] as String,
    takenAt: DateTime.parse(j['takenAt'] as String),
    weightKg: (j['weightKg'] as num?)?.toDouble(),
  );
}

class BodyPhotoNotifier extends StateNotifier<List<BodyPhoto>> {
  BodyPhotoNotifier(this._store)
    : super([for (final j in _store.getList(LocalStore.kBodyPhotos)) BodyPhoto.fromJson(j)]);

  final LocalStore _store;
  final _decoded = <String, Uint8List>{};

  /// Enough for a photo a fortnight for a year, without filling the phone.
  static const limit = 26;

  static String _key(String id) => '${LocalStore.kBodyPhotos}_$id';

  Uint8List? bytes(String id) {
    final cached = _decoded[id];
    if (cached != null) return cached;
    final raw = _store.getString(_key(id));
    return raw == null ? null : _decoded[id] = base64Decode(raw);
  }

  /// Opens the camera or gallery. False when nothing was picked.
  Future<bool> add(ImageSource source, {double? weightKg}) async {
    final file = await ImagePicker().pickImage(
      source: source,
      maxWidth: 900,
      maxHeight: 1200,
      imageQuality: 80,
      requestFullMetadata: false,
    );
    if (file == null) return false;
    await save(await file.readAsBytes(), weightKg: weightKg);
    return true;
  }

  Future<void> save(Uint8List data, {double? weightKg, DateTime? at}) async {
    final photo = BodyPhoto(
      id: const Uuid().v4(),
      takenAt: at ?? DateTime.now(),
      weightKg: weightKg,
    );
    await _store.putString(_key(photo.id), base64Encode(data));
    final all = [...state, photo];
    // The first photo is the one worth comparing with, so the second goes.
    if (all.length > limit) await _store.delete(_key(all.removeAt(1).id));
    await _commit(all);
  }

  Future<void> remove(String id) async {
    await _store.delete(_key(id));
    _decoded.remove(id);
    await _commit([
      for (final p in state)
        if (p.id != id) p,
    ]);
  }

  Future<void> _commit(List<BodyPhoto> next) async {
    await _store.putList(LocalStore.kBodyPhotos, [for (final p in next) p.toJson()]);
    state = next;
  }
}

final bodyPhotosProvider = StateNotifierProvider<BodyPhotoNotifier, List<BodyPhoto>>(
  (ref) => BodyPhotoNotifier(ref.watch(localStoreProvider)),
);

/// Display picture id that means "my body figure".
const bodyDpId = 'body';

/// Display picture id that means "my newest photo".
const photoDpId = 'photo';

/// The newest photo, for the display picture.
final latestPhotoProvider = Provider<Uint8List?>((ref) {
  final photos = ref.watch(bodyPhotosProvider);
  return photos.isEmpty ? null : ref.read(bodyPhotosProvider.notifier).bytes(photos.last.id);
});

/// Display picture id that means "my face photo".
const faceDpId = 'face';

/// A square, cropped photo of the person's face: their display picture, and
/// where the avatar's skin and hair colours were read from. One at a time, kept
/// on this device only.
class FacePhotoNotifier extends StateNotifier<Uint8List?> {
  FacePhotoNotifier(this._store) : super(_read(_store));

  final LocalStore _store;

  static const key = 'face_photo';

  static Uint8List? _read(LocalStore store) {
    final raw = store.getString(key);
    return raw == null ? null : base64Decode(raw);
  }

  Future<void> save(Uint8List png) async {
    await _store.putString(key, base64Encode(png));
    state = png;
  }

  Future<void> clear() async {
    await _store.delete(key);
    state = null;
  }
}

final facePhotoProvider = StateNotifierProvider<FacePhotoNotifier, Uint8List?>(
  (ref) => FacePhotoNotifier(ref.watch(localStoreProvider)),
);
