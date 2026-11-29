import 'dart:convert';

import 'package:flutter/services.dart';

import '../l10n/tr.dart';

/// One meaning line (verbatim from QuranEnc.com) for one ayah.
class Meaning {
  const Meaning(this.text, this.footnotes);
  final String text;
  final String footnotes;
}

/// One card: a single ayah or a short range, exactly as bundled.
class VerseCard {
  const VerseCard({required this.kind, required this.sura, required this.from, required this.to, required this.arabic, required this.meanings});

  /// 'ayah' or 'dua'.
  final String kind;
  final int sura;
  final int from;
  final int to;

  /// Tanzil Uthmani text, one entry per ayah, verbatim.
  final List<String> arabic;

  /// App language -> one meaning per ayah (no Arabic: the Qur'an text is shown).
  final Map<String, List<Meaning>> meanings;

  /// Stable id for bookmarks: "ayah:94:5-6".
  String get id => '$kind:$sura:$from${to != from ? '-$to' : ''}';

  /// "94:5-6" (digits follow the app setting).
  String get ref => Tr.digits('$sura:$from${to != from ? '-$to' : ''}');

  /// Meaning in the app language; English when that language has none.
  /// Arabic: none (the Qur'an text itself is shown).
  List<Meaning>? meaningFor(AppLang lang) {
    if (lang == AppLang.ar) return null;
    return meanings[lang.code] ?? meanings['en'];
  }

  /// Language of the meaning actually shown (for the credit line).
  String? meaningLang(AppLang lang) {
    if (lang == AppLang.ar) return null;
    return meanings.containsKey(lang.code) ? lang.code : 'en';
  }

  static VerseCard fromJson(String kind, Map<String, Object?> j) => VerseCard(
        kind: kind,
        sura: j['sura'] as int,
        from: j['from'] as int,
        to: j['to'] as int,
        arabic: (j['ar'] as List).cast<String>(),
        meanings: (j['tr'] as Map<String, Object?>).map((lang, list) => MapEntry(
              lang,
              (list as List)
                  .map((m) => Meaning('${(m as Map)['text'] ?? ''}', '${m['footnotes'] ?? ''}'))
                  .toList(growable: false),
            )),
      );
}

/// Ayah of the Day and Dua of the Day.
///
/// Text: assets/data/daily_verses.json, built by tools/quran/fetch_verses.py
/// from tools/verse_lists.md (owner-approved references only). Arabic from
/// Tanzil (verbatim, CC BY 3.0); meanings from QuranEnc.com (verbatim). No
/// text is written in the app; tools/quran/fetch_verses.py --verify checks
/// every character against the sources.
class DailyContent {
  const DailyContent(this.ayahs, this.duas, this.surahs, this.translators, {this.basmalah});
  final List<VerseCard> ayahs;
  final List<VerseCard> duas;

  /// Surah names from Tanzil metadata: (Arabic, transliteration).
  final List<(String, String)> surahs;

  /// App language -> translator / centre name (QuranEnc title).
  final Map<String, String> translators;

  /// Qur'an 1:1 (Tanzil text and QuranEnc meanings, verbatim) for the
  /// Basmalah screen.
  final VerseCard? basmalah;

  static const asset = 'assets/data/daily_verses.json';
  static const empty = DailyContent([], [], [], {});
  bool get isEmpty => ayahs.isEmpty || duas.isEmpty;

  static Future<DailyContent> load({AssetBundle? bundle}) async {
    final String raw;
    try {
      // cache: false: parsed once into this object; no second copy of the raw text.
      raw = await (bundle ?? rootBundle).loadString(asset, cache: false);
    } catch (_) {
      return empty;
    }
    return parse(raw);
  }

  static DailyContent parse(String raw) {
    final j = jsonDecode(raw) as Map<String, Object?>;
    List<VerseCard> list(String k) =>
        (j[k] as List).map((e) => VerseCard.fromJson(k, e as Map<String, Object?>)).toList(growable: false);
    final surahs = (j['surahs'] as List).map((e) => ('${(e as Map)['ar']}', '${e['tr']}')).toList(growable: false);
    final tr = ((j['sources'] as Map)['meanings'] as Map)['translations'] as Map;
    final names = tr.map((lang, v) {
      final title = '${(v as Map)['title'] ?? ''}';
      final i = title.indexOf(' - ');
      return MapEntry('$lang', i < 0 ? title : title.substring(i + 3));
    });
    final b = j['basmalah'] as Map<String, Object?>?;
    final basmalah = b == null
        ? null
        : VerseCard.fromJson('basmalah', {
            'sura': b['sura'],
            'from': b['aya'],
            'to': b['aya'],
            'ar': [b['ar']],
            'tr': (b['tr'] as Map).map((k, v) => MapEntry('$k', [v])),
          });
    return DailyContent(list('ayah'), list('dua'), surahs, names, basmalah: basmalah);
  }

  /// "Al-Baqara" (or its Arabic name in Arabic).
  String surahName(int sura) {
    if (sura < 1 || sura > surahs.length) return '$sura';
    final (ar, latin) = surahs[sura - 1];
    return Tr.lang == AppLang.ar ? ar : latin;
  }

  VerseCard? byId(String id) {
    for (final c in [...ayahs, ...duas]) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// Days since 1970-01-01 of the local calendar date.
  static int epochDay(DateTime local) =>
      DateTime.utc(local.year, local.month, local.day).millisecondsSinceEpoch ~/ 86400000;

  /// Same card for everyone on a given day, offline. Steps through the list
  /// with a stride that is coprime with its length, so every card appears
  /// exactly once before any card repeats, in a varied (not list) order.
  static int pick(int day, int n, {int salt = 0}) {
    if (n <= 1) return 0;
    var k = (n * 0.618).round().clamp(1, n - 1);
    while (_gcd(k, n) != 1) {
      k = k + 1 >= n ? 1 : k + 1;
    }
    return ((day + salt) % n) * k % n;
  }

  static int _gcd(int a, int b) => b == 0 ? a : _gcd(b, a % b);

  VerseCard ayahFor(DateTime d) => ayahs[pick(epochDay(d), ayahs.length)];
  VerseCard duaFor(DateTime d) => duas[pick(epochDay(d), duas.length, salt: 17)];
}
