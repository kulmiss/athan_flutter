import 'dart:async';

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use (moved to package:material_ui; see README, Flutter version)
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/prayer/prayer_calculator.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/haptics.dart';
import '../../core/ui/widgets.dart';
import '../../state/providers.dart';
import '../settings/location_sheet.dart';
import '../timetable/timetable_screen.dart';
import '../../l10n/tr.dart';

/// Slim top row: location (tap to change) and the date.
class HomeTopBar extends ConsumerWidget {
  const HomeTopBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final label = ref.watch(settingsProvider.select((s) => s.effectiveLocation.label));
    final hijri = ref.watch(hijriTodayProvider);
    final date = ref.watch(todayProvider);
    final c = context.waqt;
    final title = const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, height: 1.25);
    final sub = TextStyle(color: c.muted, fontSize: 12.5, height: 1.3);
    

    // Two matching columns: each a bold first line and a small second line.
    return Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
      Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            Haptics.tap();
            LocationSheet.show(context);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.place_rounded, size: 17, color: c.gold),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(label.split(',').first, maxLines: 1, overflow: TextOverflow.ellipsis, style: title),
                ),
                Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: c.muted),
              ]),
              Text(tr('date_short_full', {'weekday': weekdayShort(date.weekday), 'day': date.day, 'month': monthShort(date.month), 'year': Tr.digits('${date.year}')}), style: sub),
            ]),
          ),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
          Text(hijri.dayMonth,
              maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.end, style: title.copyWith(color: c.gold)),
          Text(hijri.yearLabel, style: sub),
        ]),
      ),
    ]);
  }
}

/// The one big card: next prayer, live countdown, progress of the current
/// prayer period.
///
/// Performance: a 1 Hz timer feeds a ValueNotifier, so only the countdown
/// text and the progress bar repaint. The card itself rebuilds only at
/// prayer transitions. The timer idles while the tab is hidden.
class NextPrayerCard extends ConsumerStatefulWidget {
  const NextPrayerCard({super.key});

  @override
  ConsumerState<NextPrayerCard> createState() => _NextPrayerCardState();
}

class _NextPrayerCardState extends ConsumerState<NextPrayerCard> {
  final _now = ValueNotifier<DateTime>(DateTime.now());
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
    if (!mounted || _tickerEnabled?.value.enabled == false) return;
    _now.value = DateTime.now();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _now.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = ref.watch(prayerMomentProvider);
    final use24h = ref.watch(settingsProvider.select((s) => s.use24h));
    final c = context.waqt;
    final t = Theme.of(context).textTheme;
    // Same surface as every other card in the app; never changes colour.
    final bg = c.card;
    final border = c.cardBorder;
    final ink = Theme.of(context).colorScheme.onSurface;
    String time(DateTime d) => timeLabel(d, use24h: use24h);
    final prevName = m.current.label;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(m.nextIsTomorrow ? tr('next_prayer_tomorrow') : tr('next_prayer'),
            style: TextStyle(color: c.muted, fontSize: 13)),
        const SizedBox(height: 2),
        Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          Text(m.next.label, style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(width: 10),
          Text(m.next.arabic, style: TextStyle(color: c.gold, fontSize: 17)),
          const Spacer(),
          Text(time(m.nextTime), style: t.titleMedium?.copyWith(color: c.muted)),
        ]),
        const SizedBox(height: 4),
        ValueListenableBuilder<DateTime>(
          valueListenable: _now,
          builder: (_, now, _) {
            final total = m.nextTime.difference(m.previousTime).inSeconds;
            final done = now.difference(m.previousTime).inSeconds;
            final progress = total <= 0 ? 0.0 : (done / total).clamp(0.0, 1.0);
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(
                formatCountdown(m.nextTime.difference(now)),
                style: TextStyle(
                  color: ink,
                  fontSize: 54,
                  fontWeight: FontWeight.w300,
                  height: 1.15,
                  letterSpacing: -0.5,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 5,
                  backgroundColor: border,
                  valueColor: AlwaysStoppedAnimation(c.gold),
                ),
              ),
            ]);
          },
        ),
        const SizedBox(height: 8),
        Row(children: [
          Text('$prevName ${time(m.previousTime)}', style: TextStyle(color: c.muted, fontSize: 12)),
          const Spacer(),
          Text('${m.next.label} ${time(m.nextTime)}', style: TextStyle(color: c.muted, fontSize: 12)),
        ]),
      ]),
    );
  }
}

/// Four round shortcuts: Qibla, Month, Athans, Auto-silent.
class HomeQuickActions extends ConsumerWidget {
  const HomeQuickActions({super.key, required this.onOpenTab, required this.onOpenAthan});
  final ValueChanged<int> onOpenTab;
  final VoidCallback onOpenAthan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final silent = ref.watch(settingsProvider.select((s) => s.silentEnabled));
    final c = context.waqt;

    Widget action(IconData icon, String label, Color tint, VoidCallback onTap, {bool on = false}) => Expanded(
          child: Semantics(
            button: true,
            label: label,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () {
                Haptics.tap();
                onTap();
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: on ? tint.withValues(alpha: 0.2) : c.card,
                      shape: BoxShape.circle,
                      border: Border.all(color: on ? tint.withValues(alpha: 0.7) : c.cardBorder),
                    ),
                    child: Icon(icon, color: tint, size: 23),
                  ),
                  const SizedBox(height: 7),
                  Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                ]),
              ),
            ),
          ),
        );

    return Row(children: [
      action(Icons.explore_rounded, tr('nav_qibla'), c.emerald, () => onOpenTab(1)),
      action(Icons.calendar_month_rounded, tr('home_month'), const Color(0xFF6C8CFF), () => TimetableScreen.open(context)),
      action(Icons.graphic_eq_rounded, tr('home_athans'), c.gold, onOpenAthan),
      action(silent ? Icons.do_not_disturb_on_rounded : Icons.do_not_disturb_off_outlined, tr('home_silent'),
          const Color(0xFFE27D9A), () {
        final next = !silent;
        ref.read(settingsProvider.notifier).update((s) => s.copyWith(silentEnabled: next));
        showToast(context, next ? tr('home_silent_on_toast') : tr('home_silent_off_toast'),
            icon: next ? Icons.do_not_disturb_on_rounded : Icons.notifications_active_rounded);
      }, on: silent),
    ]);
  }
}
