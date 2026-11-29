@Tags(['store'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:salaad/app.dart';
import 'package:salaad/core/prayer/qibla.dart';
import 'package:salaad/l10n/tr.dart';
// ignore: deprecated_member_use (moved to package:material_ui; see README, Flutter version)
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_harness.dart';

/// Raw app screens for the Google Play screenshots (1080 x 2340 px), framed
/// afterwards by tools/store/screenshots.py. Does nothing unless asked:
///
///   TZ=Africa/Mogadishu SALAAD_STORE=build/store_raw SALAAD_STORE_LANG=en [SALAAD_STORE_THEME=dark] \
///     flutter test test/store_shots_test.dart
void main() {
  final out = Platform.environment['SALAAD_STORE'];
  final lang = Tr.resolve(Platform.environment['SALAAD_STORE_LANG'] ?? 'en');
  // SALAAD_STORE_THEME=dark (or light) for the website's light and dark screenshots.
  final theme = switch (Platform.environment['SALAAD_STORE_THEME']) {
    'dark' => {'themeMode': ThemeMode.dark.index},
    'light' => {'themeMode': ThemeMode.light.index},
    _ => const <String, Object>{},
  };
  final key = GlobalKey();
  if (out == null) {
    test('store screenshots (set SALAAD_STORE to make them)', () {}, skip: true);
    return;
  }

  setUpAll(() async {
    final sdk = Platform.environment['FLUTTER_ROOT'] ?? '${Platform.environment['HOME']}/flutter';
    final material = '$sdk/bin/cache/artifacts/material_fonts';
    final extra = Platform.environment['SALAAD_TEST_FONTS'] ?? '${Platform.environment['HOME']}/testfonts';
    Future<ByteData> f(String path) async => ByteData.view(Uint8List.fromList(await File(path).readAsBytes()).buffer);
    Future<void> family(String name, List<String> files) async {
      final loader = FontLoader(name);
      for (final p in files.where((p) => File(p).existsSync())) {
        loader.addFont(f(p));
      }
      await loader.load();
    }

    await family('Roboto', ['$material/Roboto-Regular.ttf', '$material/Roboto-Medium.ttf', '$material/Roboto-Bold.ttf']);
    await family('MaterialIcons', ['$material/MaterialIcons-Regular.otf']);
    await family('NotoSansArabic', ['$extra/NotoSansArabic.ttf', '$extra/NotoSansArabic-Bold.ttf']);
    await family('NotoSansEthiopic', ['assets/fonts/NotoSansEthiopic.ttf', '$extra/NotoSansEthiopic-Bold.ttf']);
    await family('AmiriQuran', ['assets/fonts/AmiriQuran.ttf']);
    // Flag emoji on the language picker (Android has its own emoji font).
    final emoji = File('$extra/NotoColorEmoji.ttf').existsSync();
    if (emoji) await family('NotoColorEmoji', ['$extra/NotoColorEmoji.ttf']);
    WaqtApp.debugFonts = ['Roboto', 'NotoSansArabic', 'NotoSansEthiopic', if (emoji) 'NotoColorEmoji'];
  });

  Future<void> settle(WidgetTester t, [int frames = 8]) async {
    for (var i = 0; i < frames; i++) {
      await t.pump(const Duration(milliseconds: 120));
    }
  }

  Future<void> shot(WidgetTester t, String name) async {
    expect(t.takeException(), isNull);
    await t.runAsync(() async {
      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      File('$out/${lang.code}/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  Future<void> waitFor(WidgetTester t, Finder f) async {
    for (var i = 0; i < 60 && f.evaluate().isEmpty; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await t.pump();
    }
  }

  /// Scrolls the home page until [f] sits near the top.
  Future<void> scrollTo(WidgetTester t, Finder f, {double top = 110}) async {
    for (var i = 0; i < 200; i++) {
      if (f.evaluate().isNotEmpty && t.getRect(f.first).top <= top) break;
      await t.dragFrom(const Offset(180, 600), const Offset(0, -30));
      await t.pump(const Duration(milliseconds: 80));
    }
    await settle(t);
  }

  final vertical = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first;
  Future<void> openRow(WidgetTester t, String text) async {
    await t.scrollUntilVisible(find.text(text).first, 250, scrollable: vertical);
    t.widget<InkWell>(find.ancestor(of: find.text(text).first, matching: find.byType(InkWell)).first).onTap!();
    await settle(t);
  }

  Future<void> tab(WidgetTester t, IconData icon) async {
    await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.byIcon(icon)));
    await settle(t);
  }

  testWidgets('home', (t) async {
    final h = await AppHarness.open(t, settings: {'language': lang.code, ...theme});
    await h.pump(t, key: key);
    await settle(t);
    await shot(t, '1_home');
    await AppHarness.close(t);
  });

  testWidgets('daily cards', (t) async {
    final h = await AppHarness.open(t, settings: {'language': lang.code, ...theme});
    await h.pump(t, key: key);
    final cards = find.byKey(const ValueKey('daily_ayah'), skipOffstage: false);
    await waitFor(t, cards);
    await scrollTo(t, find.byKey(const ValueKey('daily_ayah')), top: 50);
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await settle(t);
    await shot(t, '4_daily');
    await AppHarness.close(t);
  });

  testWidgets('radio', (t) async {
    final h = await AppHarness.open(t, settings: {'language': lang.code, ...theme});
    await h.pump(t, key: key, radio: {'state': 'playing', 'id': 'mishary_alafasi'});
    await settle(t);
    final radio = find.byWidgetPredicate((w) => w.runtimeType.toString() == 'RadioCard');
    await scrollTo(t, radio, top: 380);
    await shot(t, '5_radio');
    await AppHarness.close(t);
  });

  testWidgets('qibla', (t) async {
    final h = await AppHarness.open(t, settings: {'language': lang.code, ...theme});
    await h.pump(t, key: key, heading: Qibla.bearing(2.0469, 45.3182));
    await settle(t);
    await tab(t, Icons.explore_outlined);
    await settle(t, 30); // the dial eases to the heading
    await shot(t, '3_qibla');
    await AppHarness.close(t);
  });

  testWidgets('athan, timetable, reliability', (t) async {
    // Store picture of a fully set-up phone: "Keep the Athan running" on too.
    final h = await AppHarness.open(t, settings: {'language': lang.code, 'keepAlive': true, ...theme});
    await h.pump(t, key: key);
    await settle(t);
    await tab(t, Icons.tune_outlined);
    final nav = t.state<NavigatorState>(find.byType(Navigator).first);
    await openRow(t, tr('set_athan'));
    await shot(t, '2_athan');
    nav.pop();
    await settle(t);
    await openRow(t, tr('set_timetable'));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await settle(t);
    await shot(t, '6_timetable');
    nav.pop();
    await settle(t);
    await openRow(t, tr('set_reliability'));
    await shot(t, '8_reliability');
    await AppHarness.close(t);
  });

  testWidgets('language picker', (t) async {
    final h = await AppHarness.open(t, settings: {'onboarded': false, 'language': '', 'location': null, ...theme});
    await h.pump(t, key: key);
    await settle(t);
    for (var i = 0; i < 40 && find.textContaining('Soo dhowow').evaluate().isEmpty; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await t.pump();
    }
    await settle(t);
    await shot(t, '7_languages');
    await AppHarness.close(t);
  });
}
