import 'dart:convert';

import 'package:salaad/data/settings.dart';
// ignore: deprecated_member_use (moved to package:material_ui; see README, Flutter version)
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_harness.dart';

/// Crash reports, usage statistics and announcements are all on by default.
/// Onboarding no longer has a "Help improve Salaad" page; the switches live
/// only in Settings → Privacy & data.
void main() {
  // The onboarding illustrations loop forever, so pumpAndSettle never ends.
  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  test('fresh install: crash reports, statistics and announcements are on', () {
    const s = AppSettings();
    expect(s.crashReports, isTrue);
    expect(s.usageStats, isTrue);
    expect(s.announcements, isTrue);
    // Settings saved before these switches existed also read as on.
    final old = AppSettings.fromJson(const {'language': 'en'});
    expect(old.crashReports, isTrue);
    expect(old.usageStats, isTrue);
    expect(old.announcements, isTrue);
  });

  testWidgets('onboarding has 5 pages and no "Help improve Salaad" page', (t) async {
    final h = await AppHarness.open(t, settings: {'onboarded': false, 'language': 'en', 'location': null});
    await h.pump(t);
    final pc = t.widget<PageView>(find.byType(PageView)).controller!;
    // Pages 1-4 are the illustrated feature pages (checked with real fonts
    // in screens_test.dart; the square test font overflows them falsely).
    // Page 5 used to be "Help improve Salaad"; now it is the setup page.
    pc.jumpToPage(4);
    await settle(t);
    expect(find.text('Almost ready'), findsOneWidget);
    expect(find.text('Help improve Salaad'), findsNothing);
    expect(find.text('Send crash reports'), findsNothing);
    // Asking for a 6th page stays on the 5th: there is nothing after setup.
    pc.jumpToPage(5);
    await settle(t);
    expect(pc.page!.round(), 4);
    expect(find.text('Almost ready'), findsOneWidget);
    // Nothing was turned off on the way.
    final saved = AppSettings.fromJson(jsonDecode(h.settings.get('app_settings') ?? '{}') as Map<String, Object?>);
    expect([saved.crashReports, saved.usageStats, saved.announcements], [true, true, true]);
    await AppHarness.close(t);
  });
}
