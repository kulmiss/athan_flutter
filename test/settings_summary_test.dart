// ignore: deprecated_member_use (moved to package:material_ui; see README, Flutter version)
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salaad/features/settings/reliability.dart';

import 'app_harness.dart';

/// Settings summary card (city + method) carries an icon-only reliability badge:
/// a green shield when all is well, a gold warning shield when something needs fixing.
void main() {
  Future<void> openSettings(WidgetTester t, {required bool allGood, Map<String, Object?> settings = const {'keepAlive': true}}) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('waqt/native'), (c) async => switch (c.method) {
              'status' => {'notifications': allGood, 'exactAlarm': allGood, 'batteryUnrestricted': true},
              _ => null,
            });
    final h = await AppHarness.open(t, settings: {'language': 'en', ...settings});
    await h.pump(t);
    await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.byIcon(Icons.tune_outlined)));
    for (var i = 0; i < 10; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(const MethodChannel('waqt/native'), null));

  testWidgets('all good: a green shield badge, no text', (t) async {
    final semantics = t.ensureSemantics();
    await openSettings(t, allGood: true);
    final badge = find.byKey(const ValueKey('reliability_badge'));
    expect(badge, findsOneWidget);
    expect(find.descendant(of: badge, matching: find.byIcon(Icons.verified_user_rounded)), findsOneWidget);
    expect(find.descendant(of: badge, matching: find.byType(Text)), findsNothing, reason: 'icon only');
    expect(find.text('Reliable'), findsNothing);
    expect(find.bySemanticsLabel('Reliable'), findsOneWidget, reason: 'screen readers still hear it');
    semantics.dispose();
    await AppHarness.close(t);
  });

  testWidgets('something to fix: a gold warning shield that opens Reliability', (t) async {
    final semantics = t.ensureSemantics();
    await openSettings(t, allGood: false);
    final badge = find.byKey(const ValueKey('reliability_badge'));
    expect(find.descendant(of: badge, matching: find.byIcon(Icons.gpp_maybe_rounded)), findsOneWidget);
    expect(find.descendant(of: badge, matching: find.byType(Text)), findsNothing, reason: 'icon only');
    expect(find.bySemanticsLabel('2 to fix'), findsOneWidget); // notifications + alarms
    await t.tap(badge);
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 120));
    }
    expect(find.byType(ReliabilityChecklist), findsOneWidget, reason: 'the Reliability page opened');
    semantics.dispose();
    await AppHarness.close(t);
  });

  testWidgets('Appearance is the first row, above Athan', (t) async {
    await openSettings(t, allGood: true);
    final appearance = t.getTopLeft(find.text('Appearance & widgets')).dy;
    final athan = t.getTopLeft(find.text('Athan').first).dy;
    expect(appearance, lessThan(athan));
    await AppHarness.close(t);
  });

  // Every item on the Reliability page counts, switches included.
  for (final (name, extra, label) in [
    ('Keep the Athan running off', <String, Object?>{'keepAlive': false}, '1 to fix'),
    ('Maximum reliability off', <String, Object?>{'keepAlive': true, 'alarmClockMode': false}, '1 to fix'),
    ('both switches off', <String, Object?>{'keepAlive': false, 'alarmClockMode': false}, '2 to fix'),
    ('full silence without Do Not Disturb access', <String, Object?>{'keepAlive': true, 'silentEnabled': true, 'silentFull': true}, '1 to fix'),
  ]) {
    testWidgets('$name: the shield turns gold', (t) async {
      final semantics = t.ensureSemantics();
      await openSettings(t, allGood: true, settings: extra);
      final badge = find.byKey(const ValueKey('reliability_badge'));
      expect(find.descendant(of: badge, matching: find.byIcon(Icons.gpp_maybe_rounded)), findsOneWidget);
      expect(find.bySemanticsLabel(label), findsOneWidget);
      expect(find.text(label), findsOneWidget, reason: 'the Reliability row says the same');
      semantics.dispose();
      await AppHarness.close(t);
    });
  }

  testWidgets('turning a switch off on the Reliability page turns the shield gold at once', (t) async {
    await openSettings(t, allGood: true);
    final badge = find.byKey(const ValueKey('reliability_badge'));
    expect(find.descendant(of: badge, matching: find.byIcon(Icons.verified_user_rounded)), findsOneWidget);
    await t.tap(badge);
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 120));
    }
    // Untick "Keep the Athan running" (first switch on the page), then go back.
    await t.tap(find.byType(Switch).first);
    await t.pump(const Duration(milliseconds: 300));
    t.state<NavigatorState>(find.byType(Navigator).first).pop();
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 120));
    }
    expect(find.descendant(of: badge, matching: find.byIcon(Icons.gpp_maybe_rounded)), findsOneWidget);
    await AppHarness.close(t);
  });
}
