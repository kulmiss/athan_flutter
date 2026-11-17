import 'dart:convert';

import 'package:hive_ce/hive_ce.dart';

import '../core/prayer/calculation_method.dart';
import '../core/prayer/hijri.dart';
import '../core/prayer/prayer_calculator.dart';
import 'settings.dart';

/// Computes and caches whole months of prayer times.
///
/// The maths takes well under a millisecond per day, but caching the month
/// means the home screen, the timetable and a cold start read pre-built data
/// with zero computation, and everything works with no network at all.
class ScheduleRepository {
  ScheduleRepository(this._box);
  final Box<String> _box;

  final Map<String, List<DaySchedule>> _memory = {};

  static CalcParams paramsFor(AppSettings s, DateTime date) {
    final hijri = HijriDate.fromGregorian(date, adjustDays: s.hijriAdjust);
    return s.method.resolve(
      highLatRule: s.highLat,
      userOffsets: s.offsets,
      ramadan: s.ramadanIsha120 && hijri.isRamadan && s.method == CalculationMethod.ummAlQura,
      hanafi: s.asrHanafi,
    );
  }

  static DaySchedule computeDay(AppSettings s, DateTime date) {
    final l = s.effectiveLocation;
    return PrayerCalculator.compute(
      year: date.year,
      month: date.month,
      day: date.day,
      latitude: l.lat,
      longitude: l.lng,
      params: paramsFor(s, date),
    );
  }

  DaySchedule day(AppSettings s, DateTime date) {
    final month = this.month(s, date.year, date.month);
    return month[date.day - 1];
  }

  List<DaySchedule> month(AppSettings s, int year, int month) {
    final key = '$year-$month|${s.scheduleFingerprint}';
    final hit = _memory[key];
    if (hit != null) return hit;

    final stored = _box.get(key);
    if (stored != null) {
      final decoded = _decode(stored, year, month);
      if (decoded != null) return _memory[key] = decoded;
    }

    final days = DateTime(year, month + 1, 0).day;
    final list = List<DaySchedule>.generate(days, (i) => computeDay(s, DateTime(year, month, i + 1)));
    _memory[key] = list;
    _persist(key, list);
    return list;
  }

  /// Pre-builds this month and next so the app and widgets stay fully
  /// functional offline. Old entries are pruned to keep the box tiny.
  void warm(AppSettings s, DateTime now) {
    month(s, now.year, now.month);
    final next = DateTime(now.year, now.month + 1, 1);
    month(s, next.year, next.month);
    final keep = _memory.keys.toSet();
    final stale = _box.keys.where((k) => !keep.contains(k)).toList();
    if (stale.isNotEmpty) _box.deleteAll(stale);
  }

  void _persist(String key, List<DaySchedule> list) {
    // Epoch minutes per prayer; -1 = undefined (polar).
    final data = [
      for (final d in list) [for (final t in d.times) t == null ? -1 : t.millisecondsSinceEpoch ~/ 60000]
    ];
    _box.put(key, jsonEncode(data));
  }

  List<DaySchedule>? _decode(String raw, int year, int month) {
    try {
      final data = jsonDecode(raw) as List;
      return [
        for (var i = 0; i < data.length; i++)
          DaySchedule(DateTime(year, month, i + 1), [
            for (final m in data[i] as List)
              (m as int) < 0 ? null : DateTime.fromMillisecondsSinceEpoch(m * 60000),
          ]),
      ];
    } catch (_) {
      return null;
    }
  }
}
