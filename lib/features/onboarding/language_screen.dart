import 'dart:async';
import 'dart:convert';

// ignore: deprecated_member_use (moved to package:material_ui; see README, Flutter version)
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/ui/haptics.dart';
import '../../l10n/lang.dart';
import '../../l10n/tr.dart';
import '../../state/providers.dart';

/// The very first screen on a fresh install, before permissions or location.
/// Tapping a language switches the whole app at once; "Continue" goes on to
/// the normal onboarding in that language.
class LanguageScreen extends ConsumerStatefulWidget {
  const LanguageScreen({super.key});

  @override
  ConsumerState<LanguageScreen> createState() => _LanguageScreenState();
}

class _LanguageScreenState extends ConsumerState<LanguageScreen> {
  late AppLang _selected = Tr.lang;

  @override
  void initState() {
    super.initState();
    LangSwitch.preload();
  }

  Future<void> _pick(AppLang l) async {
    Haptics.tap();
    setState(() => _selected = l);
    await LangSwitch.apply(l);
  }

  void _continue() {
    Haptics.tap();
    unawaited(ref.read(settingsProvider.notifier).setLanguage(_selected.code));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    final t = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 12),
              children: [
                const SizedBox(height: 8),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Icon(Icons.translate_rounded, color: c.gold, size: 28),
                ),
                const SizedBox(height: 16),
                Text(tr('lang_pick_title'), style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(tr('lang_pick_sub'), style: TextStyle(color: c.muted)),
                const SizedBox(height: 24),
                LanguageList(selected: _selected, onPick: _pick),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
            child: FilledButton(
              key: const ValueKey('lang_continue'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
                backgroundColor: c.gold,
                foregroundColor: const Color(0xFF1B1405),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              ),
              onPressed: _continue,
              child: Text(tr('onb_next'), style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
        ]),
      ),
    );
  }
}

/// The five languages, each in its own name and script, with a welcome line
/// in that language. Used on first start and in Settings → Language.
class LanguageList extends StatefulWidget {
  const LanguageList({super.key, required this.selected, required this.onPick, this.highlight = true});

  final AppLang? selected;
  final ValueChanged<AppLang> onPick;
  final bool highlight;

  @override
  State<LanguageList> createState() => _LanguageListState();
}

class _LanguageListState extends State<LanguageList> {
  static Map<AppLang, String>? _welcome;

  @override
  void initState() {
    super.initState();
    if (_welcome == null) _loadWelcome();
  }

  /// Each language's own welcome line (read from its file once).
  Future<void> _loadWelcome() async {
    final m = <AppLang, String>{};
    for (final l in AppLang.values) {
      try {
        final j = jsonDecode(await rootBundle.loadString('assets/i18n/${l.code}.json', cache: false)) as Map<String, Object?>;
        m[l] = j['lang_welcome'] as String? ?? '';
      } catch (_) {
        m[l] = '';
      }
    }
    if (mounted) setState(() => _welcome = m);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    return Column(children: [
      for (final l in languageOrder)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _LangTile(
            lang: l,
            welcome: _welcome?[l] ?? '',
            selected: widget.highlight && widget.selected == l,
            gold: c.gold,
            onTap: () => widget.onPick(l),
          ),
        ),
    ]);
  }
}

/// Flag shown beside each language (emoji; Oromo has no emoji flag, so the
/// Oromia flag is drawn). See QUESTIONS.md to change them.
/// The order languages are listed in (first start and Settings → Language).
/// Separate from [AppLang] so saved settings and lookups are unaffected.
const languageOrder = [AppLang.en, AppLang.ar, AppLang.so, AppLang.am, AppLang.om];

const _emojiFlags = {
  AppLang.en: '\u{1F1EC}\u{1F1E7}', // United Kingdom
  AppLang.ar: '\u{1F1F8}\u{1F1E6}', // Saudi Arabia
  AppLang.so: '\u{1F1F8}\u{1F1F4}', // Somalia
  AppLang.am: '\u{1F1EA}\u{1F1F9}', // Ethiopia
};

class _Flag extends StatelessWidget {
  const _Flag(this.lang);
  final AppLang lang;

  @override
  Widget build(BuildContext context) {
    final emoji = _emojiFlags[lang];
    return SizedBox(
      width: 32,
      height: 24,
      child: emoji != null
          ? FittedBox(child: Text(emoji, style: const TextStyle(fontSize: 24, height: 1)))
          : ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: const CustomPaint(size: Size(32, 22), painter: _OromiaFlagPainter()),
            ),
    );
  }
}

/// Flag of the Oromia Region: red, white and black stripes with a green
/// sycamore (odaa) tree on the white stripe.
class _OromiaFlagPainter extends CustomPainter {
  const _OromiaFlagPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, band = h / 3;
    canvas.drawRect(Rect.fromLTWH(0, 0, w, band), Paint()..color = const Color(0xFFD21F26));
    canvas.drawRect(Rect.fromLTWH(0, band, w, band), Paint()..color = Colors.white);
    canvas.drawRect(Rect.fromLTWH(0, 2 * band, w, band), Paint()..color = const Color(0xFF111111));
    // The tree: a short trunk under a wide, round crown, centred on the white stripe.
    final green = Paint()..color = const Color(0xFF1E8A3C);
    final cx = w / 2, cy = band * 1.5;
    canvas.drawRect(Rect.fromCenter(center: Offset(cx, cy + band * 0.32), width: w * 0.05, height: band * 0.45), green);
    canvas.drawOval(Rect.fromCenter(center: Offset(cx, cy - band * 0.08), width: w * 0.42, height: band * 0.74), green);
    // Hairline so the white stripe doesn't vanish on a white background.
    canvas.drawRect(
      Rect.fromLTWH(0.25, 0.25, w - 0.5, h - 0.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.5
        ..color = const Color(0x33000000),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _LangTile extends StatelessWidget {
  const _LangTile({required this.lang, required this.welcome, required this.selected, required this.gold, required this.onTap});

  final AppLang lang;
  final String welcome;
  final bool selected;
  final Color gold;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    // Each row keeps its own text direction and font (so Arabic is shaped
    // right-to-left), but every row is aligned to the same side.
    final dir = lang.rtl ? TextDirection.rtl : TextDirection.ltr;
    final fallback = lang == AppLang.am ? const [EthiopicFont.family] : null;
    return Material(
      color: selected ? gold.withValues(alpha: 0.10) : c.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: selected ? gold : c.cardBorder, width: selected ? 1.5 : 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('lang_${lang.code}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 14),
          child: Row(children: [
            _Flag(lang),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(lang.nativeName,
                    textDirection: dir,
                    textAlign: TextAlign.left,
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, fontFamilyFallback: fallback)),
                if (welcome.isNotEmpty)
                  Text(welcome,
                      textDirection: dir,
                      textAlign: TextAlign.left,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: c.muted, fontSize: 13, height: 1.3, fontFamilyFallback: fallback)),
              ]),
            ),
            const SizedBox(width: 12),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 160),
              child: selected
                  ? Icon(Icons.check_rounded, key: const ValueKey('on'), color: gold, size: 22)
                  : const SizedBox(key: ValueKey('off'), width: 22, height: 22),
            ),
          ]),
        ),
      ),
    );
  }
}
