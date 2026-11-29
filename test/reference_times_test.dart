import 'dart:convert';
import 'dart:io';

import 'package:salaad/core/prayer/calculation_method.dart';
import 'package:salaad/core/prayer/prayer_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

/// Compares the app's engine with the `adhan` reference library (Batoul Apps,
/// via its Python port adhanpy) for the cities this app is built for, plus
/// diaspora and high-latitude cases, across the year and on DST change days.
///
/// Fixture: test/fixtures/reference_times.json, made by
/// tools/make_reference_times.py. Times are minutes after UTC midnight, so
/// time zones and daylight saving can't hide a mistake.
///
/// Spot check against a published timetable (SearchTruth, Mogadishu, MWL,
/// 1 June 2026: 04:35 05:49 11:57 15:23 18:04 19:14): the reference gives
/// 04:35 05:49 11:57 15:22 18:03 19:14 (SearchTruth adds 1 min to Maghrib).
void main() {
  final cases = (jsonDecode(File('test/fixtures/reference_times.json').readAsStringSync()) as List)
      .cast<Map<String, dynamic>>();

  CalculationMethod method(String name) => switch (name) {
        'MUSLIM_WORLD_LEAGUE' => CalculationMethod.muslimWorldLeague,
        'EGYPTIAN' => CalculationMethod.egyptian,
        'UMM_AL_QURA' => CalculationMethod.ummAlQura,
        'NORTH_AMERICA' => CalculationMethod.isna,
        _ => throw ArgumentError(name),
      };

  const names = ['Fajr', 'Sunrise', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];

  for (final c in cases) {
    final city = c['city'] as String;
    final date = DateTime.parse(c['date'] as String);
    final hanafi = c['madhab'] == 'HANAFI';
    final lat = (c['lat'] as num).toDouble();
    test('$city ${c['date']} ${c['method']}${hanafi ? ' Hanafi' : ''}', () {
      final p = method(c['method'] as String).resolve(
        highLatRule: HighLatitudeRule.middleOfNight,
        userOffsets: const [0, 0, 0, 0, 0, 0],
        hanafi: hanafi,
      );
      final d = PrayerCalculator.compute(
          year: date.year, month: date.month, day: date.day, latitude: lat,
          longitude: (c['lng'] as num).toDouble(), params: p);
      final ref = (c['utcMinutes'] as List).cast<int>();
      final midnight = DateTime.utc(date.year, date.month, date.day);
      // Tolerance: ±1 min everywhere the app's audience lives (East Africa,
      // Makkah, London). Far from the equator the sun climbs so slowly that
      // the two libraries' solar formulas (PrayTimes vs Meeus) move Fajr,
      // Isha and Asr by 2-3 min: measured max 3 min (Oslo, January Asr) and
      // 2 min (Minneapolis, March Asr). That is the known spread between
      // published libraries, not an error, so those get a wider bound.
      final high = lat.abs() > 48;
      final mid = lat.abs() > 40;
      for (var i = 0; i < 6; i++) {
        final t = d.times[i];
        expect(t, isNotNull, reason: '${names[i]} missing');
        final got = t!.toUtc().difference(midnight).inMinutes;
        final slow = i == 0 || i == 3 || i == 5; // Fajr, Asr, Isha
        final tol = (high && slow) ? 3 : (mid && i == 3) ? 2 : 1;
        expect((got - ref[i]).abs(), lessThanOrEqualTo(tol),
            reason: '$city ${c['date']} ${names[i]}: app $got, reference ${ref[i]} (UTC minutes)');
      }
    });
  }
}
