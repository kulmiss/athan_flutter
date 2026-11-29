import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:salaad/data/basmalah.dart';
import 'package:salaad/data/daily_content.dart';
import 'package:salaad/data/settings.dart';
import 'package:salaad/features/onboarding/basmalah_screen.dart';
import 'package:salaad/l10n/tr.dart';
// ignore: deprecated_member_use (moved to package:material_ui; see README, Flutter version)
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_harness.dart';

/// The Basmalah moment: the artwork is drawn exactly like the public-domain
/// original, in the theme's colour; the text and meaning are the bundled
/// Tanzil / QuranEnc data; it shows once after the walkthrough, then only if
/// the user turns it on.
void main() {
  final art = BasmalahArt.parse(File('assets/data/basmalah_art.json').readAsStringSync());
  final verses = DailyContent.parse(File('assets/data/daily_verses.json').readAsStringSync());

  group('artwork', () {
    test('comes from the public-domain source, unchanged in shape', () {
      expect(art.source['author'], 'Abdelghani AZZI');
      expect(art.source['licence'], 'Public domain');
      expect(art.source['file'], 'https://commons.wikimedia.org/wiki/File:Basmalah-1wm.svg');
      expect(art.size, const Size(1064, 1397));
      expect(art.paths, hasLength(5));
      expect(art.circles, hasLength(9));
    });

    test('path data: every command the asset uses, and nothing else', () {
      final p = BasmalahArt.pathFromData('M0 0L10 0C10 5 5 10 0 10Q-5 5 0 0A5 5 0 0 1 10 10ZM20 20L30 30Z');
      expect(p.getBounds().left, lessThan(0));
      expect(() => BasmalahArt.pathFromData('M0 0H10'), throwsFormatException);
    });

    testWidgets('drawn shape matches a render of the original SVG', (t) async {
      final ref = await t.runAsync(() async {
        final codec = await ui.instantiateImageCodec(File('test/fixtures/basmalah_reference.png').readAsBytesSync());
        final frame = await codec.getNextFrame();
        final data = await frame.image.toByteData(format: ui.ImageByteFormat.rawRgba);
        return (frame.image.width, frame.image.height, data!);
      });
      final (w, h, refData) = ref!;
      final ours = await t.runAsync(() async {
        final rec = ui.PictureRecorder();
        final canvas = Canvas(rec);
        canvas.drawRect(Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), Paint()..color = Colors.white);
        BasmalahPainter(art, Colors.black).paint(canvas, Size(w.toDouble(), h.toDouble()));
        final img = await rec.endRecording().toImage(w, h);
        return img.toByteData(format: ui.ImageByteFormat.rawRgba);
      });
      var both = 0, either = 0;
      for (var i = 0; i < w * h; i++) {
        final a = refData.getUint8(i * 4) < 128;
        final b = ours!.getUint8(i * 4) < 128;
        if (a && b) both++;
        if (a || b) either++;
      }
      final iou = both / either;
      expect(iou, greaterThan(0.95), reason: 'ink overlap with the original was ${(iou * 100).toStringAsFixed(1)}%');
    });
  });

  group('text and meaning', () {
    test('the Basmalah is Tanzil 1:1 as bundled (checked online by fetch_verses.py --verify)', () {
      final b = verses.basmalah!;
      expect(b.sura, 1);
      expect(b.from, 1);
      final raw = jsonDecode(File('assets/data/daily_verses.json').readAsStringSync()) as Map<String, dynamic>;
      expect(b.arabic.single, raw['basmalah']['ar']);
      expect((raw['sources'] as Map)['arabic']['name'], 'Tanzil Quran Text (Uthmani)');
    });

    test('meaning line: QuranEnc text verbatim; none in Arabic or Somali', () {
      final b = verses.basmalah!;
      expect(basmalahMeaning(b, AppLang.en), b.meanings['en']!.first.text);
      expect(basmalahMeaning(b, AppLang.am), b.meanings['am']!.first.text);
      expect(basmalahMeaning(b, AppLang.om), b.meanings['om']!.first.text);
      expect(basmalahMeaning(b, AppLang.ar), isNull);
      expect(basmalahMeaning(b, AppLang.so), isNull);
    });
  });

  group('when it shows', () {
    BasmalahPainter painter(WidgetTester t) => t
        .widgetList<CustomPaint>(find.descendant(of: find.byKey(const ValueKey('basmalah')), matching: find.byType(CustomPaint)))
        .map((c) => c.painter)
        .whereType<BasmalahPainter>()
        .single;

    Future<void> waitForArt(WidgetTester t) async {
      for (var i = 0; i < 40 && BasmalahArt.cached == null; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump();
      }
      await t.pump();
      await t.pump(const Duration(milliseconds: 16));
    }

    /// Lets time pass frame by frame, so fades and timers run as on a phone.
    Future<void> wait(WidgetTester t, Duration d) async {
      final steps = (d.inMilliseconds / 50).ceil();
      for (var i = 0; i < steps; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
    }

    AppSettings saved(AppHarness h) =>
        AppSettings.fromJson(jsonDecode(h.settings.get('app_settings')!) as Map<String, Object?>);

    testWidgets('first install: shown once after the walkthrough, then the home screen', (t) async {
      final h = await AppHarness.open(t, settings: {'basmalahShown': false});
      await h.pump(t);
      await waitForArt(t);
      expect(find.byKey(const ValueKey('basmalah')), findsOneWidget);
      expect(saved(h).basmalahShown, isTrue, reason: 'saved at once, so it never shows twice');
      await wait(t, BasmalahMoment.firstTime.total + const Duration(milliseconds: 200));
      expect(find.byKey(const ValueKey('basmalah')), findsNothing);
      await AppHarness.close(t);

      // Next start: not again.
      final h2 = await AppHarness.open(t, settings: {'basmalahShown': true});
      await h2.pump(t);
      await t.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const ValueKey('basmalah')), findsNothing);
      await AppHarness.close(t);
    });

    testWidgets('fresh install: finishing the walkthrough leads to the Basmalah, then home', (t) async {
      final h = await AppHarness.open(t, settings: {'onboarded': false, 'basmalahShown': false, 'language': 'en'});
      await h.pump(t);
      await wait(t, const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('basmalah')), findsNothing, reason: 'not during the walkthrough');
      t.widget<PageView>(find.byType(PageView)).controller!.jumpToPage(5);
      await wait(t, const Duration(milliseconds: 300));
      await t.tap(find.text('Get started'));
      await wait(t, const Duration(milliseconds: 600));
      await waitForArt(t);
      expect(find.byKey(const ValueKey('basmalah')), findsOneWidget);
      await wait(t, BasmalahMoment.firstTime.total + const Duration(milliseconds: 200));
      expect(find.byKey(const ValueKey('basmalah')), findsNothing);
      expect(find.byType(NavigationBar), findsOneWidget, reason: 'the home screen');
      await AppHarness.close(t);
    });

    testWidgets('setting on: shown on every start, at most 1.5 s', (t) async {
      expect(BasmalahMoment.onOpen.total, lessThanOrEqualTo(const Duration(milliseconds: 1500)));
      final h = await AppHarness.open(t, settings: {'basmalahShown': true, 'basmalahOnOpen': true});
      await h.pump(t);
      await waitForArt(t);
      expect(find.byKey(const ValueKey('basmalah')), findsOneWidget);
      await wait(t, const Duration(milliseconds: 1550));
      expect(find.byKey(const ValueKey('basmalah')), findsNothing);
      await AppHarness.close(t);
    });

    testWidgets('tap anywhere continues right away', (t) async {
      final h = await AppHarness.open(t, settings: {'basmalahShown': false});
      await h.pump(t);
      await waitForArt(t);
      await t.tap(find.byKey(const ValueKey('basmalah')));
      await wait(t, BasmalahMoment.firstTime.fadeOut + const Duration(milliseconds: 100));
      expect(find.byKey(const ValueKey('basmalah')), findsNothing);
      await AppHarness.close(t);
    });

    testWidgets('drawn in the theme colour: dark ink in light mode, gold in dark mode', (t) async {
      for (final mode in ['light', 'dark']) {
        final h = await AppHarness.open(t,
            settings: {'basmalahShown': false, 'themeMode': (mode == 'dark' ? ThemeMode.dark : ThemeMode.light).index});
        await h.pump(t);
        await waitForArt(t);
        final ctx = t.element(find.byKey(const ValueKey('basmalah')));
        final theme = Theme.of(ctx);
        expect(theme.brightness, mode == 'dark' ? Brightness.dark : Brightness.light);
        final want = mode == 'dark' ? theme.extension<dynamic>() : null;
        expect(want, isNull); // (no extension lookup needed; colours checked below)
        final color = painter(t).color;
        if (mode == 'light') {
          expect(color, theme.colorScheme.onSurface);
        } else {
          expect(color.computeLuminance(), greaterThan(0.35), reason: 'soft gold on the dark background');
          expect(color, isNot(theme.colorScheme.onSurface));
        }
        await AppHarness.close(t);
      }
    });

    testWidgets('the meaning line uses the app text style (no "missing Material" underline)', (t) async {
      final h = await AppHarness.open(t, settings: {'basmalahShown': false, 'language': 'en'});
      await h.pump(t);
      await waitForArt(t);
      final meaning = find.byKey(const ValueKey('basmalah_meaning'));
      for (var i = 0; i < 60 && meaning.evaluate().isEmpty; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump();
      }
      final ctx = t.element(meaning);
      final style = DefaultTextStyle.of(ctx).style;
      expect(style.decoration, isNot(TextDecoration.underline));
      expect(Material.maybeOf(ctx), isNotNull);
      await AppHarness.close(t);
    });

    testWidgets('reduce motion: no fade, shown fully at once', (t) async {
      final h = await AppHarness.open(t, settings: {'basmalahShown': false});
      t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      await h.pump(t);
      await waitForArt(t);
      final fades = t.widgetList<FadeTransition>(
          find.descendant(of: find.byKey(const ValueKey('basmalah')), matching: find.byType(FadeTransition)));
      expect(fades.every((f) => f.opacity.value == 1.0), isTrue);
      await AppHarness.close(t);
    });
  });
}
