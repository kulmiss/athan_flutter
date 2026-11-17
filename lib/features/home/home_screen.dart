// ignore: deprecated_member_use (moved to package:material_ui; see README, Flutter version)
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/ui/widgets.dart';
import '../../state/providers.dart';
import '../settings/location_sheet.dart';
import '../settings/reliability.dart';
import '../radio/radio_card.dart';
import 'daily_card.dart';
import 'next_card.dart';
import 'home_v3.dart';
import '../../l10n/tr.dart';

/// Home v3 (a mix of three ideas): location bar, the sun on the day's arc
/// with a large countdown, today's prayers in one clean card, setup nudges when needed, 2x2 live shortcut tiles, 24/7 Quran Radio, and the daily
/// Ayah/Dua. The previous design is saved in backup/home_ui_2026-11-08/.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key, required this.onOpenTab});
  final ValueChanged<int> onOpenTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasLocation = ref.watch(settingsProvider.select((s) => s.location != null));
    final dark = Theme.of(context).brightness == Brightness.dark;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
          .copyWith(statusBarColor: Colors.transparent),
      child: SafeArea(
        bottom: false,
        child: ListView(
          physics: const ClampingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
          children: [
            const HomeTopBar(),
            const SizedBox(height: 4),
            const SunHero(),
            const SizedBox(height: 18),
            const RamadanStrip(),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 0),
              child: PrayerCards(),
            ),
            const SizedBox(height: 8),
            hasLocation ? const ReliabilityBanner() : const _LocationPrompt(),
            const SizedBox(height: 8),
            ShortcutTiles(onOpenTab: onOpenTab),
            const SizedBox(height: 16),
            const RadioCard(),
            const DailyCards(),
          ],
        ),
      ),
    );
  }
}

class _LocationPrompt extends StatelessWidget {
  const _LocationPrompt();

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    return SoftCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.my_location_rounded, color: c.emerald),
          const SizedBox(width: 12),
          Text(tr('set_location_set'), style: Theme.of(context).textTheme.titleMedium),
        ]),
        const SizedBox(height: 8),
        Text(
          tr('home_makkah_hint'),
          style: TextStyle(color: c.muted),
        ),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(
            child: FilledButton.icon(
              onPressed: () => LocationSheet.useGps(context),
              icon: const Icon(Icons.gps_fixed_rounded, size: 18),
              label: Text(tr('home_use_location')),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: OutlinedButton(
              onPressed: () => LocationSheet.show(context),
              child: Text(tr('onb_choose_city')),
            ),
          ),
        ]),
      ]),
    );
  }
}
