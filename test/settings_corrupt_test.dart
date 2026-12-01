import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:salaad/data/settings.dart';
import 'package:salaad/state/providers.dart';

/// Saved settings that are damaged or of an unexpected type must never stop
/// the app from starting (Dec 2026 bug hunt: three such cases threw, which
/// would crash every start). Good values are kept; only the bad ones fall
/// back to the defaults.
void main() {
  test('wrong types inside saved settings fall back per field', () {
    final s = AppSettings.fromJson({
      'offsets': [1, null, 2, 'x', 0, 0],
      'athanVolume': '0.5',
      'use24h': true,
      'location': {'lat': 2.0469, 'lng': 45.3182, 'label': 'Mogadishu, Somalia'},
    });
    expect(s.offsets, const AppSettings().offsets);
    expect(s.athanVolume, const AppSettings().athanVolume);
    expect(s.use24h, isTrue, reason: 'good values are kept');
    expect(s.location?.label, 'Mogadishu, Somalia');
  });

  test('a damaged saved location: no location (the app asks again), no crash', () {
    for (final bad in [
      {'lat': null, 'lng': 45.3},
      {'lat': '2.0', 'lng': 45.3},
      {'lng': 45.3},
      {'lat': 2.0, 'lng': 45.3, 'label': 7},
    ]) {
      final s = AppSettings.fromJson({'location': bad});
      if (bad['label'] == 7) {
        expect(s.location?.lat, 2.0, reason: 'good coordinates are kept; only the label falls back');
        expect(s.location?.label, '');
      } else {
        expect(s.location, isNull, reason: '$bad');
      }
    }
  });

  test('settings that are not JSON at all: the app starts with defaults', () async {
    Hive.init(Directory.systemTemp.createTempSync('corrupt_').path);
    final box = await Hive.openBox<String>('s');
    final cache = await Hive.openBox<String>('c');
    await box.put('app_settings', '{"use24h": tru');
    final c = ProviderContainer(overrides: [
      settingsBoxProvider.overrideWithValue(box),
      cacheBoxProvider.overrideWithValue(cache),
    ]);
    addTearDown(c.dispose);
    expect(c.read(settingsProvider).use24h, const AppSettings().use24h);
  });

  test('settings saved as a list instead of an object: defaults', () async {
    Hive.init(Directory.systemTemp.createTempSync('corrupt_').path);
    final box = await Hive.openBox<String>('s');
    final cache = await Hive.openBox<String>('c');
    await box.put('app_settings', '[1,2,3]');
    final c = ProviderContainer(overrides: [
      settingsBoxProvider.overrideWithValue(box),
      cacheBoxProvider.overrideWithValue(cache),
    ]);
    addTearDown(c.dispose);
    expect(c.read(settingsProvider).onboarded, const AppSettings().onboarded);
  });
}
