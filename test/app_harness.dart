import 'dart:convert';
import 'dart:io';

import 'package:salaad/features/qibla/no_compass_dialog.dart';
import 'package:salaad/app.dart';
import 'package:salaad/data/settings.dart';
import 'package:salaad/features/onboarding/basmalah_screen.dart';
import 'package:salaad/l10n/tr.dart';
import 'package:salaad/state/providers.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';

import 'flutter_test_config.dart';

/// The real app (WaqtApp) on a small phone, with on-disk Hive boxes, as on
/// a device after onboarding: Mogadishu, no GPS, no background location.
class AppHarness {
  AppHarness._(this.settings, this.cache, this.dir);
  final Box<String> settings;
  final Box<String> cache;
  final Directory dir;

  static int _n = 0;

  static Future<AppHarness> open(WidgetTester t, {Map<String, Object?> settings = const {}, Directory? dir}) async {
    late AppHarness h;
    HomeWithBasmalah.debugReset(); // each test is a fresh app start
    NoCompassDialog.shownThisRun = false;
    await t.runAsync(() async {
      final d = dir ?? Directory.systemTemp.createTempSync('salaad_test_');
      Hive.init(d.path);
      final suffix = '${_n++}';
      final s = await Hive.openBox<String>('settings_$suffix');
      final c = await Hive.openBox<String>('cache_$suffix');
      final base = const AppSettings(
        onboarded: true,
        basmalahShown: true, // an app that is already set up
        autoLocation: false,
        travelMode: false,
        location: SavedLocation(2.0469, 45.3182, 'Mogadishu, Somalia'),
      ).toJson();
      await s.put('app_settings', jsonEncode({...base, ...settings}));
      h = AppHarness._(s, c, d);
    });
    return h;
  }

  /// Same steps as main(): load the saved language, then build the app.
  /// [radio] and [heading] fake the native radio state and compass.
  Future<void> pump(WidgetTester t,
      {Size size = const Size(360, 780), double textScale = 1.0, Key? key, Map<String, Object?>? radio, double? heading}) async {
    final raw = jsonDecode(settings.get('app_settings')!) as Map<String, Object?>;
    final lang = Tr.resolve('${raw['language'] ?? ''}');
    useLang(lang, arabicDigits: raw['arabicDigits'] == true);
    t.view.physicalSize = size * 3;
    t.view.devicePixelRatio = 3;
    t.platformDispatcher.textScaleFactorTestValue = textScale;
    // Native event streams, as on a phone with no compass and the radio idle.
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockStreamHandler(const EventChannel('waqt/radio'), MockStreamHandler.inline(
      onListen: (_, sink) => sink.success(radio ?? {'state': 'idle', 'id': null}),
    ));
    m.setMockStreamHandler(const EventChannel('waqt/player'), MockStreamHandler.inline(
      onListen: (_, sink) => sink.success({'playing': false, 'sound': null}),
    ));
    m.setMockStreamHandler(const EventChannel('waqt/heading'), MockStreamHandler.inline(
      onListen: (_, sink) => heading == null
          ? sink.error(code: 'NO_SENSOR', message: 'no compass in tests')
          : sink.success({'h': heading, 'a': 3, 'i': false}),
    ));
    await t.pumpWidget(RepaintBoundary(
      key: key,
      child: ProviderScope(
        overrides: [
          settingsBoxProvider.overrideWithValue(settings),
          cacheBoxProvider.overrideWithValue(cache),
        ],
        child: const WaqtApp(),
      ),
    ));
    await t.pump(const Duration(milliseconds: 600));
  }

  /// Unmounts the app so its timers stop.
  static Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    // Let late font loads (Amiri, Ethiopic) finish their relayout frame.
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await t.pump();
    await t.pump();
    t.view.reset();
    t.platformDispatcher.clearAllTestValues();
  }
}
