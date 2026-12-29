import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:salaad/core/prayer/calculation_method.dart';
import 'package:salaad/core/prayer/prayer_calculator.dart';
import 'package:salaad/state/providers.dart';

/// "Which prayer is next" exists twice: PrayerMoment.at (the app) and
/// NextPrayer.at (widgets, notification; NextPrayerParityTest.kt). Both read
/// test/fixtures/next_prayer_cases.json, so the two copies cannot drift apart.
///
/// Cases: equator to the Arctic (polar fallback), Isha after midnight (Paris,
/// London, Oslo in June), Fajr before midnight (Kazan in June); solstices and
/// equinoxes; a moment every 37 minutes over a day and a half.
/// Regenerate (after a deliberate change): UPDATE_FIXTURES=1 flutter test test/next_prayer_parity_test.dart
void main() {
  const file = 'test/fixtures/next_prayer_cases.json';
  const cities = [
    ('Mogadishu', 2.0469, 45.3182),
    ('Paris', 48.8566, 2.3522),
    ('London', 51.5074, -0.1278),
    ('Kazan', 55.79, 49.12),
    ('Oslo', 59.91, 10.75),
    ('Tromso', 69.65, 18.96),
  ];
  const dates = [(2027, 3, 20), (2027, 6, 21), (2027, 9, 23), (2027, 12, 21)];
  final params = CalculationMethod.muslimWorldLeague.resolve(
      highLatRule: HighLatitudeRule.middleOfNight, userOffsets: const [0, 0, 0, 0, 0, 0], ramadan: false, hanafi: false);

  int min(DateTime t) => t.millisecondsSinceEpoch ~/ 60000;

  List<Map<String, Object?>> build() {
    final out = <Map<String, Object?>>[];
    for (final (city, lat, lng) in cities) {
      for (final (y, m, d) in dates) {
        DaySchedule day(int dd) =>
            PrayerCalculator.compute(year: y, month: m, day: dd, latitude: lat, longitude: lng, params: params);
        final yesterday = day(d - 1), today = day(d), tomorrow = day(d + 1);
        final start = DateTime.utc(y, m, d).subtract(const Duration(hours: 4));
        for (var i = 0; i * 37 < 32 * 60; i++) {
          final now = start.add(Duration(minutes: i * 37));
          final mo = PrayerMoment.at(now, yesterday, today, tomorrow);
          // No prayer ahead at all (never with the polar fallback): -1.
          final none = !mo.nextTime.isAfter(now) || [yesterday, today, tomorrow].every((s) => s.times.every((t) => t == null));
          out.add({
            'city': city, 'lat': lat, 'lng': lng, 'date': '$y-$m-$d',
            'nowUtcMin': min(now),
            'next': none ? -1 : mo.next.index,
            'nextUtcMin': none ? -1 : min(mo.nextTime),
            'tomorrow': mo.nextIsTomorrow,
          });
        }
      }
    }
    return out;
  }

  test('the app\'s next prayer matches the shared cases', () {
    final cases = build();
    if (Platform.environment['UPDATE_FIXTURES'] == '1') {
      File(file).writeAsStringSync('[\n${cases.map(jsonEncode).join(',\n')}\n]\n'); // one case per line
    }
    final stored = (jsonDecode(File(file).readAsStringSync()) as List).cast<Map<String, Object?>>();
    expect(stored.length, cases.length);
    for (var i = 0; i < cases.length; i++) {
      expect(cases[i], stored[i], reason: '${stored[i]['city']} ${stored[i]['date']} at ${stored[i]['nowUtcMin']}');
    }
    // The tricky cases are really in there.
    expect(cases.where((c) => c['city'] == 'Paris' && c['date'] == '2027-6-21' && c['next'] == 5).isNotEmpty, isTrue);
  });
}
