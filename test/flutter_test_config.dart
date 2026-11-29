import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:salaad/l10n/tr.dart';

/// Runs before every test file: tests see the English strings, exactly as the
/// app does on an English phone. Language-specific tests switch with
/// [useLang].
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  useLang(AppLang.en);
  await testMain();
}

Map<String, String> readLang(AppLang l) =>
    (jsonDecode(File('assets/i18n/${l.code}.json').readAsStringSync()) as Map<String, Object?>)
        .map((k, v) => MapEntry(k, '$v'))
      ..removeWhere((k, _) => k.startsWith('@')); // file notes, not strings

void useLang(AppLang l, {bool arabicDigits = false}) {
  Tr.useTable(l, readLang(l));
  Tr.arabicDigits = arabicDigits;
}
