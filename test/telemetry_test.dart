import 'dart:io';

import 'package:salaad/data/settings.dart';
import 'package:salaad/platform/telemetry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('privacy switches are ON by default (the owner chose this) and survive a save', () {
    const d = AppSettings();
    expect([d.crashReports, d.usageStats, d.announcements], [true, true, true]);
    final off = d.copyWith(crashReports: false, usageStats: false, announcements: false);
    final back = AppSettings.fromJson(off.toJson());
    expect([back.crashReports, back.usageStats, back.announcements], [false, false, false]);
    final old = AppSettings.fromJson(const {});
    expect([old.crashReports, old.usageStats, old.announcements], [true, true, true]);
  });

  test('announcement topics: everyone, updates and the app language', () {
    final s = const AppSettings().copyWith(language: 'so');
    expect(Telemetry.topicsFor(s), {'all', 'updates', 'lang_so'});
    expect(Telemetry.topicsFor(s.copyWith(language: 'am')), {'all', 'updates', 'lang_am'});
    expect(Telemetry.topicsFor(s.copyWith(announcements: false)), isEmpty);
    expect(Telemetry.topicsFor(const AppSettings().copyWith(language: 'en')), {'all', 'updates', 'lang_en'}, reason: 'on by default');
  });

  test('links in messages: https only', () {
    expect(PushTopics.linkFrom({'url': 'https://salaad.app/eid'}).toString(), 'https://salaad.app/eid');
    expect(PushTopics.linkFrom({'url': ' https://example.com/a?b=1 '})?.host, 'example.com');
    expect(PushTopics.linkFrom({'url': 'http://example.com'}), isNull);
    expect(PushTopics.linkFrom({'url': 'javascript:alert(1)'}), isNull);
    expect(PushTopics.linkFrom({'url': 'intent://x#Intent;end'}), isNull);
    expect(PushTopics.linkFrom({}), isNull);
  });

  test('"update" messages are recognised', () {
    expect(PushTopics.isUpdate({'type': 'update'}), isTrue);
    expect(PushTopics.isUpdate({'type': 'news'}), isFalse);
    expect(PushTopics.isUpdate({}), isFalse);
  });

  test('does nothing in tests and without Firebase', () {
    expect(Telemetry.supported, isFalse);
    expect(Telemetry.ready, isFalse);
    Telemetry.log('test_event'); // must not throw
    Telemetry.screen('home');
  });

  group('Android manifest', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml');

    test('Firebase starts off until the app reads the switches', () {
      if (!manifest.existsSync()) return markTestSkipped('android/ not in this copy');
      final m = manifest.readAsStringSync();
      for (final key in [
        'firebase_crashlytics_collection_enabled',
        'firebase_analytics_collection_enabled',
        'firebase_messaging_auto_init_enabled',
        'google_analytics_adid_collection_enabled',
      ]) {
        expect(m, contains('android:name="$key" android:value="false"'), reason: key);
      }
    });

    test('never asks for the advertising ID', () {
      if (!manifest.existsSync()) return markTestSkipped('android/ not in this copy');
      expect(manifest.readAsStringSync(),
          contains('com.google.android.gms.permission.AD_ID" tools:node="remove"'));
      // Firebase Analytics also merges Android's Privacy Sandbox ad permissions
      // into the APK (seen in the Dec 2026 bug hunt with aapt2): removed too.
      for (final p in ['android.permission.ACCESS_ADSERVICES_AD_ID', 'android.permission.ACCESS_ADSERVICES_ATTRIBUTION']) {
        expect(manifest.readAsStringSync(), contains('$p" tools:node="remove"'), reason: p);
      }
    });
  });
}
