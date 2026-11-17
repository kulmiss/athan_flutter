// ignore: deprecated_member_use (moved to package:material_ui; see README, Flutter version)
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';

import 'dart:convert';

import 'app.dart';
import 'l10n/lang.dart';
import 'l10n/tr.dart';
import 'core/ui/perf.dart';
import 'platform/native_bridge.dart';
import 'state/providers.dart';

/// Cold-start path is deliberately tiny: open two small Hive boxes (a few ms),
/// then render. Location, native sync, content and permissions all run
/// *after* the first frame (see AppShell._bootstrap).
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The device-tier check (a native call) runs while the boxes open.
  final lowEnd = NativeBridge.isLowEndDevice();
  await Hive.initFlutter();
  final (settings, cache) = await (
    Hive.openBox<String>('settings'),
    Hive.openBox<String>('schedule_cache'),
  ).wait;
  Perf.detectedLowEnd = await lowEnd;

  // Only the chosen language is loaded (one small JSON asset).
  var langSetting = '';
  var arabicDigits = false;
  try {
    final raw = settings.get('app_settings');
    if (raw != null) {
      final j = jsonDecode(raw) as Map<String, Object?>;
      langSetting = j['language'] as String? ?? '';
      arabicDigits = j['arabicDigits'] == true;
    }
  } catch (_) {}
  final lang = Tr.resolve(langSetting);
  Tr.arabicDigits = arabicDigits;
  if (lang == AppLang.am) EthiopicFont.ensure();
  await Tr.load(lang);

  runApp(ProviderScope(
    overrides: [
      settingsBoxProvider.overrideWithValue(settings),
      cacheBoxProvider.overrideWithValue(cache),
    ],
    child: const WaqtApp(),
  ));

  // Cold-start measurement for Settings → About → Diagnostics (process start
  // → first frame on screen). One native call, after the frame is drawn.
  WidgetsBinding.instance.waitUntilFirstFrameRasterized.then((_) => NativeBridge.reportFirstFrame());
}
