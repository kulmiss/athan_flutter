import 'dart:convert';

import 'package:salaad/features/onboarding/language_screen.dart';
import 'package:salaad/features/onboarding/onboarding_screen.dart';
import 'package:salaad/features/shell/app_shell.dart';
import 'package:salaad/l10n/lang.dart';
import 'package:salaad/l10n/tr.dart';
import 'package:salaad/state/providers.dart';
// ignore: deprecated_member_use (moved to package:material_ui; see README, Flutter version)
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_harness.dart';
import 'flutter_test_config.dart';

/// Language: first-start picker, instant in-place switching (no restart,
/// same route, same state), RTL, persistence and the native side.
void main() {
  tearDown(() => useLang(AppLang.en));

  testWidgets('fresh install: the language picker comes first, once', (t) async {
    final h = await AppHarness.open(t, settings: {'onboarded': false, 'language': '', 'location': null});
    await h.pump(t);
    expect(find.byType(LanguageScreen), findsOneWidget);
    for (final l in AppLang.values) {
      expect(find.text(l.nativeName), findsOneWidget, reason: l.code);
    }

    // One tap: the whole screen switches at once.
    await t.tap(find.byKey(const ValueKey('lang_so')));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await t.pump();
    expect(Tr.lang, AppLang.so);
    expect(find.text('Dooro luqaddaada'), findsOneWidget);

    // Continue: onboarding, in Somali; the choice is saved.
    await t.tap(find.byKey(const ValueKey('lang_continue')));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await t.pump(const Duration(milliseconds: 600));
    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(find.text('Ka bood'), findsOneWidget); // "Skip"
    final saved = jsonDecode(h.settings.get('app_settings')!) as Map;
    expect(saved['language'], 'so');

    // Next start (process restart): no picker again, still Somali.
    await AppHarness.close(t);
    await h.pump(t);
    expect(find.byType(LanguageScreen), findsNothing);
    expect(find.text('Ka bood'), findsOneWidget);
    await AppHarness.close(t);
  });

  testWidgets('Settings → Language switches in place: same page, back stack kept, persisted, native told', (t) async {
    final h = await AppHarness.open(t);
    await h.pump(t);
    expect(find.byType(AppShell), findsOneWidget);

    await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.byIcon(Icons.tune_outlined))); // bottom tab
    await t.pump(const Duration(milliseconds: 400));
    await t.scrollUntilVisible(find.text('Language'), 200, scrollable: find.byType(Scrollable).first);
    // Open Settings → Language (the row sits under the bottom bar on a small screen).
    t.widget<InkWell>(find.ancestor(of: find.text('Language'), matching: find.byType(InkWell)).first).onTap!();
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('Use phone language'), findsOneWidget);

    final container = ProviderScope.containerOf(t.element(find.byType(AppShell, skipOffstage: false)));
    final sw = Stopwatch()..start();
    await t.runAsync(() => container.read(settingsProvider.notifier).setLanguage('ar'));
    await t.pump();
    sw.stop();

    // Same page, now in Arabic and right-to-left.
    expect(find.text('اللغة'), findsWidgets);
    expect(find.text('استخدم لغة الهاتف'), findsOneWidget);
    expect(Directionality.of(t.element(find.text('استخدم لغة الهاتف'))), TextDirection.rtl);
    // Back goes to the Settings tab (the stack was not rebuilt), in Arabic.
    await t.pageBack();
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('الإعدادات'), findsWidgets);

    // Persisted, and the native side gets the new language.
    final saved = jsonDecode(h.settings.get('app_settings')!) as Map;
    expect(saved['language'], 'ar');
    expect(jsonDecode(container.read(settingsProvider).toNativeJson())['lang'], 'ar');

    // ignore: avoid_print
    print('LANG_SWITCH_MS switch=${LangSwitch.lastSwitch.inMicroseconds / 1000} total-with-native-sync=${sw.elapsedMicroseconds / 1000}');
    expect(LangSwitch.lastSwitch.inMilliseconds, lessThan(100));

    // And back to left-to-right.
    await t.runAsync(() => container.read(settingsProvider.notifier).setLanguage('en'));
    await t.pump();
    expect(find.text('Settings'), findsWidgets);
    expect(Directionality.of(t.element(find.text('Settings').first)), TextDirection.ltr);
    await AppHarness.close(t);
  });

  testWidgets('switching keeps widget state: scroll position, open dialog, text in a field', (t) async {
    useLang(AppLang.en);
    final scroll = ScrollController();
    final field = TextEditingController();
    t.view.physicalSize = const Size(360, 780) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      builder: (context, child) => Directionality(textDirection: Tr.direction, child: child!),
      // Built in a build method, as every screen in the app is.
      home: Builder(builder: (_) => Scaffold(
        body: ListView.builder(
          controller: scroll,
          itemCount: 61,
          itemBuilder: (_, i) => i == 0
              ? TextField(controller: field, key: const ValueKey('field'))
              : ListTile(title: Text('${tr('prayer_fajr')} $i')),
        ),
      )),
    ));
    await t.enterText(find.byKey(const ValueKey('field')), 'Muqdisho');
    scroll.jumpTo(30); // keep the field built (lazy list) while scrolled
    await t.pump();
    showDialog<void>(
      context: t.element(find.byType(ListView)),
      builder: (_) => AlertDialog(content: Text(tr('common_today'), key: const ValueKey('dlg'))),
    );
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Today'), findsOneWidget);

    await t.runAsync(() => LangSwitch.apply(AppLang.ar));
    await t.pump();

    expect(find.text('اليوم'), findsOneWidget, reason: 'dialog still open, now in Arabic');
    expect(field.text, 'Muqdisho');
    expect(scroll.offset, 30);
    expect(find.textContaining('الفجر'), findsWidgets);
    expect(Directionality.of(t.element(find.byKey(const ValueKey('dlg')))), TextDirection.rtl);
    expect(LangSwitch.lastSwitch.inMilliseconds, lessThan(100));

    await t.runAsync(() => LangSwitch.apply(AppLang.en));
    await t.pump();
    expect(find.text('Today'), findsOneWidget);
    expect(Directionality.of(t.element(find.byKey(const ValueKey('dlg')))), TextDirection.ltr);
    expect(t.takeException(), isNull);
  });
}
