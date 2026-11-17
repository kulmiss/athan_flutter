import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use (moved to package:material_ui; see README, Flutter version)
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/prayer/prayer_calculator.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/haptics.dart';
import '../../core/ui/perf.dart';
import '../../core/ui/widgets.dart';
import '../../state/providers.dart';
import '../settings/location_sheet.dart';
import '../timetable/timetable_screen.dart';
import '../../l10n/tr.dart';

/// Immersive "living sky" header for the home screen.
///
/// - The sky gradient follows the current prayer period (night, Fajr, Duha,
///   Dhuhr, Asr, Maghrib) and cross-fades when it changes.
/// - A sun (day) or crescent moon (night) travels along a dotted arc,
///   positioned by real sunrise/Maghrib times.
/// - Big live countdown to the next prayer, plus a day timeline that fills up.
///
/// Performance: one 1 Hz timer updates two ValueNotifiers; only the countdown
/// text and the sky painter repaint. The header rebuilds only at prayer
/// transitions (prayerMomentProvider).
class SkyHeader extends ConsumerStatefulWidget {
  const SkyHeader({super.key});

  @override
  ConsumerState<SkyHeader> createState() => _SkyHeaderState();
}

class _SkyHeaderState extends ConsumerState<SkyHeader> {
  final _now = ValueNotifier<DateTime>(DateTime.now());

  /// Ticks once a minute; Lite mode repaints the sky and rail from this.
  final _minute = ValueNotifier<DateTime>(DateTime.now());
  Timer? _timer;
  ValueListenable<TickerModeData>? _tickerEnabled;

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
    _tickerEnabled = TickerMode.getValuesNotifier(context);
  }

  void _tick() {
    if (!mounted || _tickerEnabled?.value.enabled == false) return; // hidden tab: stay idle
    final n = DateTime.now();
    _now.value = n;
    if (n.minute != _minute.value.minute) _minute.value = n;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _now.dispose();
    _minute.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = ref.watch(prayerMomentProvider);
    final today = ref.watch(todayScheduleProvider);
    final tomorrow = ref.watch(tomorrowScheduleProvider);
    final hijri = ref.watch(hijriTodayProvider);
    final date = ref.watch(todayProvider);
    final use24h = ref.watch(settingsProvider.select((s) => s.use24h));
    final label = ref.watch(settingsProvider.select((s) => s.effectiveLocation.label));
    final palette = _SkyPalette.of(m.current, m.nextIsTomorrow || m.current == Prayer.isha);
    final topInset = MediaQuery.paddingOf(context).top;
    final t = Theme.of(context).textTheme;
    const white = Colors.white;
    final tabular = const [FontFeature.tabularFigures()];

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeInOut,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: palette.colors,
            stops: const [0, 0.55, 1],
          ),
        ),
        child: Stack(children: [
          const Positioned.fill(child: GeometricPattern(color: Colors.white, opacity: 0.045, cell: 64)),
          // Celestial arc with the moving sun / moon.
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _CelestialPainter(
                  now: Perf.lite ? _minute : _now,
                  sunrise: today[Prayer.sunrise],
                  sunset: today[Prayer.maghrib],
                  nextSunrise: tomorrow[Prayer.sunrise],
                  glow: palette.orb,
                  top: topInset + 64,
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20, topInset + 10, 20, 26),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              // ----------------------------------------------- top bar
              Row(children: [
                _GlassChip(
                  icon: Icons.place_rounded,
                  text: label.split(',').first,
                  onTap: () {
                    Haptics.tap();
                    LocationSheet.show(context);
                  },
                ),
                const Spacer(),
                _GlassChip(icon: Icons.nightlight_round, text: hijri.dayMonth),
              ]),
              const SizedBox(height: 26),
              // ----------------------------------------------- greeting
              Text(
                '${_greeting(m.current)} · ${fullDate(date)}',
                textAlign: TextAlign.center,
                style: t.bodyMedium?.copyWith(color: white.withValues(alpha: 0.78), letterSpacing: 0.2),
              ),
              const SizedBox(height: 60),
              // ----------------------------------------------- countdown
              Text(
                [m.nextIsTomorrow ? tr('hero_next_tomorrow', {'prayer': m.next.label}) : m.next.label, m.next.arabic].where((e) => e.isNotEmpty).join('  ·  ').toUpperCase(),
                textAlign: TextAlign.center,
                style: t.labelLarge?.copyWith(color: palette.accent, letterSpacing: 2, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              ValueListenableBuilder<DateTime>(
                valueListenable: _now,
                builder: (_, now, _) => Text(
                  formatCountdown(m.nextTime.difference(now)),
                  textAlign: TextAlign.center,
                  style: t.displayLarge?.copyWith(
                    color: white,
                    fontWeight: FontWeight.w200,
                    fontSize: 64,
                    height: 1,
                    letterSpacing: -1,
                    fontFeatures: tabular,
                    shadows: Perf.lite ? null : [Shadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 18)],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '${tr('hero_at', {'time': timeLabel(m.nextTime, use24h: use24h)})}  ·  ${m.current == Prayer.sunrise ? tr('hero_duha') : tr('hero_now', {'prayer': m.current.label})}',
                textAlign: TextAlign.center,
                style: t.bodyMedium?.copyWith(color: white.withValues(alpha: 0.8)),
              ),
              const SizedBox(height: 26),
              // ----------------------------------------------- day timeline
              _DayTimeline(today: today, moment: m, now: Perf.lite ? _minute : _now, accent: palette.accent, use24h: use24h),
            ]),
          ),
        ]),
      ),
    );
  }

  static String _greeting(Prayer current) => switch (current) {
        Prayer.fajr => tr('greet_dawn'),
        Prayer.sunrise || Prayer.dhuhr => tr('onb_salam'),
        Prayer.asr => tr('greet_afternoon'),
        Prayer.maghrib => tr('greet_evening'),
        Prayer.isha => tr('greet_night'),
      };
}

/// Sky colours per prayer period (top, middle, horizon) + orb + accent.
class _SkyPalette {
  const _SkyPalette(this.colors, this.orb, this.accent);
  final List<Color> colors;
  final Color orb;
  final Color accent;

  static _SkyPalette of(Prayer current, bool night) {
    if (night) {
      return const _SkyPalette([Color(0xFF060A18), Color(0xFF0E1834), Color(0xFF1B2B4F)], Color(0xFFE8E4C9), Color(0xFFE6BA5E));
    }
    return switch (current) {
      Prayer.fajr =>
        const _SkyPalette([Color(0xFF12163A), Color(0xFF3A2A66), Color(0xFFB4657F)], Color(0xFFF6D8A8), Color(0xFFF3C77A)),
      Prayer.sunrise =>
        const _SkyPalette([Color(0xFF1C4673), Color(0xFF3A7DB0), Color(0xFFE9B97F)], Color(0xFFFFE3A3), Color(0xFFFFE3A3)),
      Prayer.dhuhr =>
        const _SkyPalette([Color(0xFF0D3E6B), Color(0xFF1B6EA6), Color(0xFF5FAED6)], Color(0xFFFFF1C2), Color(0xFFFFE08A)),
      Prayer.asr =>
        const _SkyPalette([Color(0xFF173A5E), Color(0xFF8C6A45), Color(0xFFE0A35E)], Color(0xFFFFD18A), Color(0xFFFFD18A)),
      Prayer.maghrib =>
        const _SkyPalette([Color(0xFF231642), Color(0xFF7D3460), Color(0xFFEB7D45)], Color(0xFFFFB27A), Color(0xFFFFC38F)),
      Prayer.isha =>
        const _SkyPalette([Color(0xFF060A18), Color(0xFF0E1834), Color(0xFF1B2B4F)], Color(0xFFE8E4C9), Color(0xFFE6BA5E)),
    };
  }
}

class _GlassChip extends StatelessWidget {
  const _GlassChip({required this.icon, required this.text, this.onTap});
  final IconData icon;
  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white.withValues(alpha: 0.12),
        shape: StadiumBorder(side: BorderSide(color: Colors.white.withValues(alpha: 0.18))),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 16, color: Colors.white),
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 150),
                child: Text(text,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13)),
              ),
              if (onTap != null) ...[
                const SizedBox(width: 2),
                const Icon(Icons.expand_more_rounded, size: 16, color: Colors.white70),
              ],
            ]),
          ),
        ),
      );
}

/// Six stations across the day; the rail fills up to "now".
class _DayTimeline extends StatelessWidget {
  const _DayTimeline({required this.today, required this.moment, required this.now, required this.accent, required this.use24h});
  final DaySchedule today;
  final PrayerMoment moment;
  final ValueNotifier<DateTime> now;
  final Color accent;
  final bool use24h;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 14, 10, 12),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Column(children: [
        SizedBox(
          height: 18,
          child: RepaintBoundary(
            child: CustomPaint(
              size: const Size(double.infinity, 18),
              painter: _RailPainter(now: now, today: today, next: moment.nextIsTomorrow ? null : moment.next, accent: accent),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(children: [
          for (final p in Prayer.values)
            Expanded(
              child: Column(children: [
                Text(
                  p.label,
                  maxLines: 1,
                  style: TextStyle(
                    color: p == moment.next && !moment.nextIsTomorrow ? accent : Colors.white.withValues(alpha: 0.75),
                    fontSize: 11.5,
                    fontWeight: p == moment.next ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  formatTime(today[p], use24h: use24h),
                  maxLines: 1,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ]),
            ),
        ]),
      ]),
    );
  }
}

class _RailPainter extends CustomPainter {
  _RailPainter({required this.now, required this.today, required this.next, required this.accent}) : super(repaint: now);
  final ValueNotifier<DateTime> now;
  final DaySchedule today;
  final Prayer? next;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final n = Prayer.values.length;
    final step = size.width / n;
    final y = size.height / 2;
    double xOf(int i) => step * (i + 0.5);

    // Fraction of the rail covered: between station i and i+1 by time.
    final t = now.value;
    var fill = 0.0;
    for (var i = 0; i < n; i++) {
      final a = today.times[i];
      if (a == null || t.isBefore(a)) break;
      final b = i + 1 < n ? today.times[i + 1] : null;
      if (b == null) {
        fill = xOf(i);
        break;
      }
      final span = b.difference(a).inSeconds;
      final f = span <= 0 ? 1.0 : (t.difference(a).inSeconds / span).clamp(0.0, 1.0);
      fill = xOf(i) + (xOf(i + 1) - xOf(i)) * f;
    }

    final base = Paint()
      ..color = Colors.white.withValues(alpha: 0.18)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(xOf(0), y), Offset(xOf(n - 1), y), base);
    if (fill > 0) {
      canvas.drawLine(Offset(xOf(0), y), Offset(fill, y), Paint()
        ..shader = LinearGradient(colors: [accent.withValues(alpha: 0.4), accent])
            .createShader(Rect.fromLTWH(xOf(0), 0, math.max(1, fill - xOf(0)), size.height))
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round);
    }
    for (var i = 0; i < n; i++) {
      final c = Offset(xOf(i), y);
      final passed = fill >= xOf(i) - 0.5 && fill > 0;
      final isNext = next != null && next!.index == i;
      if (isNext) {
        canvas.drawCircle(c, 9, Paint()..color = accent.withValues(alpha: 0.25));
      }
      canvas.drawCircle(c, isNext ? 5.5 : 4.5, Paint()..color = passed ? accent : (isNext ? Colors.white : Colors.white38));
    }
    // "Now" marker.
    if (fill > 0) {
      canvas.drawCircle(Offset(fill, y), 7, Paint()..color = Colors.white.withValues(alpha: 0.25));
      canvas.drawCircle(Offset(fill, y), 4, Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(_RailPainter old) => old.today != today || old.next != next || old.accent != accent;
}

/// Dotted sky arc with the sun by day and a crescent moon by night.
class _CelestialPainter extends CustomPainter {
  _CelestialPainter({
    required this.now,
    required this.sunrise,
    required this.sunset,
    required this.nextSunrise,
    required this.glow,
    required this.top,
  }) : super(repaint: now);

  final ValueNotifier<DateTime> now;
  final DateTime? sunrise;
  final DateTime? sunset;
  final DateTime? nextSunrise;
  final Color glow;
  final double top;

  @override
  void paint(Canvas canvas, Size size) {
    final t = now.value;
    final rise = sunrise, set = sunset;
    if (rise == null || set == null) return;

    final day = !t.isBefore(rise) && t.isBefore(set);
    double progress;
    if (day) {
      progress = t.difference(rise).inSeconds / math.max(1, set.difference(rise).inSeconds);
    } else {
      final start = t.isBefore(rise) ? set.subtract(const Duration(days: 1)) : set;
      final end = t.isBefore(rise) ? rise : (nextSunrise ?? rise.add(const Duration(days: 1)));
      progress = t.difference(start).inSeconds / math.max(1, end.difference(start).inSeconds);
    }
    progress = progress.clamp(0.0, 1.0);

    // Arc: a wide ellipse across the upper header.
    final rect = Rect.fromLTRB(-size.width * 0.1, top, size.width * 1.1, top + size.height * 0.9);
    final dot = Paint()..color = Colors.white.withValues(alpha: 0.22);
    for (var i = 0; i <= 48; i++) {
      final a = math.pi + math.pi * i / 48;
      final p = Offset(rect.center.dx + rect.width / 2 * math.cos(a), rect.center.dy + rect.height / 2 * math.sin(a));
      canvas.drawCircle(p, 1.3, dot);
    }

    final a = math.pi + math.pi * progress;
    final orb = Offset(rect.center.dx + rect.width / 2 * math.cos(a), rect.center.dy + rect.height / 2 * math.sin(a));
    canvas.drawCircle(orb, 46, Paint()
      ..shader = RadialGradient(colors: [glow.withValues(alpha: 0.45), glow.withValues(alpha: 0)])
          .createShader(Rect.fromCircle(center: orb, radius: 46)));
    if (day) {
      canvas.drawCircle(orb, 13, Paint()..color = glow);
    } else {
      // Crescent: full disc minus an offset disc.
      final moon = Path()..addOval(Rect.fromCircle(center: orb, radius: 12));
      final cut = Path()..addOval(Rect.fromCircle(center: orb + const Offset(5.5, -3.5), radius: 10.5));
      canvas.drawPath(Path.combine(PathOperation.difference, moon, cut), Paint()..color = glow);
    }
  }

  @override
  bool shouldRepaint(_CelestialPainter old) =>
      old.sunrise != sunrise || old.sunset != sunset || old.glow != glow || old.top != top;
}

/// Shortcut tiles under the sky: Qibla, Month, Athan sounds, Auto-silent.
class QuickActions extends ConsumerWidget {
  const QuickActions({super.key, required this.onOpenTab, required this.onOpenAthan});
  final ValueChanged<int> onOpenTab;
  final VoidCallback onOpenAthan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final silent = ref.watch(settingsProvider.select((s) => s.silentEnabled));
    final c = context.waqt;
    Widget tile(IconData icon, String label, Color tint, VoidCallback onTap, {bool on = false}) => Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Material(
              color: on ? tint.withValues(alpha: 0.16) : c.card,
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
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Column(children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(color: tint.withValues(alpha: 0.15), shape: BoxShape.circle),
                      child: Icon(icon, color: tint, size: 21),
                    ),
                    const SizedBox(height: 8),
                    Text(label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  ]),
                ),
              ),
            ),
          ),
        );

    return Row(children: [
      tile(Icons.explore_rounded, tr('nav_qibla'), c.emerald, () => onOpenTab(1)),
      tile(Icons.calendar_month_rounded, tr('home_month'), const Color(0xFF6C8CFF), () => TimetableScreen.open(context)),
      tile(Icons.graphic_eq_rounded, tr('home_athans'), c.gold, onOpenAthan),
      tile(silent ? Icons.do_not_disturb_on_rounded : Icons.do_not_disturb_off_outlined, tr('home_auto_silent'),
          const Color(0xFFE27D9A), () {
        final next = !silent;
        ref.read(settingsProvider.notifier).update((s) => s.copyWith(silentEnabled: next));
        showToast(context, next ? tr('home_silent_on_toast') : tr('home_silent_off_toast'),
            icon: next ? Icons.do_not_disturb_on_rounded : Icons.notifications_active_rounded);
      }, on: silent),
    ]);
  }
}
