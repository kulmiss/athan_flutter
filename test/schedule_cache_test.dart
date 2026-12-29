import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:salaad/core/prayer/calculation_method.dart';
import 'package:salaad/data/schedule_repository.dart';
import 'package:salaad/data/settings.dart';

/// The monthly prayer-time cache is kept across app updates. Its key must
/// change whenever the computed times can change, including when an update
/// changes the engine or a method's numbers. Otherwise the app keeps showing
/// old saved times while the native Athan (always recomputed) uses new ones.
void main() {
  late Box<String> box;
  const s = AppSettings(
    location: SavedLocation(9.03, 38.74, 'Addis Ababa'),
    method: CalculationMethod.muslimWorldLeague,
  );

  setUp(() async {
    Hive.init(Directory.systemTemp.createTempSync('sched_').path);
    box = await Hive.openBox<String>('cache');
  });
  tearDown(() async => Hive.close());

  /// The key an app version before Dec 2026 wrote: location, method name and
  /// user settings only (no engine version, no method numbers).
  String legacyKey(int y, int m) {
    final l = s.effectiveLocation;
    final fp = [
      l.lat.toStringAsFixed(3), l.lng.toStringAsFixed(3), s.method.name,
      s.highLat.index, s.offsets.join(','), s.hijriAdjust, s.ramadanIsha120, s.asrHanafi,
    ].join('|');
    return '$y-$m|$fp';
  }

  test('a month saved by an older app version is not shown', () {
    // Old engine output: every prayer at the same wrong minute.
    final wrong = jsonEncode([for (var d = 0; d < 31; d++) List.filled(6, 29000000)]);
    box.put(legacyKey(2027, 1), wrong);

    final repo = ScheduleRepository(box);
    final month = repo.month(s, 2027, 1);
    final fresh = ScheduleRepository.computeDay(s, DateTime(2027, 1, 1));
    expect(month.first.times, fresh.times, reason: 'used the stale cached month');
  });

  test('warm() removes months saved under the old key', () {
    box.put(legacyKey(2027, 1), jsonEncode([]));
    ScheduleRepository(box).warm(s, DateTime(2027, 1, 15));
    expect(box.containsKey(legacyKey(2027, 1)), isFalse);
  });

  test('the key covers the method numbers, not just its name', () {
    final fp = s.scheduleFingerprint;
    final m = s.method;
    for (final part in [m.fajrAngle, m.ishaAngle, m.ishaMinutes, m.maghribAngle, m.adjust.join(',')]) {
      expect(fp, contains('$part'), reason: 'fingerprint misses $part');
    }
  });
}
