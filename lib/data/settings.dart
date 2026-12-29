import 'dart:convert';

// ignore: deprecated_member_use (moved to package:material_ui; see README, Flutter version)
import 'package:flutter/material.dart';

import '../core/prayer/calculation_method.dart';
import '../core/prayer/prayer_calculator.dart';
import 'athan_catalog.dart';
import '../l10n/tr.dart';

enum AlertMode { athan, notify, off }

extension AlertModeX on AlertMode {
  String get label => switch (this) {
        AlertMode.athan => tr('mode_athan'),
        AlertMode.notify => tr('mode_notify'),
        AlertMode.off => tr('common_off'),
      };
  IconData get icon => switch (this) {
        AlertMode.athan => Icons.volume_up_rounded,
        AlertMode.notify => Icons.notifications_active_outlined,
        AlertMode.off => Icons.notifications_off_outlined,
      };
  AlertMode get next => AlertMode.values[(index + 1) % AlertMode.values.length];
}

@immutable
class SavedLocation {
  const SavedLocation(this.lat, this.lng, this.label);
  final double lat;
  final double lng;
  final String label;

  Map<String, Object> toJson() => {'lat': lat, 'lng': lng, 'label': label};
  static SavedLocation? fromJson(Object? j) {
    if (j is! Map) return null;
    final lat = j['lat'], lng = j['lng'], label = j['label'];
    if (lat is! num || lng is! num) return null; // damaged: ask for the location again
    return SavedLocation(lat.toDouble(), lng.toDouble(), label is String ? label : '');
  }
}

/// Immutable app configuration. Persisted as one JSON string in Hive so the
/// first frame can read it synchronously.
@immutable
class AppSettings {
  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.method = CalculationMethod.muslimWorldLeague,
    this.methodChosen = false,
    this.highLat = HighLatitudeRule.middleOfNight,
    this.offsets = const [0, 0, 0, 0, 0, 0],
    this.modes = const [AlertMode.athan, AlertMode.off, AlertMode.athan, AlertMode.athan, AlertMode.athan, AlertMode.athan],
    // Nasser Al-Qatami, short (first two takbeers), for every prayer.
    this.sounds = const [
      AthanSound.defaultId, AthanSound.defaultId, AthanSound.defaultId,
      AthanSound.defaultId, AthanSound.defaultId, AthanSound.defaultId,
    ],
    this.preReminder = 0,
    this.silentEnabled = false,
    this.silentDelay = 2,
    this.silentDuration = 20,
    this.silentFull = false,
    this.athanWhenSilent = false,
    this.alarmClockMode = true,
    this.keepAlive = false,
    this.tileTheme = 'midnight',
    this.tileAuto = false,
    this.liteMode = 0,
    this.homePrayerView = 0,
    this.asrHanafi = false,
    this.athanVolume = 0.8,
    this.athanFadeIn = true,
    this.ramadanMode = 0,
    this.suhoorMinutes = 30,
    this.iftarAlert = true,
    this.radioStation = 'mishary_alafasi',
    this.tileAutoMap = const ['plum', 'sand', 'ocean', 'amber', 'sunset', 'midnight'],
    this.travelMode = true,
    this.autoLocation = true,
    this.location,
    this.use24h = false,
    this.hijriAdjust = 0,
    this.haptics = true,
    this.ramadanIsha120 = true,
    this.onboarded = false,
    this.basmalahShown = false,
    this.basmalahOnOpen = false,
    this.language = '',
    this.arabicDigits = false,
    this.showDaily = true,
    this.crashReports = true,
    this.usageStats = true,
    this.announcements = true,
  });

  final ThemeMode themeMode;
  final CalculationMethod method;
  final bool methodChosen;
  final HighLatitudeRule highLat;
  final List<int> offsets;
  final List<AlertMode> modes;
  final List<String> sounds;
  final int preReminder;
  final bool silentEnabled;
  final int silentDelay;
  final int silentDuration;
  final bool silentFull;
  final bool athanWhenSilent;
  final bool alarmClockMode;

  /// Persistent background service so the phone never closes Athan. Off until
  /// the user turns it on (Google Play: special-use foreground services must be
  /// user-initiated).
  final bool keepAlive;

  /// Colour of the Tile home-screen widget.
  final String tileTheme;

  /// Tile colour follows the current prayer, using [tileAutoMap] (one per Prayer).
  final bool tileAuto;

  /// 0 auto-detect, 1 always Lite, 2 always full effects.
  final int liteMode;
  final int homePrayerView;

  /// Asr when an object's shadow is twice its length (Hanafi) instead of once.
  final bool asrHanafi;

  /// Athan loudness, 0.1 to 1.0, relative to the phone's alarm volume.
  final double athanVolume;

  /// Start the Athan softly and rise to [athanVolume]: over about a quarter of
  /// the recording (≈3 s for a short Athan, at most 10 s for a full one). On by default.
  final bool athanFadeIn;

  /// Ramadan alerts: 0 = automatic (Hijri month 9), 1 = always on, 2 = off.
  final int ramadanMode;

  /// Suhoor reminder this many minutes before Imsak (0 = off).
  final int suhoorMinutes;

  /// "Time to break your fast" notification at Maghrib during Ramadan.
  final bool iftarAlert;

  /// Quran Radio station last chosen on the home card (see radio_stations.dart).
  final String radioStation;
  final List<String> tileAutoMap;
  final bool travelMode;
  final bool autoLocation;
  final SavedLocation? location;
  final bool use24h;
  final int hijriAdjust;
  final bool haptics;
  final bool ramadanIsha120;
  final bool onboarded;

  /// The Basmalah moment after the first-install walkthrough has been shown.
  final bool basmalahShown;

  /// Settings → Appearance: show the Basmalah (briefly) on every app start.
  final bool basmalahOnOpen;

  /// App language: '' = not chosen yet (first start shows the picker),
  /// 'system' = follow the phone, or a code from [AppLang].
  final String language;

  /// Arabic only: Arabic-Indic digits instead of 0123.
  final bool arabicDigits;

  AppLang get appLang => Tr.resolve(language);

  /// Ayah / Dua of the Day cards on the home page.
  final bool showDaily;

  /// Privacy & data (Firebase). On by default (owner's choice); shown once in
  /// onboarding and changeable any time in Settings → Privacy & data.
  final bool crashReports;
  final bool usageStats;
  final bool announcements;

  /// Location used for maths; Makkah until the user sets one so the very
  /// first frame never waits on GPS.
  SavedLocation get effectiveLocation =>
      location ?? const SavedLocation(21.422487, 39.826206, 'Makkah');

  /// Bump when the prayer-time engine changes what it computes, so months
  /// cached by an older app version are recomputed after an update.
  static const calcVersion = 2;

  /// Anything that changes computed times. Used as the monthly-cache key.
  /// The cache survives app updates, so this includes the engine version and
  /// the method's numbers (not just its name): an update that corrects a
  /// method must not leave the app showing old times while the native Athan,
  /// always recomputed, uses the new ones.
  String get scheduleFingerprint {
    final l = effectiveLocation;
    return [
      'v$calcVersion', l.lat.toStringAsFixed(3), l.lng.toStringAsFixed(3), method.name,
      method.fajrAngle, method.ishaAngle, method.ishaMinutes, method.maghribAngle, method.adjust.join(','),
      highLat.index, offsets.join(','), hijriAdjust, ramadanIsha120, asrHanafi,
    ].join('|');
  }

  AppSettings copyWith({
    ThemeMode? themeMode,
    CalculationMethod? method,
    bool? methodChosen,
    HighLatitudeRule? highLat,
    List<int>? offsets,
    List<AlertMode>? modes,
    List<String>? sounds,
    int? preReminder,
    bool? silentEnabled,
    int? silentDelay,
    int? silentDuration,
    bool? silentFull,
    bool? athanWhenSilent,
    bool? alarmClockMode,
    bool? keepAlive,
    String? tileTheme,
    bool? tileAuto,
    int? liteMode,
    int? homePrayerView,
    bool? asrHanafi,
    double? athanVolume,
    bool? athanFadeIn,
    int? ramadanMode,
    int? suhoorMinutes,
    bool? iftarAlert,
    String? radioStation,
    List<String>? tileAutoMap,
    bool? travelMode,
    bool? autoLocation,
    SavedLocation? location,
    bool? use24h,
    int? hijriAdjust,
    bool? haptics,
    bool? ramadanIsha120,
    bool? onboarded,
    bool? basmalahShown,
    bool? basmalahOnOpen,
    String? language,
    bool? arabicDigits,
    bool? showDaily,
    bool? crashReports,
    bool? usageStats,
    bool? announcements,
  }) =>
      AppSettings(
        themeMode: themeMode ?? this.themeMode,
        method: method ?? this.method,
        methodChosen: methodChosen ?? this.methodChosen,
        highLat: highLat ?? this.highLat,
        offsets: offsets ?? this.offsets,
        modes: modes ?? this.modes,
        sounds: sounds ?? this.sounds,
        preReminder: preReminder ?? this.preReminder,
        silentEnabled: silentEnabled ?? this.silentEnabled,
        silentDelay: silentDelay ?? this.silentDelay,
        silentDuration: silentDuration ?? this.silentDuration,
        silentFull: silentFull ?? this.silentFull,
        athanWhenSilent: athanWhenSilent ?? this.athanWhenSilent,
        alarmClockMode: alarmClockMode ?? this.alarmClockMode,
        keepAlive: keepAlive ?? this.keepAlive,
        tileTheme: tileTheme ?? this.tileTheme,
        tileAuto: tileAuto ?? this.tileAuto,
        liteMode: liteMode ?? this.liteMode,
        homePrayerView: homePrayerView ?? this.homePrayerView,
        asrHanafi: asrHanafi ?? this.asrHanafi,
        athanVolume: athanVolume ?? this.athanVolume,
        athanFadeIn: athanFadeIn ?? this.athanFadeIn,
        ramadanMode: ramadanMode ?? this.ramadanMode,
        suhoorMinutes: suhoorMinutes ?? this.suhoorMinutes,
        iftarAlert: iftarAlert ?? this.iftarAlert,
        radioStation: radioStation ?? this.radioStation,
        tileAutoMap: tileAutoMap ?? this.tileAutoMap,
        travelMode: travelMode ?? this.travelMode,
        autoLocation: autoLocation ?? this.autoLocation,
        location: location ?? this.location,
        use24h: use24h ?? this.use24h,
        hijriAdjust: hijriAdjust ?? this.hijriAdjust,
        haptics: haptics ?? this.haptics,
        ramadanIsha120: ramadanIsha120 ?? this.ramadanIsha120,
        onboarded: onboarded ?? this.onboarded,
        basmalahShown: basmalahShown ?? this.basmalahShown,
        basmalahOnOpen: basmalahOnOpen ?? this.basmalahOnOpen,
        language: language ?? this.language,
        arabicDigits: arabicDigits ?? this.arabicDigits,
        showDaily: showDaily ?? this.showDaily,
        crashReports: crashReports ?? this.crashReports,
        usageStats: usageStats ?? this.usageStats,
        announcements: announcements ?? this.announcements,
      );

  Map<String, Object?> toJson() => {
        'themeMode': themeMode.index,
        'method': method.name,
        'methodChosen': methodChosen,
        'highLat': highLat.index,
        'offsets': offsets,
        'modes': modes.map((m) => m.name).toList(),
        'sounds': sounds,
        'preReminder': preReminder,
        'silentEnabled': silentEnabled,
        'silentDelay': silentDelay,
        'silentDuration': silentDuration,
        'silentFull': silentFull,
        'athanWhenSilent': athanWhenSilent,
        'alarmClockMode': alarmClockMode,
        'keepAlive': keepAlive,
        'tileTheme': tileTheme,
        'tileAuto': tileAuto,
        'liteMode': liteMode,
        'homePrayerView': homePrayerView,
        'asrHanafi': asrHanafi,
        'athanVolume': athanVolume,
        'athanFadeIn': athanFadeIn,
        'ramadanMode': ramadanMode,
        'suhoorMinutes': suhoorMinutes,
        'iftarAlert': iftarAlert,
        'radioStation': radioStation,
        'tileAutoMap': tileAutoMap,
        'travelMode': travelMode,
        'autoLocation': autoLocation,
        'location': location?.toJson(),
        'use24h': use24h,
        'hijriAdjust': hijriAdjust,
        'haptics': haptics,
        'ramadanIsha120': ramadanIsha120,
        'onboarded': onboarded,
        'basmalahShown': basmalahShown,
        'basmalahOnOpen': basmalahOnOpen,
        'language': language,
        'arabicDigits': arabicDigits,
        'showDaily': showDaily,
        'crashReports': crashReports,
        'usageStats': usageStats,
        'announcements': announcements,
      };

  /// Tolerant decoder: unknown/missing keys fall back to defaults so old
  /// installs survive schema changes.
  static AppSettings fromJson(Map<String, Object?> j) {
    const d = AppSettings();
    T pick<T>(String k, T fallback) {
      final v = j[k];
      return v is T ? v : fallback;
    }

    List<int> ints(String k, List<int> fb) {
      final v = j[k];
      if (v is List && v.length == 6 && v.every((e) => e is num)) return v.map((e) => (e as num).toInt()).toList();
      return fb;
    }

    final methodName = pick<String>('method', d.method.name);
    final modesRaw = j['modes'];
    final soundsRaw = j['sounds'];
    return AppSettings(
      themeMode: ThemeMode.values[pick<int>('themeMode', 0).clamp(0, 2)],
      method: CalculationMethod.values.firstWhere((m) => m.name == methodName, orElse: () => d.method),
      methodChosen: pick('methodChosen', false),
      highLat: HighLatitudeRule.values[pick<int>('highLat', 0).clamp(0, HighLatitudeRule.values.length - 1)],
      offsets: ints('offsets', d.offsets),
      modes: modesRaw is List && modesRaw.length == 6
          ? modesRaw.map((e) => AlertMode.values.firstWhere((m) => m.name == e, orElse: () => AlertMode.athan)).toList()
          : d.modes,
      sounds: soundsRaw is List && soundsRaw.length == 6 ? soundsRaw.map((e) => '$e').toList() : d.sounds,
      preReminder: pick('preReminder', 0),
      silentEnabled: pick('silentEnabled', false),
      silentDelay: pick('silentDelay', 2),
      silentDuration: pick('silentDuration', 20),
      silentFull: pick('silentFull', false),
      athanWhenSilent: pick('athanWhenSilent', false),
      alarmClockMode: pick('alarmClockMode', true),
      keepAlive: pick('keepAlive', false),
      tileTheme: pick('tileTheme', 'midnight'),
      tileAuto: pick('tileAuto', false),
      liteMode: pick('liteMode', 0),
      homePrayerView: pick('homePrayerView', 0),
      asrHanafi: pick('asrHanafi', false),
      athanVolume: (j['athanVolume'] is num ? (j['athanVolume'] as num).toDouble() : 0.8).clamp(0.1, 1.0),
      athanFadeIn: pick('athanFadeIn', true),
      ramadanMode: pick('ramadanMode', 0),
      suhoorMinutes: pick('suhoorMinutes', 30),
      iftarAlert: pick('iftarAlert', true),
      radioStation: pick('radioStation', 'mishary_alafasi'),
      tileAutoMap: j['tileAutoMap'] is List && (j['tileAutoMap'] as List).length == 6
          ? (j['tileAutoMap'] as List).map((e) => '$e').toList()
          : d.tileAutoMap,
      travelMode: pick('travelMode', true),
      autoLocation: pick('autoLocation', true),
      location: SavedLocation.fromJson(j['location']),
      use24h: pick('use24h', false),
      hijriAdjust: pick('hijriAdjust', 0),
      haptics: pick('haptics', true),
      ramadanIsha120: pick('ramadanIsha120', true),
      onboarded: pick('onboarded', j['location'] != null), // upgrades skip the walkthrough
      // Installs from before this setting (already past the walkthrough) skip it too.
      basmalahShown: pick('basmalahShown', j['onboarded'] == true || (j['onboarded'] == null && j['location'] != null)),
      basmalahOnOpen: pick('basmalahOnOpen', false),
      language: pick('language', ''),
      arabicDigits: pick('arabicDigits', false),
      showDaily: pick('showDaily', true),
      crashReports: pick('crashReports', true),
      usageStats: pick('usageStats', true),
      announcements: pick('announcements', true),
    );
  }

  /// Snapshot consumed by the native engine (WaqtConfig.kt).
  String toNativeJson() {
    final l = effectiveLocation;
    return jsonEncode({
      'lat': l.lat,
      'lng': l.lng,
      'label': location == null ? '' : l.label,
      'methodParams': {
        'fajrAngle': method.fajrAngle,
        'ishaAngle': method.ishaAngle,
        'ishaMinutes': method.ishaMinutes,
        'maghribAngle': method.maghribAngle,
      },
      'ramadanIsha120': method == CalculationMethod.ummAlQura && ramadanIsha120,
      'highLat': highLat.index,
      'asrFactor': asrHanafi ? 2 : 1,
      'athanVolume': athanVolume,
      'athanFadeIn': athanFadeIn,
      'ramadanMode': ramadanMode,
      'suhoorMinutes': suhoorMinutes,
      'iftarAlert': iftarAlert,
        'radioStation': radioStation,
      'offsets': List<int>.generate(6, (i) => method.adjust[i] + offsets[i]),
      'hijriAdjust': hijriAdjust,
      'modes': modes.map((m) => m.name).toList(),
      'sounds': sounds,
      'preReminder': preReminder,
      'silentEnabled': silentEnabled,
      'silentDelay': silentDelay,
      'silentDuration': silentDuration,
      'silentMode': silentFull ? 'silent' : 'vibrate',
      'athanWhenSilent': athanWhenSilent,
      'alarmClockMode': alarmClockMode,
      'keepAlive': keepAlive,
      'tileTheme': tileTheme,
      'tileAuto': tileAuto,
      'tileAutoMap': tileAutoMap,
      'travelMode': travelMode,
      'autoLocation': autoLocation,
      'use24h': use24h,
      // Native notifications, channels and widgets use the same language.
      'lang': appLang.code,
      'arabicDigits': arabicDigits && appLang == AppLang.ar,
    });
  }
}
