// ignore: deprecated_member_use (moved to package:material_ui; see README, Flutter version)
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salaad/l10n/tr.dart';

import 'app_harness.dart';
import 'real_fonts.dart';

/// Qibla on a phone without a compass (the sun guide): nothing overflows with
/// the phone's text at 2x in any language (Dec 2026 bug hunt: Somali overflowed
/// by 75 px and Oromo by 32 px), and at normal size the compass keeps its size.
void main() {
  setUpAll(loadRealFonts);

  Future<Size> openQibla(WidgetTester t, AppLang lang, double scale, List<String> errors) async {
    final old = FlutterError.onError;
    FlutterError.onError = (d) => errors.add(d.exceptionAsString().split('\n').first);
    final h = await AppHarness.open(t, settings: {'language': lang.code});
    await h.pump(t, textScale: scale);
    await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.byIcon(Icons.explore_outlined)));
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    FlutterError.onError = old;
    final compass = find.byWidgetPredicate((w) => w is AspectRatio && w.aspectRatio == 1);
    final size = compass.evaluate().isEmpty ? Size.zero : t.getSize(compass.first);
    return size;
  }

  for (final lang in AppLang.values) {
    testWidgets('no-compass Qibla fits at text 2x in ${lang.code}', (t) async {
      final errors = <String>[];
      await openQibla(t, lang, 2.0, errors);
      expect(errors, isEmpty);
      await AppHarness.close(t);
    });
  }

  testWidgets('at normal text size the compass is as big as before', (t) async {
    final errors = <String>[];
    final size = await openQibla(t, AppLang.en, 1.0, errors);
    expect(errors, isEmpty);
    // 360-wide phone, 20 px page padding each side: the face fills the width.
    expect(size.width, greaterThanOrEqualTo(300));
    await AppHarness.close(t);
  });
}
