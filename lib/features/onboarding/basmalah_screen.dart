import 'dart:async';

// ignore: deprecated_member_use (moved to package:material_ui; see README, Flutter version)
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../data/basmalah.dart';
import '../../data/daily_content.dart';
import '../../l10n/tr.dart';
import '../../state/providers.dart';
import '../shell/app_shell.dart';

/// The app after onboarding: [AppShell], with the Basmalah shown on top
///  * once, right after the first-install walkthrough, and
///  * on every app start if the user turned on Settings → Appearance →
///    "Show Basmalah when the app opens" (shorter, at most 1.5 s).
///
/// AppShell is built underneath straight away, so alarms, widgets and
/// notifications are synced exactly as without the Basmalah.
class HomeWithBasmalah extends ConsumerStatefulWidget {
  const HomeWithBasmalah({super.key});

  /// Shown once per app process at most (a language or theme change rebuilds
  /// the app but is not a new start).
  static bool _shownThisStart = false;

  @visibleForTesting
  static void debugReset() => _shownThisStart = false;

  @override
  ConsumerState<HomeWithBasmalah> createState() => _HomeWithBasmalahState();
}

class _HomeWithBasmalahState extends ConsumerState<HomeWithBasmalah> {
  BasmalahMoment? _moment;

  @override
  void initState() {
    super.initState();
    final s = ref.read(settingsProvider);
    if (HomeWithBasmalah._shownThisStart) return;
    if (!s.basmalahShown) {
      _moment = BasmalahMoment.firstTime;
    } else if (s.basmalahOnOpen) {
      _moment = BasmalahMoment.onOpen;
    }
    if (_moment == null) return;
    HomeWithBasmalah._shownThisStart = true;
    // Saved at once: closing the app during the moment won't show it again.
    if (!s.basmalahShown) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.read(settingsProvider.notifier).update((x) => x.copyWith(basmalahShown: true));
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = _moment;
    return Stack(children: [
      const AppShell(),
      if (m != null)
        Positioned.fill(
          child: BasmalahOverlay(
            moment: m,
            onDone: () {
              if (mounted) setState(() => _moment = null);
            },
          ),
        ),
    ]);
  }
}

enum BasmalahMoment {
  /// After the first-install walkthrough: fade in, about 2.6 s in total.
  firstTime(fadeIn: Duration(milliseconds: 700), hold: Duration(milliseconds: 1500), fadeOut: Duration(milliseconds: 400)),

  /// Every start (optional setting): 1.4 s in total, never more than 1.5 s.
  onOpen(fadeIn: Duration(milliseconds: 300), hold: Duration(milliseconds: 800), fadeOut: Duration(milliseconds: 300));

  const BasmalahMoment({required this.fadeIn, required this.hold, required this.fadeOut});
  final Duration fadeIn;
  final Duration hold;
  final Duration fadeOut;

  Duration get total => fadeIn + hold + fadeOut;
}

/// Full-screen, theme-coloured Basmalah. Tap anywhere to continue at once.
class BasmalahOverlay extends ConsumerStatefulWidget {
  const BasmalahOverlay({super.key, required this.moment, required this.onDone});

  final BasmalahMoment moment;
  final VoidCallback onDone;

  @override
  ConsumerState<BasmalahOverlay> createState() => _BasmalahOverlayState();
}

class _BasmalahOverlayState extends ConsumerState<BasmalahOverlay> with TickerProviderStateMixin {
  late final AnimationController _in = AnimationController(vsync: this, duration: widget.moment.fadeIn);
  late final AnimationController _out = AnimationController(vsync: this, duration: widget.moment.fadeOut);
  BasmalahArt? _art = BasmalahArt.cached;
  Timer? _hold;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    if (_art == null) {
      BasmalahArt.load().then((a) {
        if (!mounted) return;
        setState(() => _art = a);
        _start();
      });
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => _start());
    }
  }

  bool get _reduceMotion => MediaQuery.maybeOf(context)?.disableAnimations ?? false;

  void _start() {
    if (!mounted || _leaving) return;
    if (_reduceMotion) {
      _in.value = 1; // no fade: shown at once
    } else {
      _in.forward();
    }
    final wait = (_reduceMotion ? Duration.zero : widget.moment.fadeIn) + widget.moment.hold;
    _hold = Timer(wait, _leave);
  }

  Future<void> _leave() async {
    if (_leaving || !mounted) return;
    _leaving = true;
    _hold?.cancel();
    if (_reduceMotion) {
      _out.value = 1;
    } else {
      await _out.forward();
    }
    if (mounted) widget.onDone();
  }

  @override
  void dispose() {
    _hold?.cancel();
    _in.dispose();
    _out.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    final dark = Theme.of(context).brightness == Brightness.dark;
    // Theme colours, never a fixed image: dark ink on light, soft gold on dark.
    final ink = dark ? c.gold : Theme.of(context).colorScheme.onSurface;
    final bg = Theme.of(context).scaffoldBackgroundColor;
    final content = ref.watch(dailyContentProvider).value;
    final card = content?.basmalah;
    final arabic = card?.arabic.first ?? '';
    final meaning = basmalahMeaning(card, Tr.lang);
    final art = _art;
    final mq = MediaQuery.of(context);
    final landscape = mq.size.width > mq.size.height;

    return FadeTransition(
      opacity: ReverseAnimation(_out),
      // A Material gives the text the app's font and style (without it Flutter
      // shows its yellow "missing style" underline).
      child: Material(
        type: MaterialType.transparency,
        child: GestureDetector(
        key: const ValueKey('basmalah'),
        behavior: HitTestBehavior.opaque,
        onTap: _leave,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: bg,
            gradient: RadialGradient(
              radius: 0.9,
              colors: [Color.alphaBlend(c.gold.withValues(alpha: dark ? 0.10 : 0.07), bg), bg],
            ),
          ),
          child: SafeArea(
            child: Center(
              child: FadeTransition(
                opacity: CurvedAnimation(parent: _in, curve: Curves.easeOut),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Semantics(
                      label: arabic,
                      image: true,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: mq.size.width * (landscape ? 0.34 : 0.72),
                          maxHeight: mq.size.height * (landscape ? 0.62 : 0.46),
                        ),
                        child: art != null
                            ? AspectRatio(
                                aspectRatio: art.size.width / art.size.height,
                                child: RepaintBoundary(
                                  child: CustomPaint(painter: BasmalahPainter(art, ink)),
                                ),
                              )
                            // Artwork missing: the Tanzil text itself, never typed in code.
                            : FittedBox(
                                child: Text(arabic,
                                    textDirection: TextDirection.rtl,
                                    style: TextStyle(fontFamily: 'AmiriQuran', fontSize: 40, color: ink)),
                              ),
                      ),
                    ),
                    if (meaning != null) ...[
                      const SizedBox(height: 22),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: Text(
                          meaning,
                          key: const ValueKey('basmalah_meaning'),
                          textAlign: TextAlign.center,
                          style: TextStyle(color: c.muted, fontSize: 14, height: 1.45),
                        ),
                      ),
                    ],
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
      ),
    );
  }
}

/// The meaning line under the Basmalah: QuranEnc text for 1:1, verbatim, in
/// the app language. None in Arabic (the Qur'an itself is shown) and none in
/// Somali, because QuranEnc's Somali translation currently gives 1:1 in
/// English (see QUESTIONS.md); English is never shown in its place.
const basmalahMeaningLangs = {AppLang.en, AppLang.om, AppLang.am};

String? basmalahMeaning(VerseCard? card, AppLang lang) {
  if (card == null || !basmalahMeaningLangs.contains(lang)) return null;
  final m = card.meanings[lang.code];
  if (m == null || m.isEmpty || m.first.text.trim().isEmpty) return null;
  return m.first.text;
}
