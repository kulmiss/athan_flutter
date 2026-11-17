import 'dart:convert';

import 'package:athan/data/settings.dart';
// ignore: deprecated_member_use (moved to package:material_ui; see README, Flutter version)
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_harness.dart';

/// Onboarding shows crash reports, usage statistics and announcements once.
/// All three start on (owner's choice) and the user can turn any of them off.
void main() {
  // The onboarding illustrations loop forever, so pumpAndSettle never ends.
  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('onboarding consent step: all on, the user turns one off', (t) async {
    final h = await AppHarness.open(t, settings: {'onboarded': false, 'language': 'en', 'location': null});
    await h.pump(t);
    // Page 5 of 6 (after welcome, times, Qibla, widgets). Jump there: the
    // illustrations on the pages before don't fit the square test font.
    t.widget<PageView>(find.byType(PageView)).controller!.jumpToPage(4);
    await settle(t);
    expect(find.text('Help improve Salaad'), findsOneWidget);
    final list = find.descendant(of: find.byKey(const ValueKey('onb_consent')), matching: find.byType(Scrollable)).first;
    Switch switchFor(String title) => t.widget<Switch>(find.descendant(
        of: find.ancestor(of: find.text(title), matching: find.byType(SwitchListTile)), matching: find.byType(Switch)));
    for (final title in ['Share usage statistics', 'Announcements', 'Send crash reports']) {
      await t.scrollUntilVisible(find.text(title), 120, scrollable: list);
      expect(switchFor(title).value, isTrue, reason: title);
    }

    final crash = find.descendant(
        of: find.ancestor(of: find.text('Send crash reports'), matching: find.byType(SwitchListTile)), matching: find.byType(Switch));
    await t.ensureVisible(crash);
    await settle(t);
    await t.tap(crash);
    await settle(t);
    final saved = AppSettings.fromJson(jsonDecode(h.settings.get('app_settings')!) as Map<String, Object?>);
    expect(saved.crashReports, isFalse);
    expect(saved.usageStats, isTrue);
    expect(saved.announcements, isTrue);

    await AppHarness.close(t);
  });
}
