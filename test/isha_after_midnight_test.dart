import 'package:flutter_test/flutter_test.dart';
import 'package:salaad/core/prayer/calculation_method.dart';
import 'package:salaad/core/prayer/prayer_calculator.dart';
import 'package:salaad/state/providers.dart';

/// In early summer north of about 48°, Isha comes after midnight. Paris,
/// 21 June 2027 (Muslim World League, middle-of-the-night rule): Isha is
/// 23:07 UTC = 01:07 local on 22 June; the next Fajr is 01:52 local.
/// After midnight the home screen counted down to Fajr and skipped Isha.
void main() {
  final params = CalculationMethod.muslimWorldLeague.resolve(
      highLatRule: HighLatitudeRule.middleOfNight, userOffsets: const [0, 0, 0, 0, 0, 0], ramadan: false, hanafi: false);
  DaySchedule paris(int day) =>
      PrayerCalculator.compute(year: 2027, month: 6, day: day, latitude: 48.8566, longitude: 2.3522, params: params);

  final june21 = paris(21), june22 = paris(22), june23 = paris(23);
  final isha = june21[Prayer.isha]!;
  final now = DateTime.utc(2027, 6, 21, 22, 5); // 00:05 local (UTC+2) on 22 June

  test('Isha of 21 June really is after local midnight, before the next Fajr', () {
    expect(isha.isAfter(now), isTrue);
    expect(isha.isBefore(june22[Prayer.fajr]!), isTrue);
  });

  test('after midnight, yesterday\'s Isha is the next prayer', () {
    final m = PrayerMoment.at(now, june21, june22, june23);
    expect(m.next, Prayer.isha);
    expect(m.nextTime, isha);
    expect(m.current, Prayer.maghrib);
    expect(m.previousTime, june21[Prayer.maghrib]);
    expect(m.nextIsTomorrow, isFalse);
  });

  test('once it has passed, today\'s Fajr is next as usual', () {
    final m = PrayerMoment.at(isha.add(const Duration(minutes: 1)), june21, june22, june23);
    expect(m.next, Prayer.fajr);
    expect(m.nextTime, june22[Prayer.fajr]);
    expect(m.current, Prayer.isha);
  });

  test('a normal evening in Mogadishu is unchanged', () {
    DaySchedule mog(int day) =>
        PrayerCalculator.compute(year: 2027, month: 6, day: day, latitude: 2.0469, longitude: 45.3182, params: params);
    final y = mog(20), t = mog(21), tm = mog(22);
    final m = PrayerMoment.at(t[Prayer.asr]!.add(const Duration(minutes: 5)), y, t, tm);
    expect(m.current, Prayer.asr);
    expect(m.next, Prayer.maghrib);
  });
}
