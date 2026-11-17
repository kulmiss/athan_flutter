import 'dart:math' as math;
import '../../l10n/tr.dart';

/// The six daily times the app tracks. Order matters: it is shared with the
/// native Kotlin engine, the widgets and the persisted settings.
enum Prayer { fajr, sunrise, dhuhr, asr, maghrib, isha }

extension PrayerX on Prayer {
  String get label => tr('prayer_$name');
  /// Arabic name shown beside the translated one. Hidden when the app itself
  /// is in Arabic (it would repeat the label).
  ///
  /// Wrapped in Unicode direction isolates so it never reorders the text
  /// around it (e.g. "Asr · 12:07 PM" stays in order next to Arabic).
  String get arabic => Tr.lang == AppLang.ar
      ? ''
      : '\u2068${const ['الفجر', 'الشروق', 'الظهر', 'العصر', 'المغرب', 'العشاء'][index]}\u2069';
  bool get isFard => this != Prayer.sunrise;
}

enum HighLatitudeRule { middleOfNight, seventhOfNight, twilightAngle }

/// Fully-resolved astronomical parameters for a single day.
/// Built from a [CalculationMethod] + user settings (see calculation_method.dart).
class CalcParams {
  const CalcParams({
    required this.fajrAngle,
    required this.ishaAngle,
    this.ishaMinutes = 0,
    this.maghribAngle = 0,
    this.highLatRule = HighLatitudeRule.middleOfNight,
    this.offsets = const [0, 0, 0, 0, 0, 0],
    this.asrFactor = 1,
  });

  /// Shadow factor for Asr: 1 = standard (majority), 2 = Hanafi.
  final int asrFactor;

  final double fajrAngle;
  final double ishaAngle;

  /// Fixed minutes after Maghrib (Umm al-Qura, Qatar…). 0 = use [ishaAngle].
  final int ishaMinutes;

  /// Sun depression for Maghrib (Shia methods). 0 = sunset.
  final double maghribAngle;

  final HighLatitudeRule highLatRule;

  /// Minutes added per [Prayer] (method adjustments + user offsets).
  final List<int> offsets;

  Map<String, Object> toJson() => {
        'fajrAngle': fajrAngle,
        'ishaAngle': ishaAngle,
        'ishaMinutes': ishaMinutes,
        'maghribAngle': maghribAngle,
        'highLat': highLatRule.index,
        'offsets': offsets,
        'asrFactor': asrFactor,
      };
}

/// One day of prayer times as absolute instants (UTC-backed DateTimes).
/// A `null` entry means the time does not exist that day (extreme polar
/// conditions), which the UI renders as "--:--".
class DaySchedule {
  const DaySchedule(this.date, this.times);

  /// Local calendar date (time component is midnight).
  final DateTime date;
  final List<DateTime?> times;

  DateTime? operator [](Prayer p) => times[p.index];
}

/// Pure-Dart astronomical prayer-time engine.
///
/// Algorithm: low-precision solar coordinates (US Naval Observatory, accurate
/// to ~1 arc-minute 1950-2050), hour-angle solution with two refinement
/// passes, then high-latitude safeguards. Mirrored 1:1 by the native
/// `PrayerEngine.kt` so alarms and widgets agree with the UI to the minute.
class PrayerCalculator {
  const PrayerCalculator._();

  static const double _riseSetAngle = 0.833; // refraction + solar semi-diameter

  static DaySchedule compute({
    required int year,
    required int month,
    required int day,
    required double latitude,
    required double longitude,
    required CalcParams params,
  }) {
    final result = _compute(year, month, day, latitude, longitude, params);
    // Polar day / polar night: the sun never rises or sets, so nothing is
    // defined. Fall back to the nearest latitude (±65°) where it is
    // (the "aqrab al-bilad" approach used by most European fatwa councils).
    if ((result.times[1] == null || result.times[4] == null) && latitude.abs() > 65) {
      return _compute(year, month, day, latitude.sign * 65, longitude, params);
    }
    return result;
  }

  static DaySchedule _compute(
      int year, int month, int day, double latitude, double longitude, CalcParams params) {
    final jd0 = julianDate(year, month, day);
    final lat = latitude;
    final lng = longitude;

    // Initial guesses in local solar hours, converted to UTC hours.
    final shift = lng / 15.0;
    var t = <double>[5, 6, 12, 13, 18, 18, 18].map((h) => h - shift).toList();
    var r = List<double>.filled(7, double.nan);

    for (var pass = 0; pass < 2; pass++) {
      r = [
        _angleTime(jd0, lat, lng, params.fajrAngle, t[0], ccw: true),
        _angleTime(jd0, lat, lng, _riseSetAngle, t[1], ccw: true),
        _midDay(jd0, lng, t[2]),
        _asrTime(jd0, lat, lng, t[3], params.asrFactor),
        _angleTime(jd0, lat, lng, _riseSetAngle, t[4]),
        params.maghribAngle > 0
            ? _angleTime(jd0, lat, lng, params.maghribAngle, t[5])
            : double.nan, // filled from sunset below
        params.ishaMinutes > 0
            ? double.nan // filled from maghrib below
            : _angleTime(jd0, lat, lng, params.ishaAngle, t[6]),
      ];
      if (params.maghribAngle <= 0) r[5] = r[4];
      if (params.ishaMinutes > 0) r[6] = r[5] + params.ishaMinutes / 60.0;
      // Feed refined values into the next pass; keep guesses where undefined.
      t = [for (var i = 0; i < 7; i++) r[i].isNaN ? t[i] : r[i]];
    }

    final sunrise = r[1], sunset = r[4];
    var fajr = r[0], maghrib = r[5], isha = r[6];

    if (!sunrise.isNaN && !sunset.isNaN) {
      final night = 24 - (sunset - sunrise);
      double portion(double angle) => switch (params.highLatRule) {
            HighLatitudeRule.middleOfNight => night / 2,
            HighLatitudeRule.seventhOfNight => night / 7,
            HighLatitudeRule.twilightAngle => night * angle / 60,
          };
      final fp = portion(params.fajrAngle);
      if (fajr.isNaN || sunrise - fajr > fp) fajr = sunrise - fp;
      if (params.maghribAngle > 0) {
        final mp = portion(params.maghribAngle);
        if (maghrib.isNaN || maghrib - sunset > mp) maghrib = sunset + mp;
      }
      if (params.ishaMinutes > 0) {
        isha = maghrib + params.ishaMinutes / 60.0;
      } else {
        final ip = portion(params.ishaAngle);
        if (isha.isNaN || isha - sunset > ip) isha = sunset + ip;
      }
    }

    final hours = [fajr, sunrise, r[2], r[3], maghrib, isha];
    final base = DateTime.utc(year, month, day);
    final times = List<DateTime?>.generate(6, (i) {
      final h = hours[i];
      if (h.isNaN) return null;
      final minutes = (h * 60).round() + params.offsets[i];
      return base.add(Duration(minutes: minutes)).toLocal();
    });
    return DaySchedule(DateTime(year, month, day), times);
  }

  // ---------------------------------------------------------------- astronomy

  /// Julian date at 0h UT of the given Gregorian date.
  static double julianDate(int y, int m, int d) {
    if (m <= 2) {
      y -= 1;
      m += 12;
    }
    final a = (y / 100).floor();
    final b = 2 - a + (a / 4).floor();
    return (365.25 * (y + 4716)).floor() + (30.6001 * (m + 1)).floor() + d + b - 1524.5;
  }

  /// Returns [declination (deg), equation of time (hours)].
  static List<double> _sun(double jd) {
    final d = jd - 2451545.0;
    final g = _fixAngle(357.529 + 0.98560028 * d);
    final q = _fixAngle(280.459 + 0.98564736 * d);
    final l = _fixAngle(q + 1.915 * _sin(g) + 0.020 * _sin(2 * g));
    final e = 23.439 - 0.00000036 * d;
    final ra = _fixHour(_atan2(_cos(e) * _sin(l), _cos(l)) / 15.0);
    var eqt = q / 15.0 - ra;
    eqt -= 24 * (eqt / 24).roundToDouble(); // keep in [-12, 12]
    final decl = _asin(_sin(e) * _sin(l));
    return [decl, eqt];
  }

  static double _midDay(double jd0, double lng, double tUtc) {
    final eqt = _sun(jd0 + tUtc / 24)[1];
    return 12 - eqt - lng / 15.0;
  }

  /// UTC hour when the sun is [angle] degrees below the horizon.
  static double _angleTime(double jd0, double lat, double lng, double angle, double tUtc,
      {bool ccw = false}) {
    final decl = _sun(jd0 + tUtc / 24)[0];
    final noon = _midDay(jd0, lng, tUtc);
    final cosH = (-_sin(angle) - _sin(decl) * _sin(lat)) / (_cos(decl) * _cos(lat));
    if (cosH.isNaN || cosH < -1 || cosH > 1) return double.nan;
    final h = _acos(cosH) / 15.0;
    return noon + (ccw ? -h : h);
  }

  /// Asr: shadow = factor x object height + noon shadow
  /// (factor 1 = standard / majority view, 2 = Hanafi).
  static double _asrTime(double jd0, double lat, double lng, double tUtc, [int factor = 1]) {
    final decl = _sun(jd0 + tUtc / 24)[0];
    final altitude = _acot(factor + _tan((lat - decl).abs()));
    return _angleTime(jd0, lat, lng, -altitude, tUtc);
  }

  // ------------------------------------------------------------ degree math
  static const _d2r = math.pi / 180.0;
  static double _sin(double d) => math.sin(d * _d2r);
  static double _cos(double d) => math.cos(d * _d2r);
  static double _tan(double d) => math.tan(d * _d2r);
  static double _asin(double x) => math.asin(x) / _d2r;
  static double _acos(double x) => math.acos(x) / _d2r;
  static double _atan2(double y, double x) => math.atan2(y, x) / _d2r;
  static double _acot(double x) => math.atan(1 / x) / _d2r;
  static double _fixAngle(double a) => a - 360.0 * (a / 360.0).floorToDouble();
  static double _fixHour(double a) => a - 24.0 * (a / 24.0).floorToDouble();
}
