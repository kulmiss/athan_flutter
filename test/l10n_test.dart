import 'dart:convert';
import 'dart:io';

import 'package:salaad/core/ui/widgets.dart';
import 'package:salaad/core/prayer/hijri.dart';
import 'package:salaad/core/prayer/prayer_calculator.dart';
import 'package:salaad/l10n/tr.dart';
import 'package:flutter_test/flutter_test.dart';

import 'flutter_test_config.dart';

/// Every language: all keys, no empty strings, same placeholders as English,
/// valid plurals, nothing left in English except names. Also native Android
/// strings for every language, and formatting (plurals, digits, dates).
void main() {
  final en = readLang(AppLang.en);
  final others = [for (final l in AppLang.values) if (l != AppLang.en) l];

  // Placeholders: {name} or {name, plural, ...}, ignoring words inside plural branches.
  Set<String> placeholders(String s) => {
        for (final m in RegExp(r'(?<!one)(?<!two)(?<!few)(?<!many)(?<!zero)(?<!other)(?<!=\d)\{(\w+)\s*[,}]').allMatches(s)) m[1]!,
      };

  // Proper names, numbers and patterns that are correctly identical to English.
  const sameAsEnglishOk = {
    'so': {'hijri_m2', 'hijri_m7', 'method_kuwait', 'method_kuwait_region', 'method_qatar', 'method_qatar_region',
      'method_singapore', 'method_singapore_region', 'month_short_1', 'month_short_2', 'month_short_3', 'month_short_6',
      'nav_qibla', 'qibla_km', 'radio_247', 'region_kuwait', 'region_qatar', 'daily_surah_ref'},
    'om': {'hijri_m1', 'hijri_m2', 'hijri_m7', 'method_qatar', 'method_qatar_region', 'radio_247', 'radio_style_hafs',
      'region_qatar', 'daily_surah_ref'},
    'am': {'radio_247', 'daily_surah_ref'},
    'ar': <String>{},
  };

  test('Somali, Oromo, Amharic and Arabic are marked for native review', () {
    for (final l in others) {
      final raw = jsonDecode(File('assets/i18n/${l.code}.json').readAsStringSync()) as Map<String, Object?>;
      expect(raw['@@status'], 'needs native review', reason: l.code);
      expect(File('tools/l10n/review/review_${l.code}.csv').existsSync(), isTrue, reason: l.code);
    }
  });

  test('English reference file is complete and clean', () {
    expect(en.length, greaterThan(450));
    for (final e in en.entries) {
      expect(e.value.trim(), isNotEmpty, reason: e.key);
    }
  });

  for (final l in others) {
    group('${l.code} (${l.nativeName})', () {
      final m = readLang(l);

      test('has every key, no extra keys, nothing empty', () {
        expect(m.keys.toSet().difference(en.keys.toSet()), isEmpty, reason: 'extra keys');
        expect(en.keys.toSet().difference(m.keys.toSet()), isEmpty, reason: 'missing keys');
        for (final e in m.entries) {
          expect(e.value.trim(), isNotEmpty, reason: e.key);
        }
      });

      test('keeps every placeholder', () {
        for (final k in en.keys) {
          expect(placeholders(m[k]!), placeholders(en[k]!), reason: '$k: "${m[k]}"');
        }
      });

      test('plural messages are valid and have an "other" case', () {
        for (final e in m.entries.where((e) => e.value.contains(', plural,'))) {
          expect(e.value, contains('other{'), reason: e.key);
          for (final n in [0, 1, 2, 3, 5, 11, 100]) {
            useLang(l);
            final out = Tr.format(e.value, {'n': n, 'vol': 80});
            expect(out.contains('{') || out.contains('}'), isFalse, reason: '${e.key} n=$n -> $out');
          }
        }
        useLang(AppLang.en);
      });

      test('no English left behind (only names may match)', () {
        final leftovers = [
          for (final k in en.keys)
            if (m[k] == en[k] &&
                RegExp(r'[A-Za-z]{2,}').hasMatch(en[k]!.replaceAll(RegExp(r'\{[^}]*\}'), '')) &&
                !sameAsEnglishOk[l.code]!.contains(k))
              '$k = ${en[k]}',
        ];
        expect(leftovers, isEmpty, reason: leftovers.join('\n'));
      });

      test('no AI-made religious text: no Qur\'an, du\'a or Athan wording in the UI strings', () {
        // The interface may name things ("Athan", "Dua of the day") but never
        // quote them. Long Arabic passages would be a red flag.
        for (final e in m.entries) {
          final arabicRun = RegExp(r'[\u0600-\u06FF][\u0600-\u06FF\u064B-\u065F\s]{60,}');
          if (l == AppLang.ar) continue; // the Arabic UI is Arabic by design
          expect(arabicRun.hasMatch(e.value), isFalse, reason: e.key);
        }
      });
    });
  }

  group('plural rules (CLDR)', () {
    test('Arabic zero/one/two/few/many/other', () {
      expect([0, 1, 2, 3, 10, 11, 99, 100, 102].map((n) => Tr.pluralCategory(n, AppLang.ar)).toList(),
          ['zero', 'one', 'two', 'few', 'few', 'many', 'many', 'other', 'other']);
    });
    test('Amharic: 0 and 1 are "one"', () {
      expect(Tr.pluralCategory(0, AppLang.am), 'one');
      expect(Tr.pluralCategory(1, AppLang.am), 'one');
      expect(Tr.pluralCategory(2, AppLang.am), 'other');
    });
    test('English, Somali, Oromo: 1 is "one"', () {
      for (final l in [AppLang.en, AppLang.so, AppLang.om]) {
        expect(Tr.pluralCategory(1, l), 'one');
        expect(Tr.pluralCategory(0, l), 'other');
        expect(Tr.pluralCategory(5, l), 'other');
      }
    });
    test('"1 minute" vs "5 minutes" in English, Arabic forms', () {
      useLang(AppLang.en);
      expect(tr('common_minutes', {'n': 1}), '1 minute');
      expect(tr('common_minutes', {'n': 5}), '5 minutes');
      useLang(AppLang.ar);
      expect(tr('common_minutes', {'n': 1}), 'دقيقة واحدة');
      expect(tr('common_minutes', {'n': 2}), 'دقيقتان');
      expect(tr('common_minutes', {'n': 5}), '5 دقائق');
      expect(tr('common_minutes', {'n': 20}), '20 دقيقة');
      useLang(AppLang.en);
    });
  });

  group('digits, times and dates', () {
    tearDown(() => useLang(AppLang.en));

    test('Arabic uses Western digits by default, Arabic-Indic when chosen', () {
      useLang(AppLang.ar);
      final t = DateTime(2026, 11, 16, 17, 5);
      expect(timeLabel(t, use24h: false), '5:05 م');
      useLang(AppLang.ar, arabicDigits: true);
      expect(timeLabel(t, use24h: false), '٥:٠٥ م');
      expect(formatTime(t, use24h: true), '١٧:٠٥');
    });

    test('Arabic-Indic digits never leak into other languages', () {
      useLang(AppLang.so, arabicDigits: true);
      expect(formatTime(DateTime(2026, 1, 1, 9, 30), use24h: true), '09:30');
    });

    test('prayer, weekday, month and Hijri names come from the language file', () {
      for (final l in AppLang.values) {
        useLang(l);
        final m = readLang(l);
        expect(Prayer.fajr.label, m['prayer_fajr']);
        expect(weekdayName(DateTime.friday), m['day_5']);
        expect(monthName(11), m['month_11']);
        expect(const HijriDate(1448, 9, 1).monthName, m['hijri_m9']);
      }
    });

    test('Arabic prayer name is not repeated next to the Arabic label', () {
      useLang(AppLang.ar);
      expect(Prayer.maghrib.arabic, isEmpty);
      useLang(AppLang.so);
      expect(Prayer.maghrib.arabic, '\u2068المغرب\u2069');
    });

    test('relative times', () {
      useLang(AppLang.en);
      expect(relTime(const Duration(minutes: 25)), 'in 25 min');
      expect(relTime(const Duration(hours: -1, minutes: -5)), '1 h 5 min ago');
      useLang(AppLang.so);
      expect(relTime(const Duration(minutes: 25)), '25 daq kadib');
    });
  });

  group('native Android strings', () {
    final res = Directory('android/app/src/main/res');
    Set<String> names(File f) => {
          for (final m in RegExp(r'<(?:string|plurals|string-array) name="([^"]+)"').allMatches(f.readAsStringSync())) m[1]!,
        };
    final base = names(File('${res.path}/values/strings_l10n.xml'));

    test('English native strings exist', () => expect(base.length, greaterThan(60)));

    for (final l in others) {
      test('values-${l.code} has every native string', () {
        final f = File('${res.path}/values-${l.code}/strings_l10n.xml');
        expect(f.existsSync(), isTrue);
        final n = names(f);
        expect(base.difference(n), isEmpty, reason: 'missing in ${l.code}');
      });

      test('values-${l.code} prayer names match the app', () {
        final xml = File('${res.path}/values-${l.code}/strings_l10n.xml').readAsStringSync();
        final m = readLang(l);
        for (final p in ['fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha']) {
          expect(xml, contains('<item>${m['prayer_$p']!.replaceAll("'", "\\'")}</item>'), reason: p);
        }
      });

      test('values-${l.code} keeps format arguments', () {
        final en = File('${res.path}/values/strings_l10n.xml').readAsStringSync();
        final xx = File('${res.path}/values-${l.code}/strings_l10n.xml').readAsStringSync();
        for (final m in RegExp(r'<string name="([^"]+)">([^<]*)</string>').allMatches(en)) {
          final args = RegExp(r'%\d\$s').allMatches(m[2]!).map((a) => a[0]).toSet();
          final other = RegExp('<string name="${m[1]}">([^<]*)</string>').firstMatch(xx)?[1] ?? '';
          expect(RegExp(r'%\d\$s').allMatches(other).map((a) => a[0]).toSet(), args, reason: '${l.code} ${m[1]}');
        }
      });

      test('values-${l.code} translates the widget picker descriptions', () {
        final xx = File('${res.path}/values-${l.code}/strings_l10n.xml').readAsStringSync();
        final en = File('${res.path}/values/strings.xml').readAsStringSync();
        for (final m in RegExp(r'<string name="(widget_\w+_desc)"').allMatches(en)) {
          expect(xx, contains('name="${m[1]}"'), reason: m[1]);
        }
      });
    }
  });

  test('ICU formatter handles nested placeholders and exact matches', () {
    expect(Tr.format('{n, plural, =0{none} one{# item} other{# items}} for {who}', {'n': 0, 'who': 'you'}), 'none for you');
    expect(Tr.format('{n, plural, one{# item} other{# items}}', {'n': 3}), '3 items');
    expect(Tr.format('plain', {}), 'plain');
    expect(Tr.format('{missing}', {}), '{missing}');
    expect(jsonEncode(Tr.format('a {x} b', {'x': 1})), '"a 1 b"');
  });
}
