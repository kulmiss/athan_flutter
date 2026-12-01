// ignore: deprecated_member_use (moved to package:material_ui; see README, Flutter version)
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salaad/l10n/tr.dart';

import 'app_harness.dart';

/// TalkBack reads an icon-only button by its tooltip (or a Semantics label
/// around it). Without one it only says "button", so the user can't tell
/// what it does. This opens Home, Qibla, Settings and every Settings page,
/// scrolls each from top to bottom, and lists every icon button with no name.
void main() {
  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 120));
    }
  }

  final vertical = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down);

  testWidgets('every icon button has a name for screen readers', (t) async {
    final unnamed = <String>{};

    bool named(Element e) {
      final b = e.widget as IconButton;
      if ((b.tooltip ?? '').trim().isNotEmpty) return true;
      var ok = false;
      e.visitAncestorElements((a) {
        final w = a.widget;
        if (w is Semantics && (w.properties.label ?? '').trim().isNotEmpty) ok = true;
        return !ok && w is! Scaffold;
      });
      return ok;
    }

    void scan(String where) {
      for (final e in find.byType(IconButton, skipOffstage: false).evaluate()) {
        if (!named(e)) {
          final icon = (e.widget as IconButton).icon;
          final data = icon is Icon ? icon.icon?.codePoint.toRadixString(16) : '$icon';
          unnamed.add('$where: IconButton(icon 0x$data)');
        }
      }
    }

    /// Scans the page, scrolling down until the end of its list.
    Future<void> scanPage(String where) async {
      scan(where);
      for (var i = 0; i < 30; i++) {
        final s = vertical.evaluate().isEmpty ? null : vertical.first;
        if (s == null) break;
        final pos = t.state<ScrollableState>(s).position;
        if (pos.pixels >= pos.maxScrollExtent) break;
        await t.drag(s, const Offset(0, -300));
        await settle(t);
        scan(where);
      }
    }

    final h = await AppHarness.open(t, settings: {'language': 'en'});
    await h.pump(t);
    await settle(t);
    await scanPage('home');

    await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.byIcon(Icons.explore_outlined)));
    await settle(t);
    final ok = find.byKey(const ValueKey('no_compass_ok'));
    if (ok.evaluate().isNotEmpty) {
      await t.ensureVisible(ok);
      await t.pump();
      await t.tap(ok);
      await settle(t);
    }
    scan('qibla');

    await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.byIcon(Icons.tune_outlined)));
    await settle(t);
    await scanPage('settings');
    for (final key in [
      'set_appearance', 'set_athan', 'set_times', 'set_alerts', 'set_silent', 'set_language',
      'set_daily', 'set_timetable', 'set_ramadan', 'set_reliability', 'set_about',
    ]) {
      final text = find.text(tr(key)).first;
      await t.scrollUntilVisible(text, 250, scrollable: vertical.first);
      t.widget<InkWell>(find.ancestor(of: text, matching: find.byType(InkWell)).first).onTap!();
      await settle(t);
      await scanPage(key);
      t.state<NavigatorState>(find.byType(Navigator).first).pop();
      await settle(t);
    }
    await AppHarness.close(t);

    expect(unnamed, isEmpty, reason: unnamed.join('\n'));
  }, timeout: const Timeout(Duration(minutes: 3)));
}
