import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salaad/app.dart';
import 'package:salaad/core/prayer/prayer_calculator.dart';
import 'package:salaad/data/settings.dart';
import 'package:salaad/state/providers.dart';

import 'app_harness.dart';

/// A setting reaches the native alarms after a short pause (rapid slider and
/// stepper changes are batched). If the user leaves the app inside that pause
/// and Android then stops it, the alarms kept the old setting until the app
/// was opened again: e.g. Fajr set to "Off", app swiped away at once, and the
/// Fajr Athan still sounded. Leaving the app must send the change at once.
void main() {
  testWidgets('a pending setting is sent to Android when the app goes to the background', (t) async {
    final synced = <String>[];
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    final h = await AppHarness.open(t, settings: {'language': 'en'});
    await h.pump(t);
    await t.pump(const Duration(seconds: 1)); // start-up sync done
    messenger.setMockMethodCallHandler(const MethodChannel('waqt/native'), (call) async {
      if (call.method == 'syncConfig') synced.add(call.arguments as String);
      return null;
    });

    final container = ProviderScope.containerOf(t.element(find.byType(WaqtApp)));
    container.read(settingsProvider.notifier).setPrayerMode(Prayer.fajr, AlertMode.off);
    await t.pump(const Duration(milliseconds: 50)); // still inside the batching pause
    expect(synced, isEmpty, reason: 'changes are still batched while the app is open');

    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await t.pump(); // no extra waiting: the app may be stopped right now
    expect(synced, hasLength(1), reason: 'the change was not sent before the app left');
    final modes = (jsonDecode(synced.single) as Map<String, Object?>)['modes'] as List;
    expect(modes.first, 'off');

    // Nothing is sent twice when the batching pause would have ended.
    await t.pump(const Duration(seconds: 1));
    expect(synced, hasLength(1));

    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    messenger.setMockMethodCallHandler(const MethodChannel('waqt/native'), null);
    await AppHarness.close(t);
  });
}
