import 'dart:io';

import 'package:athan/data/settings.dart';
import 'package:flutter_test/flutter_test.dart';

/// Google Play rules that a manifest or default change could silently break.
/// See tools/store/PLAY_RELEASE.md for the reasons.
void main() {
  final manifestFile = File('android/app/src/main/AndroidManifest.xml');
  final gradleFile = File('android/app/build.gradle.kts');
  final hasAndroid = manifestFile.existsSync();
  String manifest() => manifestFile.readAsStringSync();

  bool declares(String m, String permission) => RegExp(
        '<uses-permission[^>]*android:name="$permission"(?![^>]*tools:node="remove")[^>]*/>',
      ).hasMatch(m);

  test('exact alarms: SCHEDULE_EXACT_ALARM on every Android version, never USE_EXACT_ALARM', () {
    if (!hasAndroid) return markTestSkipped('android/ not in this copy');
    final m = manifest();
    expect(declares(m, 'android.permission.SCHEDULE_EXACT_ALARM'), isTrue);
    expect(RegExp(r'SCHEDULE_EXACT_ALARM"[^>]*maxSdkVersion').hasMatch(m), isFalse,
        reason: 'must not stop at Android 12 (that was only there for USE_EXACT_ALARM)');
    expect(declares(m, 'android.permission.USE_EXACT_ALARM'), isFalse);
    expect(m, contains('android.permission.USE_EXACT_ALARM" tools:node="remove"'));
  });

  test('no one-tap battery exemption, no full-screen intent, no background or precise location', () {
    if (!hasAndroid) return markTestSkipped('android/ not in this copy');
    final m = manifest();
    expect(declares(m, 'android.permission.REQUEST_IGNORE_BATTERY_OPTIMIZATIONS'), isFalse);
    expect(declares(m, 'android.permission.USE_FULL_SCREEN_INTENT'), isFalse);
    expect(declares(m, 'android.permission.ACCESS_BACKGROUND_LOCATION'), isFalse);
    expect(declares(m, 'android.permission.ACCESS_FINE_LOCATION'), isFalse);
    expect(declares(m, 'com.google.android.gms.permission.AD_ID'), isFalse);
  });

  test('every foreground service has a declared type', () {
    if (!hasAndroid) return markTestSkipped('android/ not in this copy');
    final services = RegExp(r'<service\b[^>]*>', dotAll: true).allMatches(manifest()).map((m) => m.group(0)!);
    for (final s in services) {
      if (s.contains('android:exported="true"')) continue; // none expected
      final name = RegExp(r'android:name="([^"]+)"').firstMatch(s)!.group(1)!;
      if (name.contains('firebase') || name.contains('google')) continue;
      expect(s, contains('android:foregroundServiceType='), reason: name);
    }
  });

  test('targets Android 16 (API 36), as Google Play requires for new apps', () {
    if (!gradleFile.existsSync()) return markTestSkipped('android/ not in this copy');
    final g = gradleFile.readAsStringSync();
    expect(g, contains('targetSdk = maxOf(36,'));
    expect(g, contains('compileSdk = maxOf(36,'));
  });

  test('"Keep the Athan running" (special-use foreground service) is off until the user turns it on', () {
    expect(const AppSettings().keepAlive, isFalse);
    expect(AppSettings.fromJson(const {}).keepAlive, isFalse);
    // A saved choice is kept.
    expect(AppSettings.fromJson(const {'keepAlive': true}).keepAlive, isTrue);
  });
}
