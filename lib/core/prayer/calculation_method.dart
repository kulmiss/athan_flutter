import 'prayer_calculator.dart';
import '../../l10n/tr.dart';

/// Calculation authorities. Angles and built-in minute adjustments follow the
/// published parameters of each body (same values as the reference `adhan`
/// libraries). The enum *name* is persisted, so never rename entries.
enum CalculationMethod {
  muslimWorldLeague('Muslim World League', 'Europe, Far East, parts of Americas', 18, 17,
      adjust: [0, 0, 1, 0, 0, 0]),
  isna('ISNA (North America)', 'USA, Canada', 15, 15, adjust: [0, 0, 1, 0, 0, 0]),
  egyptian('Egyptian General Authority', 'Africa, Syria, Lebanon, Malaysia', 19.5, 17.5,
      adjust: [0, 0, 1, 0, 0, 0]),
  ummAlQura('Umm al-Qura, Makkah', 'Saudi Arabia', 18.5, 0, ishaMinutes: 90),
  karachi('University of Islamic Sciences, Karachi', 'Pakistan, Bangladesh, India, Afghanistan',
      18, 18, adjust: [0, 0, 1, 0, 0, 0]),
  dubai('Dubai (UAE)', 'United Arab Emirates', 18.2, 18.2, adjust: [0, -3, 3, 3, 3, 0]),
  qatar('Qatar', 'Qatar', 18, 0, ishaMinutes: 90),
  kuwait('Kuwait', 'Kuwait', 18, 17.5),
  gulf('Gulf Region', 'Bahrain, Oman', 19.5, 0, ishaMinutes: 90),
  singapore('MUIS Singapore', 'Singapore, Malaysia, Indonesia', 20, 18,
      adjust: [0, 0, 1, 0, 0, 0]),
  turkey('Diyanet (Turkey)', 'Turkey', 18, 17, adjust: [0, -7, 5, 4, 7, 0]),
  france('UOIF (France)', 'France', 12, 12),
  russia('Spiritual Administration of Russia', 'Russia', 16, 15),
  tehran('Institute of Geophysics, Tehran', 'Iran', 17.7, 14, maghribAngle: 4.5),
  jafari('Shia Ithna Ashari (Qum)', 'Shia communities', 16, 14, maghribAngle: 4);

  const CalculationMethod(this.enTitle, this.enRegion, this.fajrAngle, this.ishaAngle,
      {this.ishaMinutes = 0, this.maghribAngle = 0, this.adjust = const [0, 0, 0, 0, 0, 0]});

  /// English reference names; [title] and [region] are what the UI shows.
  final String enTitle;
  final String enRegion;

  String get title => tr('method_$name');
  String get region => tr('method_${name}_region');
  final double fajrAngle;
  final double ishaAngle;
  final int ishaMinutes;
  final double maghribAngle;
  final List<int> adjust;

  /// Resolves final parameters for a specific day.
  /// [ramadan] extends Umm al-Qura Isha to 120 minutes, as observed in Makkah.
  CalcParams resolve({
    required HighLatitudeRule highLatRule,
    required List<int> userOffsets,
    bool ramadan = false,
    bool hanafi = false,
  }) {
    final isha = (this == CalculationMethod.ummAlQura && ramadan) ? 120 : ishaMinutes;
    return CalcParams(
      fajrAngle: fajrAngle,
      ishaAngle: ishaAngle,
      ishaMinutes: isha,
      maghribAngle: maghribAngle,
      highLatRule: highLatRule,
      offsets: List<int>.generate(6, (i) => adjust[i] + userOffsets[i]),
      asrFactor: hanafi ? 2 : 1,
    );
  }

  /// Sensible default by rough geography, used before the user picks one.
  ///
  /// East Africa and the Horn (Somalia incl. Somaliland, Djibouti, Ethiopia,
  /// Kenya, Uganda, Tanzania, Rwanda, Burundi) use Muslim World League
  /// (18°/17°): it is what most published timetables there use. Checked
  /// first so Djibouti and northern Ethiopia don't fall into the Arabia box.
  static CalculationMethod suggestFor(double lat, double lng) {
    if (isEastAfrica(lat, lng)) return CalculationMethod.muslimWorldLeague;
    if (lat > 12 && lat < 33 && lng > 34 && lng < 56) {
      if (lng > 51 && lng < 56.5 && lat > 22 && lat < 26.5) return CalculationMethod.dubai;
      return CalculationMethod.ummAlQura;
    }
    if (lat > 24 && lat < 72 && lng > -170 && lng < -50) return CalculationMethod.isna;
    if (lat > 36 && lat < 42 && lng > 26 && lng < 45) return CalculationMethod.turkey;
    if (lat > 25 && lat < 40 && lng > 44 && lng < 63.5) return CalculationMethod.tehran;
    if (lat > 5 && lat < 37 && lng > 60 && lng < 93) return CalculationMethod.karachi;
    if (lat > -11 && lat < 7 && lng > 95 && lng < 141) return CalculationMethod.singapore;
    if (lat > -35 && lat < 37 && lng > -18 && lng < 52) return CalculationMethod.egyptian;
    return CalculationMethod.muslimWorldLeague;
  }

  /// Rough box for East Africa and the Horn, minus Yemen (across the Bab
  /// el-Mandeb) and Sudan / South Sudan (which follow the Egyptian method).
  static bool isEastAfrica(double lat, double lng) {
    if (lat < -12 || lat > 15 || lng < 28.8 || lng > 51.5) return false;
    if (lat > 12.6 && lng > 42.6) return false; // Yemen
    if (lat > 9.5 && lng < 36.5) return false; // Sudan, South Sudan
    if (lat > 3.5 && lng < 33.5) return false; // South Sudan
    return true;
  }
}
