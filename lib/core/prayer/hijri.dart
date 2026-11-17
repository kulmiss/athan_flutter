import '../../l10n/tr.dart';

/// Tabular (Kuwaiti) Hijri calendar. Lightweight and offline; may differ by
/// ±1 day from local moon sighting, so the user can shift it in Settings.
/// Mirrored by `Hijri.kt` for the home-screen widget.
class HijriDate {
  const HijriDate(this.year, this.month, this.day);
  final int year;
  final int month;
  final int day;

  static const monthNames = [
    'Muharram', 'Safar', "Rabi' al-Awwal", "Rabi' al-Thani", 'Jumada al-Ula',
    'Jumada al-Akhirah', 'Rajab', "Sha'ban", 'Ramadan', 'Shawwal', "Dhu al-Qi'dah",
    'Dhu al-Hijjah',
  ];

  /// [monthNames] is the English reference (mirrors Hijri.kt); the UI uses this.
  String get monthName => tr('hijri_m$month');

  /// "14 Jumada al-Ula"
  String get dayMonth => tr('hijri_day_month', {'day': day, 'month': monthName});

  /// "1448 AH"
  String get yearLabel => tr('hijri_year', {'year': year});

  /// "14 Jumada al-Ula 1448 AH"
  String get label => tr('hijri_full', {'day': day, 'month': monthName, 'year': year});
  bool get isRamadan => month == 9;

  @override
  String toString() => '$day $monthName $year AH';

  static HijriDate fromGregorian(DateTime date, {int adjustDays = 0}) {
    final d = DateTime(date.year, date.month, date.day + adjustDays); // calendar days, DST-safe
    final jd = julianDayNumber(d.year, d.month, d.day);
    final l0 = jd - 1948440 + 10632;
    final n = (l0 - 1) ~/ 10631;
    var l = l0 - 10631 * n + 354;
    final j = ((10985 - l) ~/ 5316) * ((50 * l) ~/ 17719) + (l ~/ 5670) * ((43 * l) ~/ 15238);
    l = l - ((30 - j) ~/ 15) * ((17719 * j) ~/ 50) - (j ~/ 16) * ((15238 * j) ~/ 43) + 29;
    final month = (24 * l) ~/ 709;
    final day = l - (709 * month) ~/ 24;
    final year = 30 * n + j - 30;
    return HijriDate(year, month, day);
  }

  static int julianDayNumber(int y, int m, int d) {
    final a = (14 - m) ~/ 12;
    final yy = y + 4800 - a;
    final mm = m + 12 * a - 3;
    return d + (153 * mm + 2) ~/ 5 + 365 * yy + yy ~/ 4 - yy ~/ 100 + yy ~/ 400 - 32045;
  }
}
