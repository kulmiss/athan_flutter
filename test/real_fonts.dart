import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:salaad/app.dart';

/// Loads the fonts a phone uses (Roboto and Material Icons from the Flutter
/// SDK, Noto Sans Arabic / Ethiopic), so text widths in a test match a phone
/// and "is any text cut?" checks mean something. Same set as screens_test.dart.
/// Call from setUpAll.
Future<void> loadRealFonts() async {
  final sdk = Platform.environment['FLUTTER_ROOT'] ?? '${Platform.environment['HOME']}/flutter';
  final material = '$sdk/bin/cache/artifacts/material_fonts';
  final extra = Platform.environment['SALAAD_TEST_FONTS'] ?? '${Platform.environment['HOME']}/testfonts';
  Future<ByteData> f(String path) async => ByteData.view(Uint8List.fromList(await File(path).readAsBytes()).buffer);
  Future<bool> family(String name, List<String> files) async {
    final loader = FontLoader(name);
    var any = false;
    for (final p in files) {
      if (File(p).existsSync()) {
        loader.addFont(f(p));
        any = true;
      }
    }
    if (any) await loader.load();
    return any;
  }

  final roboto = await family('Roboto', ['$material/Roboto-Regular.ttf', '$material/Roboto-Medium.ttf', '$material/Roboto-Bold.ttf']);
  if (!roboto) throw StateError('Roboto not found in $material: set FLUTTER_ROOT');
  await family('MaterialIcons', ['$material/MaterialIcons-Regular.otf']);
  await family('NotoSansArabic', ['$extra/NotoSansArabic.ttf', '$extra/NotoSansArabic-Bold.ttf']);
  await family('NotoSansEthiopic', ['assets/fonts/NotoSansEthiopic.ttf', '$extra/NotoSansEthiopic-Bold.ttf']);
  WaqtApp.debugFonts = ['Roboto', 'NotoSansArabic', 'NotoSansEthiopic'];
}
