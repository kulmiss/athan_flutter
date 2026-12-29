// ignore: deprecated_member_use (moved to package:material_ui; see README, Flutter version)
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salaad/l10n/tr.dart';

import 'app_harness.dart';

/// A saved value outside a slider's range (an older version's limits, a
/// damaged file) must not break the page: Flutter's Slider throws when its
/// value is outside min..max. The Athan volume slider already clamps; the
/// silent-mode duration slider (5..60 min) did not.
void main() {
  for (final minutes in [0, 600]) {
    testWidgets('silent mode page opens with a saved duration of $minutes min', (t) async {
      final h = await AppHarness.open(t, settings: {'language': 'en', 'silentEnabled': true, 'silentDuration': minutes});
      await h.pump(t);
      await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.byIcon(Icons.tune_outlined)));
      for (var i = 0; i < 4; i++) {
        await t.pump(const Duration(milliseconds: 120));
      }
      final vertical = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down);
      final row = find.text(tr('set_silent')).first;
      await t.scrollUntilVisible(row, 250, scrollable: vertical.first);
      t.widget<InkWell>(find.ancestor(of: row, matching: find.byType(InkWell)).first).onTap!();
      for (var i = 0; i < 4; i++) {
        await t.pump(const Duration(milliseconds: 120));
      }
      await t.scrollUntilVisible(find.byType(Slider), 250, scrollable: vertical.first);
      expect(t.takeException(), isNull);
      expect(find.byType(Slider), findsOneWidget);
      await AppHarness.close(t);
    });
  }

  // DropdownButton throws when its value is not one of its items.
  testWidgets('alerts page opens with a saved reminder of 25 min (not in the list)', (t) async {
    final h = await AppHarness.open(t, settings: {'language': 'en', 'preReminder': 25});
    await h.pump(t);
    await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.byIcon(Icons.tune_outlined)));
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 120));
    }
    final vertical = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down);
    final row = find.text(tr('set_alerts')).first;
    await t.scrollUntilVisible(row, 250, scrollable: vertical.first);
    t.widget<InkWell>(find.ancestor(of: row, matching: find.byType(InkWell)).first).onTap!();
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 120));
    }
    expect(t.takeException(), isNull);
    expect(find.byType(DropdownButton<int>), findsOneWidget);
    expect(find.text(tr('common_min', {'n': 25})), findsWidgets, reason: 'the saved value is still shown');
    await AppHarness.close(t);
  });
}

