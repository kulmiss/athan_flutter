// ignore: deprecated_member_use (moved to package:material_ui; see README, Flutter version)
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ui/perf.dart';

/// Athan palette: deep slate night, warm ivory day, luminous gold + emerald.
class WaqtColors extends ThemeExtension<WaqtColors> {
  const WaqtColors({
    required this.gold,
    required this.emerald,
    required this.muted,
    required this.card,
    required this.cardBorder,
    required this.heroStart,
    required this.heroEnd,
    required this.onHero,
    required this.pattern,
  });

  final Color gold;
  final Color emerald;
  final Color muted;
  final Color card;
  final Color cardBorder;
  final Color heroStart;
  final Color heroEnd;
  final Color onHero;
  final Color pattern;

  static const dark = WaqtColors(
    gold: Color(0xFFE3B75C),
    emerald: Color(0xFF3FCBA6),
    muted: Color(0xFF8A96AB),
    card: Color(0xFF121C2E),
    cardBorder: Color(0x14FFFFFF),
    heroStart: Color(0xFF17304A),
    heroEnd: Color(0xFF0C1626),
    onHero: Color(0xFFF2F5FA),
    pattern: Color(0xFFE3B75C),
  );

  static const light = WaqtColors(
    gold: Color(0xFFA87A1F),
    emerald: Color(0xFF138A6E),
    muted: Color(0xFF64748B),
    card: Color(0xFFFFFFFF),
    cardBorder: Color(0x0F0F172A),
    heroStart: Color(0xFF16324A),
    heroEnd: Color(0xFF0E1F33),
    onHero: Color(0xFFF7F5EF),
    pattern: Color(0xFFE3B75C),
  );

  @override
  WaqtColors copyWith({
    Color? gold, Color? emerald, Color? muted, Color? card, Color? cardBorder,
    Color? heroStart, Color? heroEnd, Color? onHero, Color? pattern,
  }) =>
      WaqtColors(
        gold: gold ?? this.gold,
        emerald: emerald ?? this.emerald,
        muted: muted ?? this.muted,
        card: card ?? this.card,
        cardBorder: cardBorder ?? this.cardBorder,
        heroStart: heroStart ?? this.heroStart,
        heroEnd: heroEnd ?? this.heroEnd,
        onHero: onHero ?? this.onHero,
        pattern: pattern ?? this.pattern,
      );

  @override
  WaqtColors lerp(WaqtColors? other, double t) {
    if (other == null) return this;
    return WaqtColors(
      gold: Color.lerp(gold, other.gold, t)!,
      emerald: Color.lerp(emerald, other.emerald, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      card: Color.lerp(card, other.card, t)!,
      cardBorder: Color.lerp(cardBorder, other.cardBorder, t)!,
      heroStart: Color.lerp(heroStart, other.heroStart, t)!,
      heroEnd: Color.lerp(heroEnd, other.heroEnd, t)!,
      onHero: Color.lerp(onHero, other.onHero, t)!,
      pattern: Color.lerp(pattern, other.pattern, t)!,
    );
  }
}

extension WaqtThemeX on BuildContext {
  WaqtColors get waqt => Theme.of(this).extension<WaqtColors>()!;
}

class AppTheme {
  const AppTheme._();

  static const _darkBg = Color(0xFF0B1220);
  static const _lightBg = Color(0xFFF7F5EF);

  static ThemeData dark() => _build(
        brightness: Brightness.dark,
        bg: _darkBg,
        surface: const Color(0xFF121C2E),
        onSurface: const Color(0xFFE8EDF5),
        primary: WaqtColors.dark.gold,
        secondary: WaqtColors.dark.emerald,
        ext: WaqtColors.dark,
      );

  static ThemeData light() => _build(
        brightness: Brightness.light,
        bg: _lightBg,
        surface: Colors.white,
        onSurface: const Color(0xFF0F172A),
        primary: WaqtColors.light.gold,
        secondary: WaqtColors.light.emerald,
        ext: WaqtColors.light,
      );

  static ThemeData _build({
    required Brightness brightness,
    required Color bg,
    required Color surface,
    required Color onSurface,
    required Color primary,
    required Color secondary,
    required WaqtColors ext,
  }) {
    final isDark = brightness == Brightness.dark;
    final scheme = ColorScheme(
      brightness: brightness,
      primary: primary,
      onPrimary: isDark ? const Color(0xFF1B1405) : Colors.white,
      secondary: secondary,
      onSecondary: Colors.white,
      error: const Color(0xFFE5484D),
      onError: Colors.white,
      surface: surface,
      onSurface: onSurface,
      surfaceContainerHighest: isDark ? const Color(0xFF1A263B) : const Color(0xFFEDE8DC),
      outlineVariant: ext.cardBorder,
    );
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      brightness: brightness,
      scaffoldBackgroundColor: bg,
      canvasColor: bg,
      splashFactory: InkRipple.splashFactory, // cheaper than InkSparkle on low-end GPUs
      extensions: [ext],
      visualDensity: VisualDensity.standard,
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: _AdaptiveTransitions(),
      }),
    );
    final text = base.textTheme.apply(bodyColor: onSurface, displayColor: onSurface);
    return base.copyWith(
      textTheme: text.copyWith(
        displayLarge: text.displayLarge?.copyWith(fontWeight: FontWeight.w300, letterSpacing: -1.5),
        headlineMedium: text.headlineMedium?.copyWith(fontWeight: FontWeight.w600, letterSpacing: -0.5),
        titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        labelSmall: text.labelSmall?.copyWith(letterSpacing: 1.2, fontWeight: FontWeight.w600),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        foregroundColor: onSurface,
        systemOverlayStyle: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        titleTextStyle: TextStyle(color: onSurface, fontSize: 20, fontWeight: FontWeight.w700),
      ),
      // Same calm selection style everywhere: soft gold tint, gold text.
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected) ? ext.gold.withValues(alpha: 0.16) : ext.card),
          foregroundColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected) ? ext.gold : onSurface),
          side: WidgetStatePropertyAll(BorderSide(color: ext.cardBorder)),
          shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
          textStyle: const WidgetStatePropertyAll(TextStyle(fontWeight: FontWeight.w600)),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: ext.card,
        selectedColor: ext.gold.withValues(alpha: 0.16),
        side: BorderSide(color: ext.cardBorder),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        labelStyle: TextStyle(color: onSurface, fontWeight: FontWeight.w600),
        secondaryLabelStyle: TextStyle(color: ext.gold, fontWeight: FontWeight.w700),
        showCheckmark: false,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          side: BorderSide(color: ext.cardBorder),
        ),
      ),
      cardTheme: CardThemeData(
        color: ext.card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: BorderSide(color: ext.cardBorder)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: bg,
        surfaceTintColor: Colors.transparent,
        indicatorColor: primary.withValues(alpha: 0.16),
        height: 68,
        labelTextStyle: WidgetStatePropertyAll(TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: onSurface)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? const Color(0xFF1E2A40) : const Color(0xFF0F172A),
        contentTextStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? primary : null),
        trackColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? primary.withValues(alpha: 0.35) : null),
      ),
      dividerTheme: DividerThemeData(color: ext.cardBorder, thickness: 1, space: 1),
      listTileTheme: const ListTileThemeData(contentPadding: EdgeInsets.symmetric(horizontal: 20)),
    );
  }
}

/// Zoom transitions normally; a cheap fade-up on Lite (budget GPUs).
class _AdaptiveTransitions extends PageTransitionsBuilder {
  const _AdaptiveTransitions();
  static const _zoom = ZoomPageTransitionsBuilder();
  static const _fade = FadeUpwardsPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation,
          Animation<double> secondaryAnimation, Widget child) =>
      (Perf.lite ? _fade : _zoom).buildTransitions(route, context, animation, secondaryAnimation, child);
}
