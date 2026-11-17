@Tags(['screens'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:athan/app.dart';
import 'package:athan/l10n/tr.dart';
// ignore: deprecated_member_use (moved to package:material_ui; see README, Flutter version)
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_harness.dart';

/// Every screen, in every language, on a small phone (360 px) at normal and
/// large (130%) text, with real fonts: fails on any overflow or layout error,
/// and writes screenshots for the native-speaker review.
///
///   flutter test test/screens_test.dart --plain-name "so 1.0"
///   SALAAD_SHOTS=tools/l10n/review/screenshots flutter test test/screens_test.dart
///
/// Fonts: Roboto and Material Icons from the Flutter SDK, Noto Sans Ethiopic
/// and Amiri Quran from assets. Arabic needs a Noto Sans Arabic file in
/// SALAAD_TEST_FONTS (test-only; Android has its own Arabic font).
/// The page's own vertical list (not a horizontal row of cards inside it).
final _vertical = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first;

void main() {
  final shots = Platform.environment['SALAAD_SHOTS'];
  final key = GlobalKey();

  setUpAll(() async {
    final sdk = Platform.environment['FLUTTER_ROOT'] ?? '${Platform.environment['HOME']}/flutter';
    final material = '$sdk/bin/cache/artifacts/material_fonts';
    final extra = Platform.environment['SALAAD_TEST_FONTS'] ?? '${Platform.environment['HOME']}/testfonts';
    Future<ByteData> f(String path) async => ByteData.view(Uint8List.fromList(await File(path).readAsBytes()).buffer);
    Future<void> family(String name, List<String> files) async {
      final loader = FontLoader(name);
      var any = false;
      for (final p in files) {
        if (File(p).existsSync()) {
          loader.addFont(f(p));
          any = true;
        }
      }
      if (any) await loader.load();
    }

    await family('Roboto', ['$material/Roboto-Regular.ttf', '$material/Roboto-Medium.ttf', '$material/Roboto-Bold.ttf']);
    await family('MaterialIcons', ['$material/MaterialIcons-Regular.otf']);
    await family('NotoSansArabic', ['$extra/NotoSansArabic.ttf', '$extra/NotoSansArabic-Bold.ttf']);
    await family('NotoSansEthiopic', ['assets/fonts/NotoSansEthiopic.ttf', '$extra/NotoSansEthiopic-Bold.ttf']);
    await family('AmiriQuran', ['assets/fonts/AmiriQuran.ttf']);
    WaqtApp.debugFonts = ['Roboto', 'NotoSansArabic', 'NotoSansEthiopic'];
  });

  Future<void> shot(WidgetTester t, String lang, String name) async {
    if (shots == null) return;
    await t.runAsync(() async {
      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final file = File('$shots/$lang/$name.png')..createSync(recursive: true);
      file.writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 120));
    }
  }

  /// Opens a Settings row by its text (the row may sit under the bottom bar).
  Future<void> openRow(WidgetTester t, String text) async {
    await t.scrollUntilVisible(find.text(text).first, 250, scrollable: _vertical);
    t.widget<InkWell>(find.ancestor(of: find.text(text).first, matching: find.byType(InkWell)).first).onTap!();
    await settle(t);
  }

  Future<void> back(WidgetTester t) async {
    final nav = t.state<NavigatorState>(find.byType(Navigator).first);
    nav.pop();
    await settle(t);
  }

  for (final scale in [1.0, 1.3]) {
    testWidgets('language picker $scale', (t) async {
      final h = await AppHarness.open(t, settings: {'onboarded': false, 'language': '', 'location': null});
      await h.pump(t, key: key, textScale: scale);
      await settle(t);
      // Each row's welcome line is read from its own language file.
      for (var i = 0; i < 40 && find.textContaining('Soo dhowow').evaluate().isEmpty; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await t.pump();
      }
      expect(t.takeException(), isNull);
      await shot(t, 'all', scale == 1.0 ? '00_language_picker' : '00_language_picker_x13');
      await AppHarness.close(t);
    });
  }

  // Both daily cards in full (tall phone), for the owner's review.
  for (final lang in [AppLang.so, AppLang.en, AppLang.ar, AppLang.om, AppLang.am]) {
    testWidgets('cards ${lang.code}', (t) async {
      final h = await AppHarness.open(t, settings: {'language': lang.code});
      await h.pump(t, key: key, size: const Size(360, 2300));
      final cards = find.byKey(const ValueKey('daily_ayah'), skipOffstage: false);
      for (var i = 0; i < 40 && cards.evaluate().isEmpty; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await t.pump();
      }
      for (var i = 0; i < 40; i++) {
        final f = find.byKey(const ValueKey('daily_ayah'));
        if (f.evaluate().isNotEmpty && t.getRect(f).top < 120) break;
        await t.dragFrom(const Offset(180, 1500), const Offset(0, -200));
        await t.pump(const Duration(milliseconds: 100));
      }
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
      await settle(t);
      expect(t.takeException(), isNull);
      await shot(t, lang.code, '03b_ayah_and_dua_cards');
      await AppHarness.close(t);
    });
  }

  for (final lang in AppLang.values) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('${lang.code} $scale', (t) async {
        final problems = <String>[];
        void check(String screen) {
          final e = t.takeException();
          if (e != null) problems.add('$screen: ${'$e'.split('\n').first}');
        }

        final save = scale == 1.0;
        String n(String s) => save ? s : '${s}_x13';

        // First start (after the language picker): onboarding.
        var h = await AppHarness.open(t, settings: {'onboarded': false, 'language': lang.code, 'location': null});
        await h.pump(t, key: key, textScale: scale);
        await settle(t);
        check('onboarding');
        await shot(t, lang.code, n('01_onboarding'));
        // The consent step and the last (setup) step, with the long
        // "Continue with Makkah" button beside six dots.
        final onb = t.widget<PageView>(find.byType(PageView)).controller!;
        onb.jumpToPage(4);
        await settle(t);
        check('onboarding consent');
        await shot(t, lang.code, n('01b_onboarding_consent'));
        onb.jumpToPage(5);
        await settle(t);
        check('onboarding setup');
        await shot(t, lang.code, n('01c_onboarding_setup'));
        await AppHarness.close(t);

        // The app after onboarding.
        h = await AppHarness.open(t, settings: {'language': lang.code});
        await h.pump(t, key: key, textScale: scale);
        await settle(t);
        check('home');
        await shot(t, lang.code, n('02_home'));

        // The verses load from assets after the first frame.
        final cards = find.byKey(const ValueKey('daily_ayah'), skipOffstage: false);
        for (var i = 0; i < 40 && cards.evaluate().isEmpty; i++) {
          await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
          await t.pump();
        }
        // Scroll the home page down to the cards (works with any text size).
        for (var i = 0; i < 40; i++) {
          final f = find.byKey(const ValueKey('daily_ayah'));
          if (f.evaluate().isNotEmpty && t.getRect(f).top < 500) break;
          await t.dragFrom(const Offset(180, 600), const Offset(0, -250));
          await t.pump(const Duration(milliseconds: 100));
        }
        await settle(t);
        check('home cards');
        await shot(t, lang.code, n('03_home_ayah_dua'));

        await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.byIcon(Icons.explore_outlined)));
        await settle(t);
        check('qibla');
        await shot(t, lang.code, n('04_qibla'));

        await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.byIcon(Icons.tune_outlined)));
        await settle(t);
        check('settings');
        await shot(t, lang.code, n('05_settings'));

        final pages = {
          'set_athan': '06_athan',
          'set_times': '07_prayer_times',
          'set_alerts': '08_reminders',
          'set_silent': '09_silent',
          'set_language': '10_language',
          'set_daily': '11_ayah_dua_settings',
          'set_timetable': '12_timetable',
          'set_ramadan': '13_ramadan',
          'set_reliability': '14_reliability',
          'set_appearance': '15_appearance',
          'set_about': '16_about',
        };
        for (final e in pages.entries) {
          await openRow(t, tr(e.key));
          check(e.value);
          await shot(t, lang.code, n(e.value));
          await back(t);
        }
        await AppHarness.close(t);

        expect(problems, isEmpty, reason: problems.join('\n'));
      }, timeout: const Timeout(Duration(minutes: 4)));
    }
  }
}
