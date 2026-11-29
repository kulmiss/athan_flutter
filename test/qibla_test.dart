import 'package:salaad/core/prayer/qibla.dart';
import 'package:flutter_test/flutter_test.dart';

/// Qibla bearings, distance and the sun guide used on phones without a
/// compass. Sun references: PyEphem (geometric, no refraction).
void main() {
  group('Qibla bearing (true north)', () {
    // References: GeographicLib geodesic on WGS-84. The app uses a sphere,
    // which differs by well under half a degree.
    for (final (name, lat, lng, bearing) in [
      ('Mogadishu', 2.0469, 45.3182, 344.88),
      ('Hargeisa', 9.5600, 44.0650, 341.42),
      ('Djibouti', 11.5721, 43.1456, 342.44),
      ('Nairobi', -1.2864, 36.8172, 7.26),
      ('Addis Ababa', 9.0300, 38.7400, 4.73),
      ('Minneapolis', 44.9778, -93.2650, 43.76),
      ('London', 51.5074, -0.1278, 118.87),
    ]) {
      test(name, () => expect(Qibla.turn(bearing, Qibla.bearing(lat, lng)).abs(), lessThan(0.6)));
    }

    test('distance Mogadishu → Kaaba ≈ 2,225 km (WGS-84)', () {
      expect(Qibla.distanceKm(2.0469, 45.3182), closeTo(2225, 15));
    });
  });

  group('Sun position (no-compass guide)', () {
    for (final (name, lat, lng, utc, az, alt) in [
      ('Mogadishu', 2.0469, 45.3182, DateTime.utc(2026, 11, 15, 6), 118.93, 44.90),
      ('Hargeisa', 9.5600, 44.0650, DateTime.utc(2026, 3, 20, 4, 30), 93.58, 19.37),
      ('Nairobi', -1.2864, 36.8172, DateTime.utc(2026, 6, 21, 13), 299.81, 34.32),
      ('London', 51.5074, -0.1278, DateTime.utc(2026, 6, 21, 12), 178.87, 61.93),
      ('Minneapolis', 44.9778, -93.2650, DateTime.utc(2026, 12, 21, 17), 162.66, 19.68),
      ('Oslo', 59.9139, 10.7522, DateTime.utc(2026, 1, 15, 11), 173.78, 8.83),
    ]) {
      test(name, () {
        final s = Qibla.sun(lat, lng, utc);
        expect(Qibla.turn(az, s.azimuth).abs(), lessThan(1.0), reason: 'azimuth ${s.azimuth}');
        expect(s.altitude, closeTo(alt, 1.0));
      });
    }

    test('turn() picks the short way round', () {
      expect(Qibla.turn(350, 10), 20);
      expect(Qibla.turn(10, 350), -20);
      expect(Qibla.turn(119, 345), closeTo(-134, 1e-9));
    });
  });
}
