// ignore: deprecated_member_use (moved to package:material_ui; see README, Flutter version)
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/app_theme.dart';
import 'core/ui/perf.dart';
import 'features/onboarding/language_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/onboarding/basmalah_screen.dart';
import 'l10n/lang.dart';
import 'l10n/tr.dart';
import 'state/providers.dart';

class WaqtApp extends ConsumerWidget {
  const WaqtApp({super.key});

  // Built once: theme objects are expensive to create and diff.
  static final _light = AppTheme.light();
  static final _dark = AppTheme.dark();

  // Amharic adds the bundled Ethiopic font as a fallback (built once, lazily).
  static ThemeData? _lightAm, _darkAm;

  /// Screenshot tests only: real fonts instead of the test font.
  @visibleForTesting
  static List<String>? debugFonts;

  /// Font for text drawn by painters (null on phones = system font).
  static String? get painterFont => debugFonts?.first;
  static ThemeData _withEthiopic(ThemeData t) => t.copyWith(
        textTheme: t.textTheme.apply(fontFamilyFallback: const [EthiopicFont.family]),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(settingsProvider.select((s) => s.themeMode));
    final onboarded = ref.watch(settingsProvider.select((s) => s.onboarded));
    final language = ref.watch(settingsProvider.select((s) => s.language));
    ref.watch(settingsProvider.select((s) => s.liteMode)); // rebuild when Lite changes
    final am = Tr.lang == AppLang.am;
    ThemeData pick(ThemeData base, ThemeData? amTheme) {
      final fonts = debugFonts;
      if (fonts != null) {
        final f = TextStyle(fontFamily: fonts.first, fontFamilyFallback: fonts.sublist(1));
        return base.copyWith(
          textTheme: base.textTheme.apply(fontFamily: fonts.first, fontFamilyFallback: fonts.sublist(1)),
          appBarTheme: base.appBarTheme.copyWith(
              titleTextStyle: base.appBarTheme.titleTextStyle?.copyWith(fontFamily: fonts.first, fontFamilyFallback: fonts.sublist(1))),
          filledButtonTheme: FilledButtonThemeData(
              style: base.filledButtonTheme.style?.copyWith(textStyle: WidgetStatePropertyAll(f.copyWith(fontWeight: FontWeight.w700)))),
          segmentedButtonTheme: SegmentedButtonThemeData(
              style: base.segmentedButtonTheme.style?.copyWith(textStyle: WidgetStatePropertyAll(f.copyWith(fontWeight: FontWeight.w600)))),
        );
      }
      return am ? amTheme! : base;
    }

    return MaterialApp(
      title: 'Salaad',
      debugShowCheckedModeBanner: false,
      theme: pick(_light, am ? (_lightAm ??= _withEthiopic(_light)) : null),
      darkTheme: pick(_dark, am ? (_darkAm ??= _withEthiopic(_dark)) : null),
      themeMode: mode,
      themeAnimationDuration: Perf.lite ? Duration.zero : const Duration(milliseconds: 250),
      // The navigator stays the same across language changes; only the text
      // direction above it flips, so routes, sheets and state survive.
      builder: (context, child) => Directionality(textDirection: Tr.direction, child: child!),
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 450),
        switchInCurve: Curves.easeOutCubic,
        child: onboarded
            ? const HomeWithBasmalah()
            : language.isEmpty
                ? const LanguageScreen()
                : const OnboardingScreen(),
      ),
    );
  }
}
