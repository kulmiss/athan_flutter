import 'dart:convert';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/services.dart' show AssetBundle, rootBundle;
import 'package:flutter/widgets.dart';

/// The five app languages. The order here is the order on the picker.
enum AppLang { en, ar, so, om, am }

extension AppLangX on AppLang {
  String get code => name;

  /// Each language in its own name and script (never translated).
  String get nativeName => const {
        AppLang.en: 'English',
        AppLang.ar: 'العربية',
        AppLang.so: 'Soomaali',
        AppLang.om: 'Afaan Oromoo',
        AppLang.am: 'አማርኛ',
      }[this]!;

  bool get rtl => this == AppLang.ar;

  static AppLang? fromCode(String? code) {
    for (final l in AppLang.values) {
      if (l.code == code) return l;
    }
    return null;
  }
}

/// Lightweight translations.
///
/// * Only the chosen language is loaded (one small JSON asset, ~1 ms).
/// * Strings use ICU-style messages: `{name}` placeholders and
///   `{n, plural, one{# minute} other{# minutes}}` (CLDR plural rules for
///   every app language, including Arabic zero/one/two/few/many/other).
/// * Works without a BuildContext, so providers, notifications and share
///   texts use the same strings as the screens.
///
/// Files: assets/i18n/<code>.json. English is the reference; the test
/// `test/l10n_test.dart` fails if any language misses a key or a placeholder.
class Tr {
  Tr._();

  static AppLang lang = AppLang.en;
  static Map<String, String> _m = const {};

  /// Arabic only: show Arabic-Indic digits instead of 0123 (Settings → Language).
  static bool arabicDigits = false;

  static bool get rtl => lang.rtl;
  static TextDirection get direction => lang.rtl ? TextDirection.rtl : TextDirection.ltr;

  /// The phone's language if it is one of ours, else English.
  static AppLang phoneLang() {
    for (final loc in PlatformDispatcher.instance.locales) {
      final l = AppLangX.fromCode(loc.languageCode);
      if (l != null) return l;
    }
    return AppLang.en;
  }

  /// Setting value → language. '' (not chosen yet) and 'system' follow the phone.
  static AppLang resolve(String setting) => AppLangX.fromCode(setting) ?? phoneLang();

  static final Map<AppLang, Map<String, String>> _cache = {};

  static Future<Map<String, String>> _read(AppLang l, AssetBundle bundle) async {
    final hit = _cache[l];
    if (hit != null) return hit;
    // cache: false: our own map cache below is the only cache (no shared
    // pending futures between the picker's warm-up and a real switch).
    final raw = await bundle.loadString('assets/i18n/${l.code}.json', cache: false);
    final map = (jsonDecode(raw) as Map<String, Object?>)
        .map((k, v) => MapEntry(k, v is String ? v : ''))
      ..removeWhere((k, _) => k.startsWith('@'));
    return _cache[l] = map;
  }

  static Future<void> load(AppLang l, {AssetBundle? bundle}) async {
    _m = await _read(l, bundle ?? rootBundle);
    lang = l;
    // Only the language in use stays in memory afterwards.
    _cache.removeWhere((k, _) => k != l);
  }

  /// Parses a language ahead of time (the language list is open), so a tap
  /// switches without waiting for the asset.
  static Future<void> prefetch(AppLang l, {AssetBundle? bundle}) async {
    try {
      await _read(l, bundle ?? rootBundle);
    } catch (_) {}
  }

  /// Tests: use an in-memory table.
  @visibleForTesting
  static void useTable(AppLang l, Map<String, String> table) {
    lang = l;
    _m = table;
  }

  static bool has(String key) => _m.containsKey(key);

  /// Western → Arabic-Indic digits when the user chose them.
  static String digits(String s) {
    if (!(arabicDigits && lang == AppLang.ar)) return s;
    final b = StringBuffer();
    for (final c in s.codeUnits) {
      b.writeCharCode(c >= 0x30 && c <= 0x39 ? c - 0x30 + 0x0660 : c);
    }
    return b.toString();
  }

  /// CLDR cardinal plural category for an integer in the current language.
  static String pluralCategory(int n, [AppLang? l]) {
    n = n.abs();
    switch (l ?? lang) {
      case AppLang.ar:
        if (n == 0) return 'zero';
        if (n == 1) return 'one';
        if (n == 2) return 'two';
        final r = n % 100;
        if (r >= 3 && r <= 10) return 'few';
        if (r >= 11 && r <= 99) return 'many';
        return 'other';
      case AppLang.am:
        return n <= 1 ? 'one' : 'other'; // i = 0 or n = 1
      case AppLang.en:
      case AppLang.so:
      case AppLang.om:
        return n == 1 ? 'one' : 'other';
    }
  }

  /// Formats an ICU message. Exposed for tests.
  static String format(String msg, Map<String, Object?> args) {
    if (!msg.contains('{')) return msg;
    final out = StringBuffer();
    var i = 0;
    while (i < msg.length) {
      final c = msg[i];
      if (c != '{') {
        out.write(c);
        i++;
        continue;
      }
      final end = _matching(msg, i);
      if (end < 0) {
        out.write(msg.substring(i));
        break;
      }
      out.write(_arg(msg.substring(i + 1, end), args));
      i = end + 1;
    }
    return out.toString();
  }

  static int _matching(String s, int open) {
    var depth = 0;
    for (var i = open; i < s.length; i++) {
      if (s[i] == '{') depth++;
      if (s[i] == '}' && --depth == 0) return i;
    }
    return -1;
  }

  static String _arg(String body, Map<String, Object?> args) {
    final comma = body.indexOf(',');
    if (comma < 0) {
      final v = args[body.trim()];
      if (v == null) return '{$body}';
      return v is num ? digits('$v') : '$v';
    }
    final name = body.substring(0, comma).trim();
    final rest = body.substring(comma + 1);
    final comma2 = rest.indexOf(',');
    if (comma2 < 0 || rest.substring(0, comma2).trim() != 'plural') return '{$body}';
    final n = (args[name] as num?)?.toInt() ?? 0;
    final cases = <String, String>{};
    var s = rest.substring(comma2 + 1);
    while (true) {
      final open = s.indexOf('{');
      if (open < 0) break;
      final close = _matching(s, open);
      if (close < 0) break;
      cases[s.substring(0, open).trim()] = s.substring(open + 1, close);
      s = s.substring(close + 1);
    }
    final pick = cases['=$n'] ?? cases[pluralCategory(n)] ?? cases['other'] ?? '';
    return format(pick.replaceAll('#', digits('$n')), args);
  }
}

/// Translate [key]. Missing keys show the key itself (tests prevent this).
String tr(String key, [Map<String, Object?> args = const {}]) {
  final m = Tr._m[key];
  if (m == null) return key;
  return args.isEmpty && !m.contains('{') ? m : Tr.format(m, args);
}
