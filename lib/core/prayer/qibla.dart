import 'dart:math' as math;

class Qibla {
  const Qibla._();

  static const double kaabaLat = 21.422487;
  static const double kaabaLng = 39.826206;

  /// Great-circle initial bearing from (lat, lng) to the Kaaba, degrees
  /// clockwise from true north in [0, 360).
  static double bearing(double lat, double lng) {
    final p1 = _r(lat), p2 = _r(kaabaLat), dl = _r(kaabaLng - lng);
    final y = math.sin(dl);
    final x = math.cos(p1) * math.tan(p2) - math.sin(p1) * math.cos(dl);
    return (math.atan2(y, x) * 180 / math.pi + 360) % 360;
  }

  /// Haversine distance to the Kaaba in kilometres.
  static double distanceKm(double lat, double lng) => haversineKm(lat, lng, kaabaLat, kaabaLng);

  static double haversineKm(double lat1, double lng1, double lat2, double lng2) {
    final dLat = _r(lat2 - lat1), dLng = _r(lng2 - lng1);
    final a = math.pow(math.sin(dLat / 2), 2) +
        math.cos(_r(lat1)) * math.cos(_r(lat2)) * math.pow(math.sin(dLng / 2), 2);
    return 6371.0 * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  /// Sun position for phones without a compass: azimuth (degrees clockwise
  /// from true north) and altitude above the horizon, at [utc]. Accurate to
  /// about 0.5°, plenty to face the sun and turn.
  static ({double azimuth, double altitude}) sun(double lat, double lng, DateTime utc) {
    final d = utc.millisecondsSinceEpoch / 86400000.0 + 2440587.5 - 2451545.0;
    final g = _r(357.529 + 0.98560028 * d);
    final q = 280.459 + 0.98564736 * d;
    final l = _r(q + 1.915 * math.sin(g) + 0.020 * math.sin(2 * g));
    final e = _r(23.439 - 0.00000036 * d);
    final ra = math.atan2(math.cos(e) * math.sin(l), math.cos(l));
    final dec = math.asin(math.sin(e) * math.sin(l));
    final gmst = _r((280.46061837 + 360.98564736629 * d) % 360);
    final h = gmst + _r(lng) - ra; // local hour angle
    final phi = _r(lat);
    final alt = math.asin(math.sin(phi) * math.sin(dec) + math.cos(phi) * math.cos(dec) * math.cos(h));
    final az = math.atan2(-math.sin(h), math.tan(dec) * math.cos(phi) - math.sin(phi) * math.cos(h));
    return (azimuth: (az * 180 / math.pi + 360) % 360, altitude: alt * 180 / math.pi);
  }

  /// Signed degrees to turn from facing [from] to face [to] (-180..180, + = right).
  static double turn(double from, double to) => ((to - from + 540) % 360) - 180;

  static double _r(double d) => d * math.pi / 180;
}
