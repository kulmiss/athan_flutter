import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce/hive_ce.dart';

import '../core/prayer/calculation_method.dart';
import '../core/prayer/hijri.dart';
import '../core/prayer/prayer_calculator.dart';
import '../core/ui/haptics.dart';
import '../core/ui/perf.dart';
import '../data/athan_catalog.dart';
import '../data/daily_content.dart';
import '../data/schedule_repository.dart';
import '../data/settings.dart';
import '../platform/native_bridge.dart';
import '../platform/telemetry.dart';
import '../l10n/lang.dart';
import '../l10n/tr.dart';

// ------------------------------------------------------------------ storage
/// Opened in main() before runApp and injected via overrides.
final settingsBoxProvider = Provider<Box<String>>((ref) => throw UnimplementedError());
final cacheBoxProvider = Provider<Box<String>>((ref) => throw UnimplementedError());

final scheduleRepoProvider = Provider<ScheduleRepository>((ref) => ScheduleRepository(ref.watch(cacheBoxProvider)));

// ----------------------------------------------------------------- settings
final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(SettingsNotifier.new);

class SettingsNotifier extends Notifier<AppSettings> {
  static const _key = 'app_settings';
  Timer? _syncDebounce;

  @override
  AppSettings build() {
    ref.onDispose(() => _syncDebounce?.cancel());
    final s = _load(ref.read(settingsBoxProvider).get(_key));
    Haptics.enabled = s.haptics;
    Perf.mode = s.liteMode;
    return s;
  }

  /// Saved settings; anything unreadable falls back to the defaults instead of
  /// stopping the app from starting.
  static AppSettings _load(String? raw) {
    if (raw == null) return const AppSettings();
    try {
      final j = jsonDecode(raw);
      if (j is Map<String, Object?>) return AppSettings.fromJson(j);
    } catch (_) {}
    return const AppSettings();
  }

  void update(AppSettings Function(AppSettings s) change) {
    final next = change(state);
    state = next;
    Haptics.enabled = next.haptics;
    Perf.mode = next.liteMode;
    ref.read(settingsBoxProvider).put(_key, jsonEncode(next.toJson()));
    // Batch rapid edits (steppers, sliders) into one native re-arm.
    _syncDebounce?.cancel();
    _syncDebounce = Timer(const Duration(milliseconds: 350), syncNative);
  }

  Future<void> syncNative() => NativeBridge.syncConfig(state.toNativeJson());

  /// Sends a change that is still waiting in the batching pause right now.
  /// Called when the app leaves the screen: Android may stop it before the
  /// pause ends, and the alarms would keep the old setting.
  void flushPendingSync() {
    if (_syncDebounce?.isActive != true) return;
    _syncDebounce!.cancel();
    unawaited(syncNative());
  }

  void setLocation(SavedLocation loc) => update((s) => s.copyWith(
        location: loc,
        // Pick a regional default (MWL for Somalia, Ethiopia and East Africa)
        // until the user picks a method; afterwards their choice sticks.
        method: s.methodChosen ? s.method : CalculationMethod.suggestFor(loc.lat, loc.lng),
      ));

  /// Switches the app language in place (no restart, no navigation).
  /// [setting] is 'system' or a language code.
  Future<void> setLanguage(String setting, {bool? arabicDigits}) async {
    final digits = arabicDigits ?? state.arabicDigits;
    final lang = Tr.resolve(setting);
    await LangSwitch.apply(lang, arabicDigits: digits);
    update((s) => s.copyWith(language: setting, arabicDigits: digits));
    // Notifications, channels and widgets follow right away (not debounced).
    _syncDebounce?.cancel();
    unawaited(syncNative());
    Telemetry.log('language_set', {'language': lang.name});
    unawaited(Telemetry.apply(state, ref.read(settingsBoxProvider))); // announcement topic follows the language
  }

  /// Settings → Privacy & data switches.
  void setPrivacy({bool? crashReports, bool? usageStats, bool? announcements}) {
    update((s) => s.copyWith(crashReports: crashReports, usageStats: usageStats, announcements: announcements));
    unawaited(Telemetry.apply(state, ref.read(settingsBoxProvider)));
  }

  void setPrayerMode(Prayer p, AlertMode mode) {
    update((s) => s.copyWith(modes: [...s.modes]..[p.index] = mode));
    Telemetry.log('athan_mode_set', {'prayer': p.name, 'mode': mode.name});
  }

  void setSound(Prayer p, String sound) => update((s) => s.copyWith(sounds: [...s.sounds]..[p.index] = sound));

  void setOffset(Prayer p, int minutes) =>
      update((s) => s.copyWith(offsets: [...s.offsets]..[p.index] = minutes.clamp(-30, 30)));
}

// --------------------------------------------------------------------- time
/// Today's local date. Rolls over at midnight and on app resume.
final todayProvider = NotifierProvider<TodayNotifier, DateTime>(TodayNotifier.new);

class TodayNotifier extends Notifier<DateTime> {
  Timer? _midnight;

  @override
  DateTime build() {
    ref.onDispose(() => _midnight?.cancel());
    _arm();
    return _today();
  }

  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  void _arm() {
    _midnight?.cancel();
    final n = DateTime.now();
    final next = DateTime(n.year, n.month, n.day + 1, 0, 0, 1);
    _midnight = Timer(next.difference(n), refresh);
  }

  void refresh() {
    final t = _today();
    if (t != state) state = t;
    _arm();
  }
}

// ---------------------------------------------------------------- schedules
final todayScheduleProvider = Provider<DaySchedule>((ref) {
  final s = ref.watch(settingsProvider);
  final day = ref.watch(todayProvider);
  return ref.watch(scheduleRepoProvider).day(s, day);
});

final tomorrowScheduleProvider = Provider<DaySchedule>((ref) {
  final s = ref.watch(settingsProvider);
  final day = ref.watch(todayProvider);
  return ref.watch(scheduleRepoProvider).day(s, DateTime(day.year, day.month, day.day + 1));
});

final yesterdayScheduleProvider = Provider<DaySchedule>((ref) {
  final s = ref.watch(settingsProvider);
  final day = ref.watch(todayProvider);
  return ref.watch(scheduleRepoProvider).day(s, DateTime(day.year, day.month, day.day - 1));
});

final monthScheduleProvider = Provider.family<List<DaySchedule>, (int, int)>((ref, ym) {
  final s = ref.watch(settingsProvider);
  return ref.watch(scheduleRepoProvider).month(s, ym.$1, ym.$2);
});

final hijriTodayProvider = Provider<HijriDate>((ref) {
  final adjust = ref.watch(settingsProvider.select((s) => s.hijriAdjust));
  return HijriDate.fromGregorian(ref.watch(todayProvider), adjustDays: adjust);
});

// ------------------------------------------------------------------ content
final dailyContentProvider = FutureProvider<DailyContent>((ref) => DailyContent.load());

/// Bookmarked Ayah / Dua cards (ids like "ayah:94:5-6"), kept on this phone.
final bookmarksProvider = NotifierProvider<BookmarksNotifier, List<String>>(BookmarksNotifier.new);

class BookmarksNotifier extends Notifier<List<String>> {
  static const _key = 'daily_bookmarks';

  @override
  List<String> build() {
    final raw = ref.read(settingsBoxProvider).get(_key);
    if (raw == null) return const [];
    try {
      return (jsonDecode(raw) as List).map((e) => '$e').toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  bool has(String id) => state.contains(id);

  void toggle(String id) {
    state = has(id) ? [for (final x in state) if (x != id) x] : [id, ...state];
    ref.read(settingsBoxProvider).put(_key, jsonEncode(state));
  }
}

// ------------------------------------------------------------------ native
final reliabilityProvider = FutureProvider<ReliabilityStatus>((ref) => NativeBridge.status());
final soundsProvider = FutureProvider<List<String>>((ref) => NativeBridge.listSounds());

/// Bundled Athan recordings with titles, regions and credits.
final athanCatalogProvider = FutureProvider<AthanCatalog>((ref) async {
  final present = await ref.watch(soundsProvider.future);
  return AthanCatalog.load(present);
});

/// Native preview/playback state ("which sound is playing right now").
final playerStateProvider = StreamProvider<({bool playing, String? sound})>((ref) => NativeBridge.playerState());

// ------------------------------------------------------------ prayer moment
/// Current/next prayer. Re-evaluates itself exactly at the next prayer time
/// (and on app resume via invalidate), so every listener flips together.
final prayerMomentProvider = Provider<PrayerMoment>((ref) {
  final now = DateTime.now();
  final m = PrayerMoment.at(
    now,
    ref.watch(yesterdayScheduleProvider),
    ref.watch(todayScheduleProvider),
    ref.watch(tomorrowScheduleProvider),
  );
  var wait = m.nextTime.difference(now) + const Duration(milliseconds: 250);
  if (wait.isNegative) wait = const Duration(seconds: 1);
  final timer = Timer(wait, () {
    ref.read(todayProvider.notifier).refresh();
    ref.invalidateSelf();
  });
  ref.onDispose(timer.cancel);
  return m;
});

/// Where "now" sits between prayers: drives the hero card and highlights.
class PrayerMoment {
  const PrayerMoment({
    required this.current,
    required this.next,
    required this.nextTime,
    required this.previousTime,
    required this.nextIsTomorrow,
  });

  final Prayer current;
  final Prayer next;
  final DateTime nextTime;
  final DateTime previousTime;
  final bool nextIsTomorrow;

  static PrayerMoment at(DateTime now, DaySchedule yesterday, DaySchedule today, DaySchedule tomorrow) {
    // In early summer north of about 48°, Isha comes after midnight (Paris,
    // 21 June: 01:07 on the 22nd). Until it has come, it is still the next
    // prayer, ahead of today's Fajr. The native alarms keep it armed too.
    final lateIsha = yesterday[Prayer.isha];
    if (lateIsha != null && lateIsha.isAfter(now)) {
      final firstToday = [for (final p in Prayer.values) today[p]].whereType<DateTime>().where((t) => t.isAfter(now));
      if (firstToday.isEmpty || !lateIsha.isAfter(firstToday.first)) {
        return PrayerMoment(
          current: Prayer.maghrib,
          previousTime: yesterday[Prayer.maghrib] ?? now,
          next: Prayer.isha,
          nextTime: lateIsha,
          nextIsTomorrow: false,
        );
      }
    }
    Prayer? current;
    DateTime? currentTime;
    for (final p in Prayer.values) {
      final t = today[p];
      if (t != null && !t.isAfter(now)) {
        current = p;
        currentTime = t;
      }
    }
    Prayer? next;
    DateTime? nextTime;
    for (final p in Prayer.values) {
      final t = today[p];
      if (t != null && t.isAfter(now)) {
        next = p;
        nextTime = t;
        break;
      }
    }
    final tomorrowFajr = tomorrow[Prayer.fajr] ?? now.add(const Duration(hours: 8));
    final yesterdayIsha = yesterday[Prayer.isha] ?? now.subtract(const Duration(hours: 6));
    return PrayerMoment(
      current: current ?? Prayer.isha,
      previousTime: currentTime ?? yesterdayIsha,
      next: next ?? Prayer.fajr,
      nextTime: nextTime ?? tomorrowFajr,
      nextIsTomorrow: next == null,
    );
  }
}
