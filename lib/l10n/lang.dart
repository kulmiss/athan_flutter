import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'tr.dart';

/// Language switching without a restart.
///
/// The new strings are loaded (a few ms), then every element is marked dirty
/// so the *same* widget tree rebuilds in the next frame: the route stack,
/// scroll positions, open sheets/dialogs, text fields, animations, the
/// countdown and the compass all keep their state. Only the text (and, for
/// Arabic, the direction) changes.
class LangSwitch {
  LangSwitch._();

  /// Duration of the last switch (load + rebuild request), for tests and
  /// Diagnostics.
  static Duration lastSwitch = Duration.zero;

  static Future<void> apply(AppLang lang, {bool arabicDigits = false}) async {
    final sw = Stopwatch()..start();
    if (lang == AppLang.am) unawaited(EthiopicFont.ensure());
    await Tr.load(lang);
    Tr.arabicDigits = arabicDigits;
    rebuildAll();
    lastSwitch = sw.elapsed;
  }

  /// Marks every mounted element for rebuild (const widgets included).
  static void rebuildAll() {
    final root = WidgetsBinding.instance.rootElement;
    if (root == null) return;
    void visit(Element e) {
      e.markNeedsBuild();
      e.visitChildren(visit);
    }

    root.visitChildren(visit);
  }

  /// Warm the asset cache so a tap on a language is instant.
  static void preload() {
    for (final l in AppLang.values) {
      unawaited(Tr.prefetch(l));
    }
    unawaited(EthiopicFont.ensure());
  }
}

/// Noto Sans Ethiopic (SIL Open Font Licence), bundled but registered only
/// when Amharic is used, so other languages pay nothing at start-up.
class EthiopicFont {
  EthiopicFont._();

  static const family = 'NotoSansEthiopic';
  static const asset = 'assets/fonts/NotoSansEthiopic.ttf';
  static Future<void>? _loading;
  static bool loaded = false;

  static Future<void> ensure() => _loading ??= () async {
        try {
          final loader = FontLoader(family)..addFont(rootBundle.load(asset));
          await loader.load();
          loaded = true;
          LangSwitch.rebuildAll(); // repaint any text drawn with the fallback
        } catch (_) {
          // Android ships an Ethiopic system font; the app still renders.
        }
      }();
}
