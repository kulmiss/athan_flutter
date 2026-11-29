import 'package:salaad/core/prayer/calculation_method.dart';
import 'package:salaad/core/prayer/hijri.dart';
import 'package:salaad/core/prayer/prayer_calculator.dart';
import 'package:salaad/core/prayer/qibla.dart';
import 'package:flutter_test/flutter_test.dart';

/// Minutes after UTC midnight for each prayer (offset-free comparison).
List<int?> utcMinutes(DaySchedule d) => [
      for (final t in d.times)
        t?.toUtc().difference(DateTime.utc(d.date.year, d.date.month, d.date.day)).inMinutes,
    ];

String hm(int m) => '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';

void main() {
  test('London solstice sunrise/sunset match published times (UTC)', () {
    final d = PrayerCalculator.compute(
      year: 2026, month: 6, day: 21, latitude: 51.5074, longitude: -0.1278,
      params: const CalcParams(fajrAngle: 18, ishaAngle: 17),
    );
    final m = utcMinutes(d);
    expect(hm(m[1]!), '03:43'); // 04:43 BST
    expect(m[4]! - (20 * 60 + 21), inInclusiveRange(0, 1)); // 21:21-21:22 BST
  });

  test('Makkah Umm al-Qura matches official timetable', () {
    final p = CalculationMethod.ummAlQura.resolve(
        highLatRule: HighLatitudeRule.middleOfNight, userOffsets: const [0, 0, 0, 0, 0, 0]);
    final m = utcMinutes(PrayerCalculator.compute(
        year: 2026, month: 11, day: 4, latitude: 21.4225, longitude: 39.8262, params: p));
    // Local (UTC+3): 05:07 06:25 12:04 15:19 17:43 19:13
    expect(m.map((x) => hm(x! + 180)).toList(), ['05:07', '06:25', '12:04', '15:19', '17:43', '19:13']);
  });

  test('Polar day falls back to 65° instead of returning nothing', () {
    final d = PrayerCalculator.compute(
      year: 2026, month: 6, day: 21, latitude: 69.65, longitude: 18.96,
      params: const CalcParams(fajrAngle: 18, ishaAngle: 17),
    );
    expect(d.times.every((t) => t != null), isTrue);
  });

  test('Hijri: 1 Ramadan 1447 = 18 Feb 2026', () {
    final h = HijriDate.fromGregorian(DateTime(2026, 2, 18));
    expect([h.year, h.month, h.day], [1447, 9, 1]);
  });

  test('Qibla bearings', () {
    expect(Qibla.bearing(-1.2864, 36.8172), closeTo(7.2, 0.1)); // Nairobi
    expect(Qibla.bearing(51.5074, -0.1278), closeTo(119.0, 0.1)); // London
  });
}
