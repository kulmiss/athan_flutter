import 'dart:async';
import 'dart:math' as math;

// ignore: deprecated_member_use (moved to package:material_ui; see README, Flutter version)
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/prayer/prayer_calculator.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/haptics.dart';
import '../../core/ui/perf.dart';
import '../../core/ui/widgets.dart';
import '../../data/settings.dart';
import '../../state/providers.dart';
import 'prayer_list.dart';
import '../../l10n/tr.dart';

/// Swipeable "Today" section: four designs of the same prayer times.
/// The last one viewed is remembered.
class PrayerViewsCarousel extends ConsumerStatefulWidget {
  const PrayerViewsCarousel({super.key});

  @override
  ConsumerState<PrayerViewsCarousel> createState() => _PrayerViewsCarouselState();
}

class _PrayerViewsCarouselState extends ConsumerState<PrayerViewsCarousel> {
  static List<String> get _labels => [tr('view_list'), tr('view_timeline'), tr('view_grid'), tr('view_dial')];
  static const _icons = [Icons.view_list_rounded, Icons.timeline_rounded, Icons.grid_view_rounded, Icons.donut_large_rounded];

  late int _page = math.min(3, math.max(0, ref.read(settingsProvider).homePrayerView));
  late final PageController _pc = PageController(initialPage: _page, viewportFraction: 0.93);

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  void _go(int i) {
    Haptics.tap();
    _pc.animateToPage(i, duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    // Grow with the phone's font size so nothing is clipped on large text.
    final ts = MediaQuery.textScalerOf(context);
    final double rowH = 24.0 + math.max<double>(40.0, ts.scale(16) * 1.6);
    final double height = math.max<double>(420.0, rowH * 6 + 28);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // Header: "Today" title + design switcher, always visible.
      Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(10, 22, 6, 12),
        child: Row(children: [
          Container(
            width: 4,
            height: 18,
            decoration: BoxDecoration(color: c.gold, borderRadius: BorderRadius.circular(2)),
          ),
          const SizedBox(width: 10),
          Text(tr('common_today'), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
          const Spacer(),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: c.cardBorder),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              for (var i = 0; i < 4; i++)
                Semantics(
                  button: true,
                  selected: i == _page,
                  label: tr('view_label', {'name': _labels[i]}),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _go(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      decoration: BoxDecoration(
                        color: i == _page ? c.gold.withValues(alpha: 0.18) : Colors.transparent,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Icon(_icons[i], size: 18, color: i == _page ? c.gold : c.muted),
                    ),
                  ),
                ),
            ]),
          ),
        ]),
      ),
      SizedBox(
        height: height,
        child: PageView(
          controller: _pc,
          padEnds: false,
          physics: const BouncingScrollPhysics(),
          onPageChanged: (i) {
            Haptics.tap();
            setState(() => _page = i);
            ref.read(settingsProvider.notifier).update((s) => s.copyWith(homePrayerView: i));
          },
          children: const [
            _Page(scroll: true, child: PrayerListCard()),
            _Page(child: _TimelineView()),
            _Page(child: _GridView()),
            _Page(child: _DialView()),
          ],
        ),
      ),
      const SizedBox(height: 8),
      Center(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: Text(
            tr('view_swipe', {'name': _labels[_page]}),
            key: ValueKey(_page),
            style: TextStyle(color: c.muted, fontSize: 12),
          ),
        ),
      ),
    ]);
  }
}

class _Page extends StatelessWidget {
  const _Page({required this.child, this.scroll = false});
  final Widget child;
  final bool scroll;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        // Never scrolls (so the home page scrolls normally); just prevents
        // an overflow stripe on extreme font sizes.
        child: scroll ? SingleChildScrollView(physics: const NeverScrollableScrollPhysics(), child: child) : child,
      );
}

// ------------------------------------------------------------------ shared

/// Rebuilds its child once a minute (for "in 1h 24m" labels), and only
/// while visible.
class _MinuteBuilder extends StatefulWidget {
  const _MinuteBuilder({required this.builder});
  final WidgetBuilder builder;

  @override
  State<_MinuteBuilder> createState() => _MinuteBuilderState();
}

class _MinuteBuilderState extends State<_MinuteBuilder> {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _t = Timer(Duration(seconds: 60 - now.second), () {
      if (mounted) setState(() {});
      _t = Timer.periodic(const Duration(minutes: 1), (_) {
        if (mounted) setState(() {});
      });
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

String _rel(Duration d) => relTime(d);

/// Time-of-day tint per prayer (shared by Grid and Dial).
const _tints = <Prayer, List<Color>>{
  Prayer.fajr: [Color(0xFF3A2A66), Color(0xFF8E5A86)],
  Prayer.sunrise: [Color(0xFFE9B97F), Color(0xFFF6D9A8)],
  Prayer.dhuhr: [Color(0xFF1B6EA6), Color(0xFF5FAED6)],
  Prayer.asr: [Color(0xFFB9773A), Color(0xFFE0A35E)],
  Prayer.maghrib: [Color(0xFF7D3460), Color(0xFFEB7D45)],
  Prayer.isha: [Color(0xFF0E1834), Color(0xFF243A6A)],
};

IconData _icon(Prayer p) => switch (p) {
      Prayer.fajr => Icons.nights_stay_rounded,
      Prayer.sunrise => Icons.wb_sunny_rounded,
      Prayer.dhuhr => Icons.light_mode_rounded,
      Prayer.asr => Icons.wb_cloudy_rounded,
      Prayer.maghrib => Icons.wb_twilight_rounded,
      Prayer.isha => Icons.bedtime_rounded,
    };

// ------------------------------------------------------------- 2. timeline

class _TimelineView extends ConsumerWidget {
  const _TimelineView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayScheduleProvider);
    final m = ref.watch(prayerMomentProvider);
    final use24h = ref.watch(settingsProvider.select((s) => s.use24h));
    final c = context.waqt;
    final t = Theme.of(context).textTheme;

    return SoftCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: _MinuteBuilder(builder: (context) {
        final now = DateTime.now();
        return Column(children: [
          for (final p in Prayer.values)
            Expanded(
              child: Builder(builder: (_) {
                final time = today[p];
                final passed = time != null && time.isBefore(now);
                final isCurrent = p == m.current && passed;
                final isNext = !m.nextIsTomorrow && p == m.next;
                final node = isCurrent ? c.gold : (passed ? c.emerald : (isNext ? c.gold : c.muted));
                return Row(children: [
                  SizedBox(
                    width: 64,
                    child: Text(
                      formatTime(time, use24h: use24h),
                      style: t.titleMedium?.copyWith(
                        fontWeight: isNext || isCurrent ? FontWeight.w700 : FontWeight.w500,
                        color: passed && !isCurrent ? c.muted : null,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  // Rail + node
                  SizedBox(
                    width: 28,
                    child: CustomPaint(
                      painter: _RailNode(
                        color: node,
                        filled: passed,
                        glow: isCurrent || isNext,
                        first: p == Prayer.values.first,
                        last: p == Prayer.values.last,
                        railDone: c.emerald,
                        railTodo: c.cardBorder,
                        doneAbove: passed,
                        doneBelow: () {
                          final nxt = p.index + 1 < 6 ? today.times[p.index + 1] : null;
                          return nxt != null && nxt.isBefore(now);
                        }(),
                      ),
                      child: const SizedBox.expand(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Text(p.label,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: isCurrent || isNext ? c.gold : (passed ? c.muted : null),
                            )),
                        const SizedBox(width: 6),
                        Text(p.arabic, style: TextStyle(color: c.muted, fontSize: 12)),
                      ]),
                      if (time != null)
                        Text(
                          isCurrent ? tr('view_now_started', {'t': _rel(time.difference(now))}) : _rel(time.difference(now)),
                          style: TextStyle(color: c.muted, fontSize: 12),
                        ),
                    ]),
                  ),
                  if (isNext)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: c.gold.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(8)),
                      child: Text(tr('view_next_caps'), style: TextStyle(color: c.gold, fontSize: 10.5, fontWeight: FontWeight.w800)),
                    ),
                ]);
              }),
            ),
        ]);
      }),
    );
  }
}

class _RailNode extends CustomPainter {
  _RailNode({
    required this.color,
    required this.filled,
    required this.glow,
    required this.first,
    required this.last,
    required this.railDone,
    required this.railTodo,
    required this.doneAbove,
    required this.doneBelow,
  });

  final Color color, railDone, railTodo;
  final bool filled, glow, first, last, doneAbove, doneBelow;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2, cy = size.height / 2;
    final rail = Paint()..strokeWidth = 2.5..strokeCap = StrokeCap.round;
    if (!first) canvas.drawLine(Offset(cx, 0), Offset(cx, cy - 8), rail..color = doneAbove ? railDone : railTodo);
    if (!last) canvas.drawLine(Offset(cx, cy + 8), Offset(cx, size.height), rail..color = doneBelow ? railDone : railTodo);
    if (glow && !Perf.lite) canvas.drawCircle(Offset(cx, cy), 11, Paint()..color = color.withValues(alpha: 0.22));
    if (filled) {
      canvas.drawCircle(Offset(cx, cy), 6.5, Paint()..color = color);
    } else {
      canvas.drawCircle(Offset(cx, cy), 6, Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2);
    }
  }

  @override
  bool shouldRepaint(_RailNode o) =>
      o.color != color || o.filled != filled || o.glow != glow || o.doneAbove != doneAbove || o.doneBelow != doneBelow;
}

// ----------------------------------------------------------------- 3. grid

class _GridView extends ConsumerWidget {
  const _GridView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayScheduleProvider);
    final m = ref.watch(prayerMomentProvider);
    final s = ref.watch(settingsProvider);
    final now = DateTime.now();
    return LayoutBuilder(builder: (context, box) {
     // Fit exactly 3 rows into the available height, whatever the width.
     final tileW = (box.maxWidth - 10) / 2;
     final tileH = (box.maxHeight - 20) / 3;
     return GridView.count(
      crossAxisCount: 2,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: tileW / tileH,
      children: [
        for (final p in Prayer.values)
          _GridTile(
            prayer: p,
            time: today[p],
            use24h: s.use24h,
            mode: s.modes[p.index],
            isCurrent: p == m.current && today[p] != null && !today[p]!.isAfter(now),
            isNext: !m.nextIsTomorrow && p == m.next,
          ),
      ],
     );
    });
  }
}

class _GridTile extends StatelessWidget {
  const _GridTile({
    required this.prayer,
    required this.time,
    required this.use24h,
    required this.mode,
    required this.isCurrent,
    required this.isNext,
  });

  final Prayer prayer;
  final DateTime? time;
  final bool use24h;
  final AlertMode mode;
  final bool isCurrent;
  final bool isNext;

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    final tint = _tints[prayer]!;
    final light = prayer == Prayer.sunrise;
    final fg = light ? const Color(0xFF4A3A22) : Colors.white;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Color.lerp(tint[0], tint[1], 0.45),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: isCurrent ? c.gold : Colors.transparent, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 12, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(_icon(prayer), size: 18, color: fg.withValues(alpha: 0.9)),
            const Spacer(),
            if (isCurrent || isNext)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: isCurrent ? c.gold : Colors.white.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(isCurrent ? tr('view_now_caps') : tr('view_next_caps'),
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: isCurrent ? const Color(0xFF1B1405) : fg,
                    )),
              )
            else
              Icon(mode.icon, size: 15, color: fg.withValues(alpha: 0.6)),
          ]),
          const Spacer(),
          Text(prayer.label, style: TextStyle(color: fg.withValues(alpha: 0.9), fontWeight: FontWeight.w600)),
          Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
            Text(formatTime(time, use24h: use24h),
                style: TextStyle(
                  color: fg,
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                )),
            if (!use24h) ...[
              const SizedBox(width: 4),
              Text(amPm(time), style: TextStyle(color: fg.withValues(alpha: 0.7), fontSize: 11, fontWeight: FontWeight.w600)),
            ],
            const Spacer(),
            Text(prayer.arabic, style: TextStyle(color: fg.withValues(alpha: 0.75), fontSize: 13)),
          ]),
        ]),
      ),
    );
  }
}

// ----------------------------------------------------------------- 4. dial

class _DialView extends ConsumerWidget {
  const _DialView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayScheduleProvider);
    final m = ref.watch(prayerMomentProvider);
    final use24h = ref.watch(settingsProvider.select((s) => s.use24h));
    final c = context.waqt;
    final t = Theme.of(context).textTheme;
    return SoftCard(
      padding: const EdgeInsets.all(14),
      child: _MinuteBuilder(builder: (context) {
        final now = DateTime.now();
        return Stack(alignment: Alignment.center, children: [
          AspectRatio(
            aspectRatio: 1,
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _DialPainter(
                  today: today,
                  now: now,
                  next: m.nextIsTomorrow ? null : m.next,
                  gold: c.gold,
                  ink: Theme.of(context).colorScheme.onSurface,
                  muted: c.muted,
                  track: c.cardBorder,
                  use24h: use24h,
                ),
              ),
            ),
          ),
          Column(mainAxisSize: MainAxisSize.min, children: [
            Text(tr('view_next_caps'), style: t.labelSmall?.copyWith(color: c.muted)),
            Text(m.next.label, style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
            Text(m.next.arabic, style: TextStyle(color: c.gold, fontSize: 15)),
            const SizedBox(height: 4),
            Text(
              timeLabel(m.nextTime, use24h: use24h),
              style: t.titleMedium?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
            ),
            Text(_rel(m.nextTime.difference(now)), style: TextStyle(color: c.muted, fontSize: 12.5)),
          ]),
        ]);
      }),
    );
  }
}

class _DialPainter extends CustomPainter {
  _DialPainter({
    required this.today,
    required this.now,
    required this.next,
    required this.gold,
    required this.ink,
    required this.muted,
    required this.track,
    required this.use24h,
  });

  final DaySchedule today;
  final DateTime now;
  final Prayer? next;
  final Color gold, ink, muted, track;
  final bool use24h;

  // Midnight at the bottom, noon at the top (the sun's path).
  double _angle(DateTime t) {
    final h = t.hour + t.minute / 60.0;
    return math.pi / 2 + h / 24 * 2 * math.pi;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final ctr = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 38;
    final rect = Rect.fromCircle(center: ctr, radius: r);

    // Night ring, then the daylight arc (sunrise to maghrib).
    canvas.drawCircle(ctr, r, Paint()
      ..color = const Color(0xFF1B2B4F).withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14);
    final rise = today[Prayer.sunrise], set = today[Prayer.maghrib];
    if (rise != null && set != null) {
      final a0 = _angle(rise), a1 = _angle(set);
      var sweep = a1 - a0;
      if (sweep < 0) sweep += 2 * math.pi;
      canvas.drawArc(rect, a0, sweep, false, Paint()
        ..shader = SweepGradient(
          startAngle: a0,
          endAngle: a0 + sweep,
          colors: const [Color(0xFFE9B97F), Color(0xFF5FAED6), Color(0xFFE0A35E), Color(0xFFEB7D45)],
        ).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14
        ..strokeCap = StrokeCap.round);
    }

    // Prayer markers + labels.
    for (final p in Prayer.values) {
      final time = today[p];
      if (time == null) continue;
      final a = _angle(time);
      final dir = Offset(math.cos(a), math.sin(a));
      final isNext = p == next;
      final pos = ctr + dir * r;
      canvas.drawCircle(pos, isNext ? 8 : 5.5, Paint()..color = isNext ? gold : ink);
      canvas.drawCircle(pos, isNext ? 4 : 2.5, Paint()..color = const Color(0xFF0B1220));
      final tp = TextPainter(
        text: TextSpan(
          text: p == Prayer.sunrise ? tr('tt_rise') : p.label,
          style: TextStyle(color: isNext ? gold : muted, fontSize: 11, fontWeight: isNext ? FontWeight.w800 : FontWeight.w600),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final lp = ctr + dir * (r + 22);
      tp.paint(canvas, lp - Offset(tp.width / 2, tp.height / 2));
    }

    // "Now" hand.
    final a = _angle(now);
    final dir = Offset(math.cos(a), math.sin(a));
    canvas.drawLine(ctr + dir * (r - 22), ctr + dir * (r + 9), Paint()
      ..color = gold
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round);
    canvas.drawCircle(ctr + dir * (r + 9), 3.5, Paint()..color = gold);
  }

  @override
  bool shouldRepaint(_DialPainter o) => o.now.minute != now.minute || o.today != today || o.next != next || o.gold != gold;
}
