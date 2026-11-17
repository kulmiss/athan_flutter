import 'dart:async';

import 'package:geolocator/geolocator.dart';

import '../core/prayer/qibla.dart';
import 'cities.dart';
import 'settings.dart';

enum LocationFailure { serviceOff, denied, deniedForever, unavailable }

class LocationResult {
  const LocationResult.ok(this.location) : failure = null;
  const LocationResult.fail(this.failure) : location = null;
  final SavedLocation? location;
  final LocationFailure? failure;
}

/// Battery-light location: coarse accuracy, OS cache first, a single fix
/// with a hard timeout, and an offline city lookup for a friendly label.
class LocationService {
  const LocationService._();

  static Future<LocationResult> locate({bool askPermission = false}) async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return const LocationResult.fail(LocationFailure.serviceOff);
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied && askPermission) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.deniedForever) return const LocationResult.fail(LocationFailure.deniedForever);
      if (perm == LocationPermission.denied || perm == LocationPermission.unableToDetermine) {
        return const LocationResult.fail(LocationFailure.denied);
      }

      final last = await Geolocator.getLastKnownPosition();
      if (last != null && DateTime.now().difference(last.timestamp) < const Duration(hours: 2)) {
        return LocationResult.ok(labelled(last.latitude, last.longitude));
      }
      try {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.low,
            timeLimit: Duration(seconds: 15),
          ),
        );
        return LocationResult.ok(labelled(pos.latitude, pos.longitude));
      } on TimeoutException {
        if (last != null) return LocationResult.ok(labelled(last.latitude, last.longitude));
        return const LocationResult.fail(LocationFailure.unavailable);
      }
    } catch (_) {
      return const LocationResult.fail(LocationFailure.unavailable);
    }
  }

  /// True if location permission is already granted (never shows a prompt).
  static Future<bool> hasPermission() async {
    try {
      final p = await Geolocator.checkPermission();
      return p == LocationPermission.whileInUse || p == LocationPermission.always;
    } catch (_) {
      return false;
    }
  }

  static Future<void> openSettings() => Geolocator.openLocationSettings();
  static Future<void> openAppSettings() => Geolocator.openAppSettings();

  /// Offline reverse-geocode: nearest bundled city within 60 km.
  static SavedLocation labelled(double lat, double lng) {
    City? best;
    var bestKm = double.infinity;
    for (final c in kCities) {
      final km = Qibla.haversineKm(lat, lng, c.lat, c.lng);
      if (km < bestKm) {
        bestKm = km;
        best = c;
      }
    }
    final label = (best != null && bestKm <= 60)
        ? '${best.name}, ${best.country}'
        : '${lat.toStringAsFixed(2)}°, ${lng.toStringAsFixed(2)}°';
    return SavedLocation(lat, lng, label);
  }
}
