import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use (moved to package:material_ui; see README, Flutter version)
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/prayer/prayer_calculator.dart';
import '../../core/prayer/qibla.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/haptics.dart';
import '../../core/ui/perf.dart';
import '../../core/ui/widgets.dart';
import '../../data/settings.dart';
import '../../state/providers.dart';
import '../settings/athan_screen.dart';
import '../timetable/timetable_screen.dart';
import '../../l10n/tr.dart';

// Home v3: a mix of three ideas.
//   SunHero       the sun (or moon) on the day's arc + a large calm countdown
//   PrayerCards   a row of equal cards, the next prayer tinted gold
//   ShortcutTiles 2x2 tiles with live info (Qibla, Athan, Month, Silent)

IconData prayerIcon(Prayer p) => switch (p) {
      Prayer.fajr => Icons.nights_stay_rounded,
      Prayer.sunrise => Icons.wb_twilight_rounded,
      Prayer.dhuhr => Icons.light_mode_rounded,
      Prayer.asr => Icons.wb_sunny_outlined,
      Prayer.maghrib => Icons.wb_twilight_rounded,
      Prayer.isha => Icons.bedtime_rounded,
    };

String _rel(Duration d) => relTime(d);

/// 1 Hz clock that idles while the tab is hidden. Only listeners repaint.
mixin _Ticker<T extends StatefulWidget> on State<T> {
  final now = ValueNotifier<DateTime>(DateTime.now());
  Timer? _timer;
  ValueListenable<TickerModeData>? _enabled;

  @override
  void initState() {
    super.initState();
    _timer = Timer(Duration(milliseconds: 1000 - DateTime.now().millisecond), () {
      _tick();
      _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _enabled = TickerMode.getValuesNotifier(context);
  }

  void _tick() {
    if (!mounted || _enabled?.value.enabled == false) return;
    now.value = DateTime.now();
  }

  @override
  void dispose() {
    _timer?.cancel();
    now.dispose();
    super.dispose();
  }
}

// =================================================================== hero

class SunHero extends ConsumerStatefulWidget {
  const SunHero({super.key});

  @override
  ConsumerState<SunHero> createState() => _SunHeroState();
}

class _SunHeroState extends ConsumerState<SunHero> with _Ticker {
  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayScheduleProvider);
    final m = ref.watch(prayerMomentProvider);
    final use24h = ref.watch(settingsProvider.select((s) => s.use24h));
    final c = context.waqt;
    final ink = Theme.of(context).colorScheme.onSurface;

    return Column(children: [
      SizedBox(
        height: 128,
        child: RepaintBoundary(
          child: ValueListenableBuilder<DateTime>(
            valueListenable: now,
            builder: (_, t, _) => CustomPaint(
              size: Size.infinite,
              painter: _ArcPainter(
                // Repaint the arc once a minute, not every second.
                now: DateTime(t.year, t.month, t.day, t.hour, t.minute),
                sunrise: today[Prayer.sunrise],
                dhuhr: today[Prayer.dhuhr],
                asr: today[Prayer.asr],
                maghrib: today[Prayer.maghrib],
                track: c.cardBorder,
                gold: c.gold,
                moon: c.muted,
                bg: Theme.of(context).scaffoldBackgroundColor,
              ),
            ),
          ),
        ),
      ),
      const SizedBox(height: 6),
      Text(m.nextIsTomorrow ? tr('home_next_tomorrow_in', {'prayer': m.next.label}) : tr('home_next_in', {'prayer': m.next.label}),
          style: TextStyle(color: c.muted, fontSize: 14)),
      ValueListenableBuilder<DateTime>(
        valueListenable: now,
        builder: (_, t, _) => Text(
          formatCountdown(m.nextTime.difference(t)),
          style: TextStyle(
            color: ink,
            fontSize: 58,
            fontWeight: FontWeight.w200,
            height: 1.1,
            letterSpacing: -0.5,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
      const SizedBox(height: 2),
      Text(
        [m.next.arabic, timeLabel(m.nextTime, use24h: use24h)].where((e) => e.isNotEmpty).join('  ·  '),
        style: TextStyle(color: c.gold, fontSize: 16),
      ),
    ]);
  }
}

/// Half-circle arc from sunrise (left) to Maghrib (right). By day the sun
/// travels along it with a gold trail; by night a moon travels a dim arc.
class _ArcPainter extends CustomPainter {
  _ArcPainter({
    required this.now,
    required this.sunrise,
    required this.dhuhr,
    required this.asr,
    required this.maghrib,
    required this.track,
    required this.gold,
    required this.moon,
    required this.bg,
  });

  final DateTime now;
  final DateTime? sunrise, dhuhr, asr, maghrib;
  final Color track, gold, moon, bg;

  @override
  void paint(Canvas canvas, Size size) {
    final r = math.min(size.width / 2 - 16, size.height - 14);
    final ctr = Offset(size.width / 2, size.height - 6);
    final rect = Rect.fromCircle(center: ctr, radius: r);

    // Horizon.
    canvas.drawLine(Offset(ctr.dx - r - 14, ctr.dy), Offset(ctr.dx + r + 14, ctr.dy), Paint()
      ..color = track
      ..strokeWidth = 1);

    final rise = sunrise, set = maghrib;
    if (rise == null || set == null) return;
    final dayLen = set.difference(rise).inSeconds;
    final dayF = dayLen <= 0 ? 0.0 : now.difference(rise).inSeconds / dayLen;
    final isDay = dayF >= 0 && dayF <= 1;

    // Dotted full track.
    final dots = Paint()..color = track;
    for (var i = 0; i <= 36; i++) {
      final a = math.pi + math.pi * i / 36;
      canvas.drawCircle(ctr + Offset(math.cos(a), math.sin(a)) * r, 1.4, dots);
    }

    Offset at(double f) {
      final a = math.pi + math.pi * f.clamp(0.0, 1.0);
      return ctr + Offset(math.cos(a), math.sin(a)) * r;
    }

    double frac(DateTime? t) => t == null ? -1 : t.difference(rise).inSeconds / dayLen;

    // Dhuhr and Asr marks.
    for (final t in [dhuhr, asr]) {
      final f = frac(t);
      if (f > 0 && f < 1) canvas.drawCircle(at(f), 3, Paint()..color = isDay && dayF >= f ? gold : track);
    }

    if (isDay) {
      // Gold trail from sunrise to the sun.
      canvas.drawArc(rect, math.pi, math.pi * dayF, false, Paint()
        ..color = gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round);
      final p = at(dayF);
      if (!Perf.lite) canvas.drawCircle(p, 15, Paint()..color = gold.withValues(alpha: 0.16));
      canvas.drawCircle(p, 8.5, Paint()..color = gold);
    } else {
      // Night: moon travels Maghrib -> next sunrise along the same arc.
      final start = now.isAfter(set) ? set : set.subtract(const Duration(days: 1));
      final end = now.isAfter(set) ? rise.add(const Duration(days: 1)) : rise;
      final total = end.difference(start).inSeconds;
      final f = total <= 0 ? 0.0 : now.difference(start).inSeconds / total;
      final p = at(f);
      canvas.drawCircle(p, 8.5, Paint()..color = moon);
      canvas.drawCircle(p + const Offset(3.6, -2.6), 7.2, Paint()..color = bg); // crescent bite
    }
  }

  @override
  bool shouldRepaint(_ArcPainter o) =>
      o.now != now || o.sunrise != sunrise || o.maghrib != maghrib || o.gold != gold || o.bg != bg;
}

// ============================================================ prayer cards

/// Today's prayers as a row of equal cards. The next prayer's card is
/// tinted gold with a countdown badge; passed prayers are dimmed. The row
/// opens scrolled to the next prayer. Refreshes once a minute.
class PrayerCards extends ConsumerStatefulWidget {
  const PrayerCards({super.key});

  @override
  ConsumerState<PrayerCards> createState() => _PrayerCardsState();
}

class _PrayerCardsState extends ConsumerState<PrayerCards> {
  static const _w = 112.0; // card width
  static const _gap = 10.0;
  late final ScrollController _sc = ScrollController(initialScrollOffset: _offsetFor(_targetIndex()));
  Timer? _timer;

  int _targetIndex() {
    final m = ref.read(prayerMomentProvider);
    return m.nextIsTomorrow ? Prayer.values.length - 1 : m.next.index;
  }

  /// Keep one earlier card visible on the left for context.
  static double _offsetFor(int i) => math.max(0, (i - 1) * (_w + _gap));

  @override
  void initState() {
    super.initState();
    _timer = Timer(Duration(seconds: 60 - DateTime.now().second), () {
      if (mounted) setState(() {});
      _timer = Timer.periodic(const Duration(minutes: 1), (_) {
        if (mounted) setState(() {});
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _sc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // When a prayer passes, glide to the new next one.
    ref.listen(prayerMomentProvider, (_, _) {
      if (_sc.hasClients) {
        _sc.animateTo(
          _offsetFor(_targetIndex()).clamp(0.0, _sc.position.maxScrollExtent),
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeOutCubic,
        );
      }
    });
    final today = ref.watch(todayScheduleProvider);
    final m = ref.watch(prayerMomentProvider);
    final s = ref.watch(settingsProvider);
    final c = context.waqt;
    final now = DateTime.now();

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(6, 0, 6, 10),
        child: Text(tr('home_today_caps'),
            style: TextStyle(color: c.muted, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.1)),
      ),
      SizedBox(
        // Grows with the phone's font size so the card never overflows.
        height: 64 + 98 * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0),
        child: ListView.separated(
          controller: _sc,
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          physics: const BouncingScrollPhysics(),
          itemCount: Prayer.values.length,
          separatorBuilder: (_, _) => const SizedBox(width: _gap),
          itemBuilder: (_, i) {
            final p = Prayer.values[i];
            final isNext = !m.nextIsTomorrow && p == m.next;
            // The next prayer's own instant: after midnight in early summer the
            // next Isha is yesterday's (in minutes), not tonight's (in a day).
            final t = isNext ? m.nextTime : today[p];
            return SizedBox(
              width: _w,
              child: _PrayerCard(
                prayer: p,
                time: t,
                use24h: s.use24h,
                mode: s.modes[i],
                isNext: isNext,
                passed: !isNext && t != null && !t.isAfter(now),
                until: t == null ? '' : _rel(t.difference(now)),
              ),
            );
          },
        ),
      ),
    ]);
  }
}

class _PrayerCard extends StatelessWidget {
  const _PrayerCard({
    required this.prayer,
    required this.time,
    required this.use24h,
    required this.mode,
    required this.isNext,
    required this.passed,
    required this.until,
  });

  final Prayer prayer;
  final DateTime? time;
  final bool use24h;
  final AlertMode mode;
  final bool isNext;
  final bool passed;
  final String until;

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    final ink = Theme.of(context).colorScheme.onSurface;
    final fg = isNext ? c.gold : (passed ? c.muted : ink);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 12, 12),
      decoration: BoxDecoration(
        color: isNext ? c.gold.withValues(alpha: 0.12) : c.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: isNext ? c.gold.withValues(alpha: 0.6) : c.cardBorder),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(prayerIcon(prayer), size: 20, color: isNext ? c.gold : c.muted),
          const Spacer(),
          Icon(mode.icon, size: 14, color: mode == AlertMode.off ? c.muted.withValues(alpha: 0.6) : c.muted),
        ]),
        const Spacer(),
        Text(prayer.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: fg)),
        Text(prayer.arabic, style: TextStyle(fontSize: 12.5, color: isNext ? c.gold.withValues(alpha: 0.8) : c.muted)),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
            Text(formatTime(time, use24h: use24h),
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: isNext ? FontWeight.w600 : FontWeight.w400,
                  color: passed ? c.muted : ink,
                  fontFeatures: const [FontFeature.tabularFigures()],
                )),
            if (!use24h) ...[
              const SizedBox(width: 3),
              Text(amPm(time), style: TextStyle(color: c.muted, fontSize: 11, fontWeight: FontWeight.w600)),
            ],
          ]),
        ),
        const SizedBox(height: 6),
        // Countdown badge on the next prayer; a quiet line elsewhere.
        if (isNext)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: c.gold, borderRadius: BorderRadius.circular(10)),
            child: Text(until,
                maxLines: 1,
                style: const TextStyle(color: Color(0xFF1B1405), fontSize: 11.5, fontWeight: FontWeight.w700)),
          )
        else
          Text(passed ? tr('home_done') : until, maxLines: 1, style: TextStyle(color: c.muted, fontSize: 11.5)),
      ]),
    );
  }
}

// ========================================================== shortcut tiles

class ShortcutTiles extends ConsumerWidget {
  const ShortcutTiles({super.key, required this.onOpenTab});
  final ValueChanged<int> onOpenTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final m = ref.watch(prayerMomentProvider);
    final catalog = ref.watch(athanCatalogProvider).value;
    final c = context.waqt;
    final loc = s.effectiveLocation;
    final bearing = Qibla.bearing(loc.lat, loc.lng);
    final dir = tr('compass_${((bearing + 22.5) % 360 ~/ 45)}');

    final nextMode = s.modes[m.next.index];
    final athan = nextMode == AlertMode.off
        ? tr('home_mode_off', {'prayer': m.next.label})
        : nextMode == AlertMode.notify
            ? tr('home_mode_notify', {'prayer': m.next.label})
            : (catalog?.byId(s.sounds[m.next.index]).label ?? tr('home_choose_muezzin'));
    final today = ref.watch(todayProvider);

    Widget tile(IconData icon, Color tint, String title, String sub, VoidCallback onTap, {bool on = false}) =>
        Material(
          color: on ? tint.withValues(alpha: 0.12) : c.card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: on ? tint.withValues(alpha: 0.6) : c.cardBorder),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () {
              Haptics.tap();
              onTap();
            },
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 12, 12),
              child: Row(children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(color: tint.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(12)),
                  child: Icon(icon, color: tint, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.muted, fontSize: 12)),
                  ]),
                ),
              ]),
            ),
          ),
        );

    final tiles = [
      tile(Icons.explore_rounded, c.emerald, tr('nav_qibla'), '${Tr.digits('${bearing.round()}')}° $dir', () => onOpenTab(1)),
      tile(Icons.graphic_eq_rounded, c.gold, tr('set_athan'), athan,
          () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AthanScreen()))),
      tile(Icons.calendar_month_rounded, const Color(0xFF6C8CFF), tr('home_month'), tr('home_month_timetable', {'month': monthName(today.month)}),
          () => TimetableScreen.open(context)),
      tile(
        s.silentEnabled ? Icons.do_not_disturb_on_rounded : Icons.do_not_disturb_off_outlined,
        const Color(0xFFE27D9A),
        tr('home_silent'),
        s.silentEnabled ? tr('set_silent_on', {'n': s.silentDuration}) : tr('common_off'),
        () {
          final next = !s.silentEnabled;
          ref.read(settingsProvider.notifier).update((x) => x.copyWith(silentEnabled: next));
          showToast(context, next ? tr('home_silent_on_toast') : tr('home_silent_off_toast'),
              icon: next ? Icons.do_not_disturb_on_rounded : Icons.notifications_active_rounded);
        },
        on: s.silentEnabled,
      ),
    ];

    return Column(children: [
      Row(children: [Expanded(child: tiles[0]), const SizedBox(width: 10), Expanded(child: tiles[1])]),
      const SizedBox(height: 10),
      Row(children: [Expanded(child: tiles[2]), const SizedBox(width: 10), Expanded(child: tiles[3])]),
    ]);
  }
}

// ============================================================ ramadan strip

/// Shown during Ramadan (or when Ramadan alerts are set to "Always"):
/// the day of Ramadan, when Suhoor ends (Imsak) and when to break the fast.
class RamadanStrip extends ConsumerWidget {
  const RamadanStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final hijri = ref.watch(hijriTodayProvider);
    final active = switch (s.ramadanMode) {
      1 => true,
      2 => false,
      _ => hijri.isRamadan,
    };
    if (!active) return const SizedBox.shrink();
    final today = ref.watch(todayScheduleProvider);
    final c = context.waqt;
    final fajr = today[Prayer.fajr];
    final imsak = fajr?.subtract(const Duration(minutes: 10));
    final iftar = today[Prayer.maghrib];
    String t(DateTime? d) => timeLabel(d, use24h: s.use24h);
    const violet = Color(0xFFB07CFF);

    Widget cell(IconData icon, String label, String value) => Expanded(
          child: Row(children: [
            Icon(icon, size: 18, color: violet),
            const SizedBox(width: 8),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: TextStyle(color: c.muted, fontSize: 12)),
              Text(value,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, fontFeatures: [FontFeature.tabularFigures()])),
            ]),
          ]),
        );

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: BoxDecoration(
        color: violet.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: violet.withValues(alpha: 0.45)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(hijri.isRamadan ? tr('home_ramadan_day', {'n': hijri.day}) : tr('home_fasting_today'),
            style: const TextStyle(color: violet, fontWeight: FontWeight.w700, letterSpacing: 0.3)),
        const SizedBox(height: 10),
        Row(children: [
          cell(Icons.dark_mode_outlined, tr('home_suhoor_ends'), t(imsak)),
          cell(Icons.wb_twilight_rounded, tr('set_iftar'), t(iftar)),
        ]),
      ]),
    );
  }
}
