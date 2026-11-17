import 'dart:math' as math;
import 'dart:ui' as ui;

// ignore: deprecated_member_use (moved to package:material_ui; see README, Flutter version)
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/ui/haptics.dart';
import '../../core/ui/perf.dart';
import '../../core/ui/widgets.dart';
import '../../data/daily_content.dart';
import '../../l10n/tr.dart';
import '../../platform/native_bridge.dart';
import '../../platform/telemetry.dart';
import '../../state/providers.dart';

/// Amiri Quran (SIL Open Font Licence): registered on first use only, so it
/// costs nothing at start-up. Until it is ready the system Arabic font shows.
class QuranFont {
  QuranFont._();
  static const family = 'AmiriQuran';
  static Future<void>? _loading;
  static bool ready = false;

  static Future<void> ensure() => _loading ??= () async {
        try {
          await (FontLoader(family)..addFont(rootBundle.load('assets/fonts/AmiriQuran.ttf'))).load();
          ready = true;
        } catch (_) {}
      }();
}

/// Ayah of the Day (emerald) and Dua of the Day (gold), two separate cards.
///
/// Text only from assets/data/daily_verses.json (Tanzil + QuranEnc.com,
/// verbatim; see tools/quran). Same cards for everyone on a given day,
/// offline. Hidden with Settings → Ayah & Dua → Show on the home page.
class DailyCards extends ConsumerStatefulWidget {
  const DailyCards({super.key});

  @override
  ConsumerState<DailyCards> createState() => _DailyCardsState();
}

class _DailyCardsState extends ConsumerState<DailyCards> {
  @override
  void initState() {
    super.initState();
    QuranFont.ensure().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(settingsProvider.select((s) => s.showDaily))) return const SizedBox.shrink();
    final content = ref.watch(dailyContentProvider).value;
    if (content == null || content.isEmpty) return const SizedBox.shrink();
    final today = ref.watch(todayProvider);
    final c = context.waqt;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        DailyItemCard(
          key: const ValueKey('daily_ayah'),
          label: tr('daily_ayah'),
          icon: Icons.menu_book_rounded,
          accent: c.emerald,
          card: content.ayahFor(today),
          content: content,
        ),
        const SizedBox(height: 16),
        DailyItemCard(
          key: const ValueKey('daily_dua'),
          label: tr('daily_dua'),
          icon: Icons.volunteer_activism_rounded,
          accent: c.gold,
          card: content.duaFor(today),
          content: content,
        ),
      ]),
    );
  }
}

/// One daily card (public for tests and the Saved list).
class DailyItemCard extends ConsumerStatefulWidget {
  const DailyItemCard({
    super.key,
    required this.label,
    required this.icon,
    required this.accent,
    required this.card,
    required this.content,
  });

  final String label;
  final IconData icon;
  final Color accent;
  final VerseCard card;
  final DailyContent content;

  @override
  ConsumerState<DailyItemCard> createState() => _DailyItemCardState();
}

class _DailyItemCardState extends ConsumerState<DailyItemCard> {
  final _shot = GlobalKey();
  bool _expanded = false;
  bool _capturing = false;

  VerseCard get card => widget.card;

  /// Arabic with mushaf-style ayah-end markers between ayat (display only).
  String get _arabic {
    if (card.arabic.length == 1) return card.arabic.first;
    final b = StringBuffer();
    for (var i = 0; i < card.arabic.length; i++) {
      if (i > 0) b.write(' ');
      b.write(card.arabic[i]);
      b.write(' \u06DD${_arabicIndic(card.from + i)}');
    }
    return b.toString();
  }

  static String _arabicIndic(int n) =>
      String.fromCharCodes('$n'.codeUnits.map((c) => c - 0x30 + 0x0660));

  List<Meaning>? get _meanings => card.meaningFor(Tr.lang);

  String get _meaning {
    final m = _meanings;
    if (m == null) return '';
    if (m.length == 1) return m.first.text;
    return [for (var i = 0; i < m.length; i++) '(${Tr.digits('${card.from + i}')}) ${m[i].text}'].join(' ');
  }

  String get _footnotes => (_meanings ?? const []).map((m) => m.footnotes.trim()).where((f) => f.isNotEmpty).join('\n');

  String get _reference => tr('daily_surah_ref', {'surah': widget.content.surahName(card.sura), 'ref': card.ref});

  String get _source {
    final lang = card.meaningLang(Tr.lang);
    if (lang == null) return tr('daily_source_text');
    return tr('daily_source_meaning', {'translator': widget.content.translators[lang] ?? 'QuranEnc.com'});
  }

  bool get _long => _arabic.length > 190 || _meaning.length > 320;

  /// Arabic, meaning, reference and sources, ready to paste or send.
  String get _text => [
        _arabic,
        if (_meaning.isNotEmpty) _meaning,
        '— $_reference',
        _source,
        if (card.meaningLang(Tr.lang) != null) tr('daily_source_text'),
      ].join('\n\n');

  Future<void> _shareImage() async {
    Haptics.tap();
    setState(() {
      _capturing = true;
      _expanded = true;
    });
    await WidgetsBinding.instance.endOfFrame;
    try {
      final boundary = _shot.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 2.5);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (bytes == null) return;
      final ok = await NativeBridge.shareImage(bytes.buffer.asUint8List(), '$_reference\n$_source');
      Telemetry.log('daily_share', {'kind': widget.card.id.split(':').first});
      if (!ok) await NativeBridge.shareText(_text);
    } finally {
      if (mounted) setState(() => _capturing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    final t = Theme.of(context).textTheme;
    final ink = Theme.of(context).colorScheme.onSurface;
    final accent = widget.accent;
    final saved = ref.watch(bookmarksProvider).contains(card.id);
    final collapsed = _long && !_expanded;
    final meaning = _meaning;

    final body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // Header: badge · label · bookmark
      Row(children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(color: accent.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(11)),
          child: Icon(widget.icon, size: 19, color: accent),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(widget.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: c.muted, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.1)),
        ),
        if (!_capturing)
          IconButton(
            key: ValueKey('bookmark_${card.id}'),
            tooltip: saved ? tr('daily_unsave') : tr('daily_save'),
            visualDensity: VisualDensity.compact,
            onPressed: () {
              Haptics.tap();
              ref.read(bookmarksProvider.notifier).toggle(card.id);
              if (!saved) Telemetry.log('daily_bookmark', {'kind': card.id.split(':').first});
              showToast(context, saved ? tr('daily_removed') : tr('daily_saved'),
                  icon: saved ? Icons.bookmark_remove_rounded : Icons.bookmark_added_rounded);
            },
            icon: Icon(saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded, color: accent),
          ),
      ]),
      const SizedBox(height: 12),

      // Arabic on a tinted panel with a faint star ornament behind it.
      ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.06),
            border: Border.all(color: accent.withValues(alpha: 0.16)),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Stack(children: [
            if (!Perf.lite)
              Positioned.fill(
                child: IgnorePointer(child: CustomPaint(painter: _StarOrnament(accent.withValues(alpha: 0.07)))),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
              child: Column(children: [
                _Divider(color: accent),
                const SizedBox(height: 10),
                Text(
                  _arabic,
                  textDirection: TextDirection.rtl,
                  textAlign: TextAlign.center,
                  maxLines: collapsed ? 4 : null,
                  overflow: collapsed ? TextOverflow.fade : null,
                  style: TextStyle(
                    fontFamily: QuranFont.family,
                    fontSize: 24,
                    height: 2.0,
                    color: ink,
                  ),
                ),
                const SizedBox(height: 10),
                _Divider(color: accent),
              ]),
            ),
          ]),
        ),
      ),

      if (meaning.isNotEmpty) ...[
        const SizedBox(height: 12),
        Text(
          meaning,
          maxLines: collapsed ? 4 : null,
          overflow: collapsed ? TextOverflow.ellipsis : null,
          style: t.bodyLarge?.copyWith(height: 1.55, color: ink.withValues(alpha: 0.88)),
        ),
      ],
      if (!collapsed && _footnotes.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text(_footnotes, style: TextStyle(color: c.muted, fontSize: 12, height: 1.4)),
      ],
      if (_long && !_capturing)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            key: ValueKey('more_${card.id}'),
            onPressed: () => setState(() => _expanded = !_expanded),
            style: TextButton.styleFrom(foregroundColor: accent, padding: const EdgeInsets.symmetric(horizontal: 4)),
            icon: Icon(_expanded ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 18),
            label: Text(_expanded ? tr('daily_less') : tr('daily_more')),
          ),
        ),
      const SizedBox(height: 10),

      // Reference · actions
      Row(children: [
        Flexible(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(color: accent.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(99)),
            child: Text(_reference,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: accent, fontSize: 12, fontWeight: FontWeight.w700)),
          ),
        ),
        const Spacer(),
        if (!_capturing) ...[
          _IconAction(
            icon: Icons.image_outlined,
            tooltip: tr('daily_share_image'),
            color: accent,
            onTap: _shareImage,
          ),
          const SizedBox(width: 4),
          _IconAction(
            icon: Icons.copy_rounded,
            tooltip: tr('common_copy'),
            color: accent,
            onTap: () async {
              Haptics.success();
              await Clipboard.setData(ClipboardData(text: _text));
              Telemetry.log('daily_copy', {'kind': widget.card.id.split(':').first});
              if (context.mounted) showToast(context, tr('common_copied'), icon: Icons.check_rounded);
            },
          ),
        ],
      ]),
      const SizedBox(height: 8),
      Text(_source, style: TextStyle(color: c.muted, fontSize: 11.5, height: 1.3)),
      if (_capturing && card.meaningLang(Tr.lang) != null) ...[
        const SizedBox(height: 2),
        Text(tr('daily_source_text'), style: TextStyle(color: c.muted, fontSize: 11.5, height: 1.3)),
      ],
    ]);

    return RepaintBoundary(
      key: _shot,
      child: SoftCard(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        onTap: _long ? () => setState(() => _expanded = !_expanded) : null,
        child: AnimatedSize(
          duration: Perf.lite ? Duration.zero : const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: body,
        ),
      ),
    );
  }
}

/// Bookmarked cards (Settings → Ayah & Dua → Saved).
class SavedVersesScreen extends ConsumerWidget {
  const SavedVersesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ids = ref.watch(bookmarksProvider);
    final content = ref.watch(dailyContentProvider).value;
    final c = context.waqt;
    final cards = [for (final id in ids) ?content?.byId(id)];
    return Scaffold(
      appBar: AppBar(title: Text(tr('daily_saved_title'))),
      body: content == null
          ? const Center(child: CircularProgressIndicator())
          : cards.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(tr('daily_saved_empty'), textAlign: TextAlign.center, style: TextStyle(color: c.muted)),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                  itemCount: cards.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 14),
                  itemBuilder: (_, i) {
                    final v = cards[i];
                    final dua = v.kind == 'dua';
                    return DailyItemCard(
                      key: ValueKey(v.id),
                      label: tr(dua ? 'daily_dua_label' : 'daily_ayah_label'),
                      icon: dua ? Icons.volunteer_activism_rounded : Icons.menu_book_rounded,
                      accent: dua ? c.gold : c.emerald,
                      card: v,
                      content: content,
                    );
                  },
                ),
    );
  }
}

/// Thin line with a small diamond in the middle, framing the Arabic.
class _Divider extends StatelessWidget {
  const _Divider({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) {
    Widget line() => Expanded(child: Container(height: 1, color: color.withValues(alpha: 0.25)));
    return Row(children: [
      line(),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Transform.rotate(
          angle: math.pi / 4,
          child: Container(width: 6, height: 6, color: color.withValues(alpha: 0.55)),
        ),
      ),
      line(),
    ]);
  }
}

class _IconAction extends StatelessWidget {
  const _IconAction({required this.icon, required this.tooltip, required this.color, required this.onTap});
  final IconData icon;
  final String tooltip;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: tooltip,
        onPressed: onTap,
        visualDensity: VisualDensity.compact,
        style: IconButton.styleFrom(backgroundColor: color.withValues(alpha: 0.10)),
        icon: Icon(icon, size: 19, color: color),
      );
}

/// Large eight-point star (two overlapping squares), faint, in the panel's
/// top corner: a quiet geometric accent, painted once.
class _StarOrnament extends CustomPainter {
  _StarOrnament(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide * 0.55;
    final center = Offset(size.width - r * 0.35, r * 0.35);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (final scale in const [1.0, 0.66]) {
      for (final rot in const [0.0, math.pi / 4]) {
        final path = Path();
        for (var i = 0; i < 4; i++) {
          final a = rot + i * math.pi / 2;
          final p = center + Offset(math.cos(a), math.sin(a)) * r * scale;
          i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
        }
        path.close();
        canvas.drawPath(path, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_StarOrnament old) => old.color != color;
}
