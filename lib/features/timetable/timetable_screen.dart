// ignore: deprecated_member_use (moved to package:material_ui; see README, Flutter version)
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/prayer/hijri.dart';
import '../../core/prayer/prayer_calculator.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/haptics.dart';
import '../../core/ui/widgets.dart';
import '../../state/providers.dart';
import '../../l10n/tr.dart';

/// Offline monthly timetable, read from the precomputed month cache.
class TimetableScreen extends ConsumerStatefulWidget {
  const TimetableScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const TimetableScreen()));

  @override
  ConsumerState<TimetableScreen> createState() => _TimetableScreenState();
}

class _TimetableScreenState extends ConsumerState<TimetableScreen> {
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  void _shift(int by) {
    Haptics.tap();
    setState(() => _month = DateTime(_month.year, _month.month + by));
  }

  @override
  Widget build(BuildContext context) {
    final days = ref.watch(monthScheduleProvider((_month.year, _month.month)));
    final today = ref.watch(todayProvider);
    final use24h = ref.watch(settingsProvider.select((s) => s.use24h));
    final hijriAdjust = ref.watch(settingsProvider.select((s) => s.hijriAdjust));
    final c = context.waqt;
    final t = Theme.of(context).textTheme;
    final mono = t.bodyMedium?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

    return Scaffold(
      appBar: AppBar(title: Text(tr('set_timetable'))),
      body: SafeArea(
      top: false,
      child: Column(children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(24, 4, 12, 8),
          child: Row(children: [
            Expanded(child: Text(tr('date_month_year', {'month': monthName(_month.month), 'year': Tr.digits('${_month.year}')}), style: t.titleLarge?.copyWith(fontWeight: FontWeight.w700))),
            _RoundButton(icon: Icons.chevron_left_rounded, tooltip: tr('tt_prev'), onTap: () => _shift(-1)),
            const SizedBox(width: 8),
            _RoundButton(icon: Icons.chevron_right_rounded, tooltip: tr('tt_next'), onTap: () => _shift(1)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Row(children: [
            const SizedBox(width: 44),
            for (final p in Prayer.values)
              Expanded(
                child: Text(p == Prayer.sunrise ? tr('tt_rise') : p.label,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: c.muted, fontSize: 12, fontWeight: FontWeight.w700)),
              ),
          ]),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: Container(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: c.cardBorder),
            ),
            child: ListView.builder(
            padding: const EdgeInsets.symmetric(vertical: 4),
            itemCount: days.length,
            // Rows are at least 52 tall and grow with bigger phone text (a fixed
            // 52 cut the day numbers at 2x). 31 rows: no cost.
            itemBuilder: (context, i) {
              final d = days[i];
              final isToday = d.date == today;
              final hijri = HijriDate.fromGregorian(d.date, adjustDays: hijriAdjust);
              return Container(
                constraints: const BoxConstraints(minHeight: 52),
                margin: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                  color: isToday ? c.gold.withValues(alpha: 0.12) : Colors.transparent,
                  borderRadius: isToday ? BorderRadius.circular(14) : null,
                  border: isToday
                      ? Border.all(color: c.gold.withValues(alpha: 0.5))
                      : Border(bottom: BorderSide(color: i == days.length - 1 ? Colors.transparent : c.cardBorder.withValues(alpha: 0.6))),
                ),
                child: Row(children: [
                  SizedBox(
                    width: 44,
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text(Tr.digits('${d.date.day}'), style: t.titleSmall?.copyWith(color: isToday ? c.gold : null)),
                      Text(Tr.digits('${hijri.day}'), style: t.labelSmall?.copyWith(color: c.muted, letterSpacing: 0)),
                    ]),
                  ),
                  for (final p in Prayer.values)
                    Expanded(
                      // One line, always: with big text a time shrinks a little to fit
                      // its column instead of breaking into "11:" and "49".
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(formatTime(d[p], use24h: use24h),
                            maxLines: 1,
                            textAlign: TextAlign.center,
                            style: mono?.copyWith(color: p == Prayer.sunrise ? c.muted : null)),
                      ),
                    ),
                ]),
              );
            },
          ),
          ),
        ),
      ]),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.tooltip, required this.onTap});
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: c.card,
        shape: CircleBorder(side: BorderSide(color: c.cardBorder)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(width: 40, height: 40, child: Icon(icon)),
        ),
      ),
    );
  }
}
