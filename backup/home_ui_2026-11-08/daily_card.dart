import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/ui/haptics.dart';
import '../../core/ui/widgets.dart';
import '../../data/daily_content.dart';
import '../../state/providers.dart';

/// Daily Ayah & Dua from the offline database. Same selection as the widget.
class DailyCard extends ConsumerStatefulWidget {
  const DailyCard({super.key});

  @override
  ConsumerState<DailyCard> createState() => _DailyCardState();
}

class _DailyCardState extends ConsumerState<DailyCard> {
  bool _showDua = false;

  @override
  Widget build(BuildContext context) {
    final content = ref.watch(dailyContentProvider);
    final today = ref.watch(todayProvider);
    final c = context.waqt;
    return SoftCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: Text(
                _showDua ? 'DUA OF THE DAY' : 'AYAH OF THE DAY',
                key: ValueKey(_showDua),
                style: TextStyle(color: c.muted, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.1),
              ),
            ),
          ),
          _Toggle(
            showDua: _showDua,
            onChanged: (v) {
              Haptics.tap();
              setState(() => _showDua = v);
            },
          ),
        ]),
        const SizedBox(height: 16),
        switch (content) {
          AsyncData(:final value) => AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: _Entry(
                key: ValueKey(_showDua),
                entry: _showDua ? value.duaFor(today) : value.ayahFor(today),
              ),
            ),
          AsyncError() => Text('Daily content unavailable', style: TextStyle(color: c.muted)),
          _ => const SizedBox(height: 120),
        },
      ]),
    );
  }
}

class _Entry extends StatelessWidget {
  const _Entry({super.key, required this.entry});
  final ContentEntry entry;

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    final t = Theme.of(context).textTheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Directionality(
        textDirection: TextDirection.rtl,
        child: Text(
          entry.arabic,
          textAlign: TextAlign.right,
          style: t.headlineSmall?.copyWith(height: 1.9, fontWeight: FontWeight.w500),
        ),
      ),
      const SizedBox(height: 12),
      Text(entry.meaning, style: t.bodyLarge?.copyWith(height: 1.5)),
      const SizedBox(height: 8),
      Text(entry.reference, style: t.bodySmall?.copyWith(color: c.gold, fontWeight: FontWeight.w600)),
    ]);
  }
}

/// Small "Ayah | Dua" text toggle.
class _Toggle extends StatelessWidget {
  const _Toggle({required this.showDua, required this.onChanged});
  final bool showDua;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    Widget item(String label, bool value) {
      final sel = value == showDua;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: sel ? c.gold.withValues(alpha: 0.18) : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(label,
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: sel ? c.gold : c.muted)),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.cardBorder),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [item('Ayah', false), item('Dua', true)]),
    );
  }
}
