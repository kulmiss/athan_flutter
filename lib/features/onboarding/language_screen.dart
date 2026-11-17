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
              padding: const EdgeInsets.fromLTRB(20, 28, 20, 12),
              children: [
                Icon(Icons.translate_rounded, color: c.gold, size: 34),
                const SizedBox(height: 14),
                Text(tr('lang_pick_title'),
                    textAlign: TextAlign.center, style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Text(tr('lang_pick_sub'), textAlign: TextAlign.center, style: TextStyle(color: c.muted)),
                const SizedBox(height: 22),
                LanguageList(selected: _selected, onPick: _pick),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
            child: FilledButton(
              key: const ValueKey('lang_continue'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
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
      for (final l in AppLang.values)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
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
    // Each row keeps its own direction and font, whatever the app language.
    final dir = lang.rtl ? TextDirection.rtl : TextDirection.ltr;
    final fallback = lang == AppLang.am ? const [EthiopicFont.family] : null;
    return Material(
      color: selected ? gold.withValues(alpha: 0.12) : c.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: selected ? gold : c.cardBorder, width: selected ? 1.6 : 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('lang_${lang.code}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(lang.nativeName,
                    textDirection: dir,
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, fontFamilyFallback: fallback)),
                if (welcome.isNotEmpty)
                  Text(welcome,
                      textDirection: dir,
                      style: TextStyle(color: c.muted, fontSize: 13, height: 1.3, fontFamilyFallback: fallback)),
              ]),
            ),
            const SizedBox(width: 12),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: selected
                  ? Icon(Icons.check_circle_rounded, key: const ValueKey('on'), color: gold)
                  : Icon(Icons.circle_outlined, key: const ValueKey('off'), color: c.muted.withValues(alpha: 0.5)),
            ),
          ]),
        ),
      ),
    );
  }
}
