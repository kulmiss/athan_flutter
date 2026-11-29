import 'dart:io';

import 'package:salaad/core/theme/app_theme.dart';
import 'package:salaad/data/daily_content.dart';
import 'package:salaad/features/home/daily_card.dart';
import 'package:salaad/l10n/tr.dart';
// ignore: deprecated_member_use (moved to package:material_ui; see README, Flutter version)
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:salaad/state/providers.dart';

import 'flutter_test_config.dart';

/// Ayah / Dua cards with the real bundled text: every language, a small
/// phone, large text, collapsed and expanded, no overflow; daily pick rules.
void main() {
  final content = DailyContent.parse(File('assets/data/daily_verses.json').readAsStringSync());

  group('daily pick', () {
    test('same card for everyone on a day; every card once before any repeats', () {
      for (final list in [content.ayahs, content.duas]) {
        final n = list.length;
        final seen = <int>{for (var d = 20000; d < 20000 + n; d++) DailyContent.pick(d, n)};
        expect(seen.length, n, reason: 'a full cycle shows every card exactly once');
        expect(DailyContent.pick(20500, n), DailyContent.pick(20500, n));
      }
      final day = DateTime(2026, 11, 16);
      expect(content.ayahFor(day).id, content.ayahFor(DateTime(2026, 11, 16, 23, 59)).id);
      expect(content.ayahFor(day).id, isNot(content.ayahFor(DateTime(2026, 11, 17)).id));
    });

    test('meaning language: own language, English fallback, none in Arabic', () {
      final c = content.ayahs.first;
      expect(c.meaningLang(AppLang.so), 'so');
      expect(c.meaningLang(AppLang.om), 'om');
      expect(c.meaningLang(AppLang.am), 'am');
      expect(c.meaningLang(AppLang.en), 'en');
      expect(c.meaningFor(AppLang.ar), isNull);
      final noSo = VerseCard(kind: 'ayah', sura: 1, from: 1, to: 1, arabic: const ['x'], meanings: {'en': c.meanings['en']!});
      expect(noSo.meaningLang(AppLang.so), 'en');
    });

    test('ids are unique (bookmarks)', () {
      final ids = [...content.ayahs, ...content.duas].map((c) => c.id).toList();
      expect(ids.toSet().length, ids.length);
    });
  });

  // The longest texts are the hardest for layout.
  VerseCard longest(List<VerseCard> l) => (l.toList()..sort((a, b) =>
          b.arabic.join().length + (b.meanings['am']?.map((m) => m.text).join().length ?? 0) -
          a.arabic.join().length - (a.meanings['am']?.map((m) => m.text).join().length ?? 0)))
      .first;
  final cards = [longest(content.ayahs), longest(content.duas), content.ayahs.firstWhere((c) => c.sura == 94)];

  late Box<String> box;
  setUpAll(() async {
    Hive.init(Directory.systemTemp.createTempSync('daily_').path);
    box = await Hive.openBox<String>('s');
  });

  for (final lang in AppLang.values) {
    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets('cards fit: ${lang.code}, text x$scale, 360 px', (t) async {
        useLang(lang);
        t.view.physicalSize = const Size(360 * 2, 2400 * 2);
        t.view.devicePixelRatio = 2;
        addTearDown(t.view.reset);
        for (final expand in [false, true]) {
          await t.pumpWidget(ProviderScope(
            overrides: [settingsBoxProvider.overrideWithValue(box)],
            child: MaterialApp(
              theme: AppTheme.light(),
              builder: (context, child) => Directionality(textDirection: Tr.direction, child: child!),
              home: MediaQuery(
                data: MediaQueryData(size: const Size(360, 2400), textScaler: TextScaler.linear(scale)),
                child: Scaffold(
                  body: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Builder(builder: (context) {
                      final c = context.waqt;
                      return Column(children: [
                        for (final v in cards)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: DailyItemCard(
                              label: tr(v.kind == 'dua' ? 'daily_dua' : 'daily_ayah'),
                              icon: Icons.menu_book_rounded,
                              accent: v.kind == 'dua' ? c.gold : c.emerald,
                              card: v,
                              content: content,
                            ),
                          ),
                      ]);
                    }),
                  ),
                ),
              ),
            ),
          ));
          if (expand) {
            for (final f in find.byWidgetPredicate((w) => w.key is ValueKey && '${(w.key as ValueKey).value}'.startsWith('more_')).evaluate().toList()) {
              await t.tap(find.byWidget(f.widget));
              await t.pump(const Duration(milliseconds: 300));
            }
          }
          expect(t.takeException(), isNull, reason: '${lang.code} x$scale expanded=$expand');
          // The reference and the source credit are always visible.
          expect(find.textContaining('QuranEnc.com').evaluate().isNotEmpty || lang == AppLang.ar, isTrue);
          expect(find.textContaining('Tanzil').evaluate().isNotEmpty || lang != AppLang.ar, isTrue);
        }
        useLang(AppLang.en);
      });
    }
  }
}
