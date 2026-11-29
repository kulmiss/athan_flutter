// ignore: deprecated_member_use (moved to package:material_ui; see README, Flutter version)
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salaad/features/qibla/qibla_screen.dart';

import 'app_harness.dart';

/// A phone without a compass sensor gets a friendly dialog on the Qibla page.
void main() {
  Future<void> settle(WidgetTester t, [int n = 10]) async {
    for (var i = 0; i < n; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> openQibla(WidgetTester t, {double? heading, String lang = 'en'}) async {
    final h = await AppHarness.open(t, settings: {'language': lang});
    await h.pump(t, heading: heading);
    await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.byIcon(Icons.explore_outlined)));
    await settle(t);
  }

  testWidgets('no compass: the dialog explains it and points to the sun guide', (t) async {
    await openQibla(t);
    expect(find.byKey(const ValueKey('no_compass_dialog')), findsOneWidget);
    expect(find.text('No compass on this phone'), findsNothing, reason: 'title reuses qibla_no_compass');
    expect(find.text('This phone has no compass'), findsWidgets);
    expect(find.text('Use the sun guide'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('no_compass_ok')));
    await settle(t, 5);
    expect(find.byKey(const ValueKey('no_compass_dialog')), findsNothing, reason: 'closed');
    expect(find.text('This phone has no compass'), findsOneWidget, reason: 'the sun guide stays on the page');
    await AppHarness.close(t);
  });

  testWidgets('shown once per app run: leaving and coming back does not repeat it', (t) async {
    await openQibla(t);
    await t.tap(find.byKey(const ValueKey('no_compass_ok')));
    await settle(t, 5);
    await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.byIcon(Icons.wb_twilight_outlined)));
    await settle(t, 5);
    await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.byIcon(Icons.explore_outlined)));
    await settle(t);
    expect(find.byKey(const ValueKey('no_compass_dialog')), findsNothing);
    await AppHarness.close(t);
  });

  testWidgets('a phone with a compass never sees it', (t) async {
    await openQibla(t, heading: 120);
    expect(find.byKey(const ValueKey('no_compass_dialog')), findsNothing);
    await AppHarness.close(t);
  });

  testWidgets('not shown before the Qibla page is opened', (t) async {
    final h = await AppHarness.open(t, settings: {'language': 'en'});
    await h.pump(t);
    await settle(t);
    expect(find.byKey(const ValueKey('no_compass_dialog')), findsNothing);
    await AppHarness.close(t);
  });

  for (final lang in ['ar', 'so', 'am', 'om']) {
    testWidgets('translated in $lang', (t) async {
      await openQibla(t, lang: lang);
      expect(find.byKey(const ValueKey('no_compass_dialog')), findsOneWidget);
      expect(find.text('Use the sun guide'), findsNothing);
      await AppHarness.close(t);
    });
  }

  testWidgets('a compass that never reports: after a few seconds the sun guide and the dialog', (t) async {
    final h = await AppHarness.open(t, settings: {'language': 'en'});
    await h.pump(t, heading: 120);
    // A listed compass that stays silent (seen on some budget phones).
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockStreamHandler(
        const EventChannel('waqt/heading'), MockStreamHandler.inline(onListen: (_, _) {}));
    await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.byIcon(Icons.explore_outlined)));
    await settle(t, 5);
    expect(find.byKey(const ValueKey('no_compass_dialog')), findsNothing, reason: 'not before the limit');
    await t.pump(QiblaScreen.silentLimit);
    await settle(t, 5);
    expect(find.byKey(const ValueKey('no_compass_dialog')), findsOneWidget);
    expect(QiblaScreen.compassSource, contains('no reading'));
    await AppHarness.close(t);
  });

  testWidgets('a working compass reports its sensors for Diagnostics', (t) async {
    final h = await AppHarness.open(t, settings: {'language': 'en'});
    await h.pump(t, heading: 120);
    await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.byIcon(Icons.explore_outlined)));
    await settle(t);
    await t.pump(QiblaScreen.silentLimit);
    await settle(t, 3);
    expect(find.byKey(const ValueKey('no_compass_dialog')), findsNothing, reason: 'readings arrived, no timeout');
    await AppHarness.close(t);
  });
}
