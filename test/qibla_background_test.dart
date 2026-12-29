// ignore: deprecated_member_use (moved to package:material_ui; see README, Flutter version)
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_harness.dart';

/// The compass ran whenever the Qibla tab was selected, also with the app in
/// the background (Home pressed). With a foreground service running (Keep the
/// Athan running, Quran Radio) Android keeps delivering sensor events, so the
/// sensors kept the phone busy all day. Leaving the app must stop the compass,
/// and coming back to the Qibla tab must start it again.
void main() {
  testWidgets('the compass stops when the app goes to the background', (t) async {
    var listening = 0;
    var listens = 0;
    final h = await AppHarness.open(t, settings: {'language': 'en'});
    await h.pump(t, heading: 120);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockStreamHandler(
      const EventChannel('waqt/heading'),
      MockStreamHandler.inline(
        onListen: (_, sink) {
          listening++;
          listens++;
          sink.success({'h': 120.0, 'a': 3, 'i': false});
        },
        onCancel: (_) => listening--,
      ),
    );

    await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.byIcon(Icons.explore_outlined)));
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(listening, 1, reason: 'the Qibla tab listens to the compass');

    for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      t.binding.handleAppLifecycleStateChanged(s);
    }
    await t.pump();
    expect(listening, 0, reason: 'the compass kept running with the app in the background');

    for (final s in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      t.binding.handleAppLifecycleStateChanged(s);
    }
    await t.pump();
    expect(listening, 1, reason: 'back on the Qibla tab, the compass runs again');
    expect(listens, 2);

    await AppHarness.close(t);
  });
}
