// ignore: deprecated_member_use (moved to package:material_ui; see README, Flutter version)
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_harness.dart';

/// Setup page: right after the location step (GPS allowed or not), Android's
/// notification permission is asked by itself, once, so the user doesn't have
/// to find the button.
void main() {
  // The onboarding illustrations loop forever, so pumpAndSettle never ends.
  Future<void> wait(WidgetTester t, int ms) async {
    for (var i = 0; i < ms ~/ 100; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<List<String>> open(WidgetTester t, {required bool granted}) async {
    final calls = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('waqt/native'), (c) async {
      calls.add(c.method);
      return switch (c.method) {
        'status' => {'notifications': granted, 'exactAlarm': true, 'batteryUnrestricted': true},
        'requestNotifications' => true,
        _ => null,
      };
    });
    final h = await AppHarness.open(t, settings: {'onboarded': false, 'language': 'en', 'location': null});
    await h.pump(t);
    return calls;
  }

  tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(const MethodChannel('waqt/native'), null));

  testWidgets('asked by itself after the location step, once, only on the setup page', (t) async {
    final calls = await open(t, granted: false);
    await wait(t, 2000);
    expect(calls.where((c) => c == 'requestNotifications'), isEmpty, reason: 'not on the first pages');

    t.widget<PageView>(find.byType(PageView)).controller!.jumpToPage(4);
    await wait(t, 3000); // location step runs (no GPS in tests: it fails), then the notification ask
    expect(calls.where((c) => c == 'requestNotifications').length, 1);
    expect(calls.lastIndexOf('requestNotifications'), greaterThan(calls.indexOf('status')));

    // Leaving and coming back doesn't ask again.
    t.widget<PageView>(find.byType(PageView)).controller!.jumpToPage(3);
    await wait(t, 500);
    t.widget<PageView>(find.byType(PageView)).controller!.jumpToPage(4);
    await wait(t, 3000);
    expect(calls.where((c) => c == 'requestNotifications').length, 1);
    await AppHarness.close(t);
  });

  testWidgets('not asked when notifications are already allowed', (t) async {
    final calls = await open(t, granted: true);
    t.widget<PageView>(find.byType(PageView)).controller!.jumpToPage(4);
    await wait(t, 3000);
    expect(calls.where((c) => c == 'requestNotifications'), isEmpty);
    await AppHarness.close(t);
  });
}
