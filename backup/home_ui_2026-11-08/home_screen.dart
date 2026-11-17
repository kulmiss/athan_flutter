import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/ui/widgets.dart';
import '../../state/providers.dart';
import '../settings/athan_screen.dart';
import '../settings/location_sheet.dart';
import '../settings/reliability.dart';
import 'daily_card.dart';
import 'next_card.dart';
import 'prayer_views.dart';

/// Home, kept calm: a slim top bar, one countdown card, four round
/// shortcuts, setup nudges when needed, today's prayers (4 swipeable
/// designs) and the daily Ayah/Dua.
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
            const SizedBox(height: 12),
            const NextPrayerCard(),
            const SizedBox(height: 18),
            HomeQuickActions(
              onOpenTab: onOpenTab,
              onOpenAthan: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AthanScreen())),
            ),
            const SizedBox(height: 10),
            hasLocation ? const ReliabilityBanner() : const _LocationPrompt(),
            const PrayerViewsCarousel(),
            const SizedBox(height: 18),
            const DailyCard(),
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
          Text('Set your location', style: Theme.of(context).textTheme.titleMedium),
        ]),
        const SizedBox(height: 8),
        Text(
          'Times shown are for Makkah until you choose a location. Athan works fully offline once set.',
          style: TextStyle(color: c.muted),
        ),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(
            child: FilledButton.icon(
              onPressed: () => LocationSheet.useGps(context),
              icon: const Icon(Icons.gps_fixed_rounded, size: 18),
              label: const Text('Use my location'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: OutlinedButton(
              onPressed: () => LocationSheet.show(context),
              child: const Text('Choose city'),
            ),
          ),
        ]),
      ]),
    );
  }
}
