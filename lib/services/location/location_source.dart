import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart' hide ActivityType;
import 'package:geolocator/geolocator.dart' as geo show ActivityType;

import '../../data/models/activity.dart';

enum LocationAccess {
  ready,

  /// Said no this time; asking again is allowed.
  denied,

  /// Said no for good, so only the phone's settings can change it.
  blocked,

  /// Location is switched off for the whole phone.
  off,
}

/// Where fixes come from. An interface so tests can walk a made-up route.
abstract interface class LocationSource {
  Future<LocationAccess> request();
  Future<void> openSettings(LocationAccess access);

  /// Fixes about once a second, for as long as somebody listens. On a phone it
  /// keeps going with the screen off.
  Stream<GpsFix> listen({required String title});
}

class PhoneLocation implements LocationSource {
  const PhoneLocation();

  @override
  Future<LocationAccess> request() async {
    if (!await Geolocator.isLocationServiceEnabled()) return LocationAccess.off;
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
    return switch (p) {
      LocationPermission.deniedForever => LocationAccess.blocked,
      LocationPermission.always || LocationPermission.whileInUse => LocationAccess.ready,
      // A browser cannot always tell before it has asked.
      LocationPermission.unableToDetermine => LocationAccess.ready,
      _ => LocationAccess.denied,
    };
  }

  @override
  Future<void> openSettings(LocationAccess access) async {
    if (kIsWeb) return;
    access == LocationAccess.off
        ? await Geolocator.openLocationSettings()
        : await Geolocator.openAppSettings();
  }

  @override
  Stream<GpsFix> listen({required String title}) =>
      Geolocator.getPositionStream(locationSettings: _settings(title)).map(
        (p) => GpsFix(
          lat: p.latitude,
          lng: p.longitude,
          at: p.timestamp,
          accuracy: p.accuracy,
          // Both read as exactly zero when the phone has nothing to say.
          altitude: p.altitude == 0 && p.altitudeAccuracy == 0 ? null : p.altitude,
          speed: p.speed < 0 || (p.speed == 0 && p.speedAccuracy <= 0) ? null : p.speed,
        ),
      );

  static LocationSettings _settings(String title) {
    if (kIsWeb) return WebSettings(accuracy: LocationAccuracy.best);
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => AndroidSettings(
        accuracy: LocationAccuracy.best,
        intervalDuration: const Duration(seconds: 1),
        foregroundNotificationConfig: ForegroundNotificationConfig(
          notificationTitle: title,
          notificationText: 'FORGE is recording your route',
          notificationChannelName: 'Activity tracking',
          enableWakeLock: true,
          setOngoing: true,
        ),
      ),
      TargetPlatform.iOS => AppleSettings(
        accuracy: LocationAccuracy.best,
        activityType: geo.ActivityType.fitness,
        showBackgroundLocationIndicator: true,
      ),
      _ => const LocationSettings(accuracy: LocationAccuracy.best),
    };
  }
}
