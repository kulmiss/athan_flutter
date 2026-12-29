import 'dart:io';

import 'package:salaad/data/settings.dart';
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

  test('one-tap battery popup (owner\'s choice), no full-screen intent, no background or precise location', () {
    if (!hasAndroid) return markTestSkipped('android/ not in this copy');
    final m = manifest();
    // Declared on purpose so "Fix" can show Android's "Allow" popup
    // (QUESTIONS.md #2). Play reviews it; see PLAY_RELEASE.md.
    expect(declares(m, 'android.permission.REQUEST_IGNORE_BATTERY_OPTIMIZATIONS'), isTrue);
    expect(declares(m, 'android.permission.USE_FULL_SCREEN_INTENT'), isFalse);
    expect(declares(m, 'android.permission.ACCESS_BACKGROUND_LOCATION'), isFalse);
    expect(declares(m, 'android.permission.ACCESS_FINE_LOCATION'), isFalse);
    expect(declares(m, 'com.google.android.gms.permission.AD_ID'), isFalse);
  });

  test('portrait lock does not hide the app from tablets, desktops or XR (screen features optional)', () {
    if (!hasAndroid) return markTestSkipped('android/ not in this copy');
    final m = manifest();
    // screenOrientation="portrait" makes Play add android.hardware.screen.portrait
    // as required unless it is declared optional (Play pre-review check).
    if (m.contains('screenOrientation="portrait"')) {
      expect(
          RegExp(r'<uses-feature[^>]*android:name="android\.hardware\.screen\.portrait"[^>]*android:required="false"')
              .hasMatch(m),
          isTrue);
    }
    // No hardware feature may be required.
    expect(RegExp(r'<uses-feature(?![^>]*android:required="false")[^>]*/>').hasMatch(m), isFalse);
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

  test('one name everywhere: package, namespace and Kotlin folder are all "salaad"', () {
    if (!gradleFile.existsSync()) return markTestSkipped('android/ not in this copy');
    final g = gradleFile.readAsStringSync();
    expect(g, contains('namespace = "com.kulmis.salaad"'));
    expect(g, contains('applicationId = "com.kulmis.salaad"'));
    expect(File('pubspec.yaml').readAsStringSync(), startsWith('name: salaad\n'));
    final kt = File('android/app/src/main/kotlin/com/kulmis/salaad/MainActivity.kt');
    expect(kt.readAsStringSync(), startsWith('package com.kulmis.salaad\n'));
    // No source file still uses the old package name.
    final old = Directory('android/app/src')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.kt') || f.path.endsWith('.xml'))
        .where((f) => f.readAsStringSync().contains('com.kulmis.athan'))
        .map((f) => f.path)
        .toList();
    expect(old, isEmpty);
  });

  test('"Keep the Athan running" (special-use foreground service) is off until the user turns it on', () {
    expect(const AppSettings().keepAlive, isFalse);
    expect(AppSettings.fromJson(const {}).keepAlive, isFalse);
    // A saved choice is kept.
    expect(AppSettings.fromJson(const {'keepAlive': true}).keepAlive, isTrue);
  });

  // The app picks its own language (Settings → Language), and native text
  // (notifications, widgets) comes from res/values-<lang>. Play splits an app
  // bundle by language and installs only the phone's own languages, so a phone
  // in English with the app in Somali or Arabic got English notifications and
  // widgets. Every language must stay in the base APK.
  test('app bundle: no per-language split (in-app language switch)', () {
    if (!hasAndroid) return markTestSkipped('android/ not in this copy');
    final g = gradleFile.readAsStringSync();
    expect(RegExp(r'bundle\s*\{[^}]*language\s*\{[^}]*enableSplit\s*=\s*false', dotAll: true).hasMatch(g), isTrue,
        reason: 'android { bundle { language { enableSplit = false } } } is missing');
  });
}
