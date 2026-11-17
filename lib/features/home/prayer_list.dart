// ignore: deprecated_member_use (moved to package:material_ui; see README, Flutter version)
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/prayer/prayer_calculator.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/haptics.dart';
import '../../core/ui/widgets.dart';
import '../../data/settings.dart';
import '../../state/providers.dart';
import '../../l10n/tr.dart';

class PrayerListCard extends ConsumerWidget {
  const PrayerListCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayScheduleProvider);
    final m = ref.watch(prayerMomentProvider);
    final now = DateTime.now();
    final currentIsToday = today[m.current] != null && !today[m.current]!.isAfter(now);
    return SoftCard(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
      child: Column(children: [
        for (final p in Prayer.values)
          _PrayerRow(
            prayer: p,
            time: today[p],
            active: currentIsToday && p == m.current,
            passed: today[p] != null && today[p]!.isBefore(now) && p != m.current,
          ),
      ]),
    );
  }
}

class _PrayerRow extends ConsumerWidget {
  const _PrayerRow({required this.prayer, required this.time, required this.active, required this.passed});

  final Prayer prayer;
  final DateTime? time;
  final bool active;
  final bool passed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final use24h = ref.watch(settingsProvider.select((s) => s.use24h));
    final mode = ref.watch(settingsProvider.select((s) => s.modes[prayer.index]));
    final c = context.waqt;
    final t = Theme.of(context).textTheme;
    final fg = passed ? c.muted : Theme.of(context).colorScheme.onSurface;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      margin: const EdgeInsets.symmetric(vertical: 2),
      padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 4, 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: active ? c.gold.withValues(alpha: 0.12) : Colors.transparent,
        border: Border.all(color: active ? c.gold.withValues(alpha: 0.5) : Colors.transparent),
      ),
      child: Row(children: [
        Icon(
          prayer == Prayer.sunrise ? Icons.wb_sunny_outlined : _icon(prayer),
          size: 20,
          color: active ? c.gold : c.muted,
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
            Text(prayer.label,
                style: t.titleMedium?.copyWith(color: active ? c.gold : fg, fontWeight: active ? FontWeight.w700 : FontWeight.w600)),
            const SizedBox(width: 8),
            Text(prayer.arabic, style: t.bodySmall?.copyWith(color: c.muted)),
          ]),
        ),
        Text(formatTime(time, use24h: use24h),
            style: t.titleMedium?.copyWith(
              color: active ? c.gold : fg,
              fontFeatures: const [FontFeature.tabularFigures()],
            )),
        if (!use24h)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 4),
            child: Text(amPm(time), style: t.labelSmall?.copyWith(color: c.muted, letterSpacing: 0.4)),
          ),
        IconButton(
          tooltip: tr('list_alert', {'mode': mode.label}),
          visualDensity: VisualDensity.compact,
          icon: AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
            child: Icon(mode.icon, key: ValueKey(mode), size: 20, color: mode == AlertMode.off ? c.muted : c.emerald),
          ),
          onPressed: () {
            final next = mode.next;
            Haptics.light();
            ref.read(settingsProvider.notifier).setPrayerMode(prayer, next);
            showToast(context, '${prayer.label}: ${next.label}', icon: next.icon);
          },
        ),
      ]),
    );
  }

  static IconData _icon(Prayer p) => switch (p) {
        Prayer.fajr => Icons.nights_stay_outlined,
        Prayer.dhuhr => Icons.light_mode_outlined,
        Prayer.asr => Icons.wb_cloudy_outlined,
        Prayer.maghrib => Icons.wb_twilight_outlined,
        Prayer.isha => Icons.bedtime_outlined,
        Prayer.sunrise => Icons.wb_sunny_outlined,
      };
}
