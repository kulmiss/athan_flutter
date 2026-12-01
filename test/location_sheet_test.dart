// ignore: deprecated_member_use (moved to package:material_ui; see README, Flutter version)
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salaad/data/cities.dart';
import 'package:salaad/features/settings/location_sheet.dart';
import 'package:salaad/features/shell/app_shell.dart';

import 'app_harness.dart';
import 'real_fonts.dart';

/// City picker: every row shows the whole city and country name, also with
/// the phone's text at 1.3x and 2x (Dec 2026 bug hunt: rows had a fixed
/// 60-pixel height, so big text was cut off without any error).
void main() {
  setUpAll(loadRealFonts);

  for (final scale in [1.0, 1.3, 2.0]) {
    testWidgets('city rows are not cut at text ${scale}x', (t) async {
      final h = await AppHarness.open(t);
      await h.pump(t, textScale: scale);
      LocationSheet.show(t.element(find.byType(AppShell)));
      await t.pump(const Duration(milliseconds: 500));

      // The first city, and the longest city and country names (searched, so
      // their row is on screen).
      for (final query in [null, 'Bandar Seri', 'Sarajevo']) {
        if (query != null) {
          await t.enterText(find.byType(TextField), query);
          await t.pump(const Duration(milliseconds: 300));
        }
        final city = query == null ? kCities.first : kCities.firstWhere((c) => c.name.startsWith(query));
        final tile = find.ancestor(of: find.text(city.name), matching: find.byType(ListTile)).first;
        final row = t.getRect(find.ancestor(of: tile, matching: find.byType(KeyedSubtree)).first);
        for (final label in [city.name, city.country]) {
          final text = find.descendant(of: tile, matching: find.text(label)).first;
          final r = t.getRect(text);
          expect(r.top >= row.top - 0.5 && r.bottom <= row.bottom + 0.5, isTrue,
              reason: '"$label" ($r) must fit inside its row ($row)');
          // Whole text shown: no "…" and no cut lines.
          final p = t.renderObject<RenderParagraph>(find.descendant(of: text, matching: find.byType(RichText)).first);
          expect(p.didExceedMaxLines, isFalse, reason: '"$label" is cut');
        }
      }
      Navigator.of(t.element(find.byType(TextField))).pop();
      await t.pump(const Duration(milliseconds: 500));
      await AppHarness.close(t);
    });
  }
}
