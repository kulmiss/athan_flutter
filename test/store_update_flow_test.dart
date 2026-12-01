import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:salaad/platform/store.dart';

import 'app_harness.dart';

/// The Google Play in-app update flow, with Play faked on its method channel
/// (the same messages the real plugin sends). Bugs found in the Dec 2026 bug
/// hunt: an immediate (critical) update that the person left with Home was
/// never resumed; a failed start still blocked the next try for 12 hours; and
/// the app only checked at a cold start, never when it came back to the front.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('de.ffuf.in_app_update/methods');
  final calls = <String>[];

  // Play's answer to checkForUpdate (UpdateAvailability / InstallStatus codes).
  Map<String, Object?> info({int availability = 2, int install = 0, int priority = 0, int code = 200}) => {
        'updateAvailability': availability,
        'immediateAllowed': true,
        'flexibleAllowed': true,
        'availableVersionCode': code,
        'installStatus': install,
        'packageName': 'com.kulmis.salaad',
        'clientVersionStalenessDays': 1,
        'updatePriority': priority,
      };

  late Map<String, Object?> answer;
  Object? startError;

  setUp(() {
    calls.clear();
    startError = null;
    answer = info();
    Store.debugEnabled = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      switch (call.method) {
        case 'checkForUpdate':
          return answer;
        case 'startFlexibleUpdate':
        case 'performImmediateUpdate':
          if (startError != null) throw startError!;
          return null;
      }
      return null;
    });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockStreamHandler(
        const EventChannel('de.ffuf.in_app_update/stateEvents'), MockStreamHandler.inline(onListen: (_, _) {}));
  });

  tearDown(() {
    Store.debugEnabled = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
  });

  Future<Box<String>> box() async {
    Hive.init(Directory.systemTemp.createTempSync('store_flow_').path);
    return Hive.openBox<String>('s${DateTime.now().microsecondsSinceEpoch}');
  }

  final t0 = DateTime(2026, 12, 1, 9);

  test('a critical update left with Home is resumed, even inside the 12-hour wait', () async {
    final b = await box();
    Store.write(b, const StoreState().copyWith(lastUpdateCheck: t0)); // checked 1 hour ago
    answer = info(availability: 3); // developerTriggeredUpdateInProgress
    await Store.checkForUpdate(b, onDownloaded: () {}, now: t0.add(const Duration(hours: 1)));
    expect(calls, contains('performImmediateUpdate'));
  });

  test('a finished download offers Restart, even inside the 12-hour wait', () async {
    final b = await box();
    Store.write(b, const StoreState().copyWith(lastUpdateCheck: t0));
    answer = info(availability: 1, install: 11); // downloaded
    var offered = false;
    await Store.checkForUpdate(b, onDownloaded: () => offered = true, now: t0.add(const Duration(hours: 1)));
    expect(offered, isTrue);
  });

  test('if Play could not start the update, the next check is not blocked for 12 hours', () async {
    final b = await box();
    startError = PlatformException(code: 'IN_APP_UPDATE_FAILED', message: 'activity not ready');
    await Store.checkForUpdate(b, onDownloaded: () {}, now: t0);
    expect(calls, contains('startFlexibleUpdate'));
    calls.clear();
    startError = null;
    await Store.checkForUpdate(b, onDownloaded: () {}, now: t0.add(const Duration(minutes: 5)));
    expect(calls, contains('startFlexibleUpdate'), reason: 'tried again on the next check');
  });

  test('any other Play error does not block the next check either', () async {
    final b = await box();
    startError = PlatformException(code: 'ERROR_API_NOT_AVAILABLE');
    await Store.checkForUpdate(b, onDownloaded: () {}, now: t0);
    expect(Store.read(b).lastUpdateCheck, isNull);
  });

  test('a normal check still waits 12 hours after a real answer', () async {
    final b = await box();
    await Store.checkForUpdate(b, onDownloaded: () {}, now: t0);
    expect(calls.where((c) => c == 'startFlexibleUpdate').length, 1);
    await Store.checkForUpdate(b, onDownloaded: () {}, now: t0.add(const Duration(hours: 1)));
    expect(calls.where((c) => c == 'startFlexibleUpdate').length, 1);
  });

  testWidgets('the app checks again when it comes back to the front', (t) async {
    final h = await AppHarness.open(t);
    await h.pump(t);
    // Wait for the cold-start check, so it cannot be mistaken for the resume check.
    for (var i = 0; i < 40 && !calls.contains('checkForUpdate'); i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(calls, contains('checkForUpdate'), reason: 'cold start checks');
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await t.pump(const Duration(milliseconds: 100));
    final before = calls.where((c) => c == 'checkForUpdate').length;
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await t.pump();
    expect(calls.where((c) => c == 'checkForUpdate').length, greaterThan(before));
    await t.pump(const Duration(seconds: 9)); // the rating window's 8-second wait
    await AppHarness.close(t);
  });
}
