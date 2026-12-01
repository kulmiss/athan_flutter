// ignore: deprecated_member_use (moved to package:material_ui; see README, Flutter version)
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salaad/features/shell/app_shell.dart';
import 'package:salaad/features/timetable/timetable_screen.dart';

import 'app_harness.dart';
import 'real_fonts.dart';

/// Monthly timetable: no cut or overflowing text with the phone's text at
/// 1.3x and 2x, in 12- and 24-hour time (Dec 2026 bug hunt: rows had a fixed
/// 52-pixel height).
void main() {
  setUpAll(loadRealFonts);

  for (final scale in [1.0, 1.3, 2.0]) {
    for (final h24 in [false, true]) {
      testWidgets('timetable fits at text ${scale}x, ${h24 ? '24' : '12'}-hour', (t) async {
        final h = await AppHarness.open(t, settings: {'use24h': h24});
        await h.pump(t, textScale: scale);
        TimetableScreen.open(t.element(find.byType(AppShell)));
        await t.pump();
        await t.pump(const Duration(milliseconds: 600));
        await t.pump(const Duration(milliseconds: 600));
        expect(find.byType(TimetableScreen), findsOneWidget);
        final list = find.descendant(of: find.byType(TimetableScreen), matching: find.byType(ListView));
        final cut = <String>[];
        for (final e in find.descendant(of: list, matching: find.byType(RichText)).evaluate()) {
          final p = e.renderObject! as RenderParagraph;
          final text = p.text.toPlainText();
          if (p.didExceedMaxLines) cut.add('$text: too many lines');
          // A one-line time or day must stay on one line (no wrapping into the next row).
          final one = TextPainter(text: p.text, textDirection: p.textDirection, textScaler: p.textScaler, maxLines: 1)
            ..layout();
          final lines = (p.size.height / one.height).round();
          if (lines > 1) cut.add('$text: wraps to $lines lines (${p.size}, one line ${one.size}, codes ${text.codeUnits})');
          final box = t.getRect(find.byElementPredicate((x) => x == e));
          final row = t.getRect(find.ancestor(of: find.byElementPredicate((x) => x == e), matching: find.byType(KeyedSubtree)).first);
          if (box.bottom > row.bottom + 0.5 || box.top < row.top - 0.5) cut.add('$text: outside its row');
        }
        expect(cut, isEmpty, reason: cut.take(6).join('\n'));
        expect(t.takeException(), isNull);
        await AppHarness.close(t);
      });
    }
  }
}
