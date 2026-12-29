// ignore: deprecated_member_use (moved to package:material_ui; see README, Flutter version)
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/prayer/qibla.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/haptics.dart';
import '../../core/ui/perf.dart';
import '../../core/ui/widgets.dart';
import '../../data/location_service.dart';
import '../../platform/native_bridge.dart';
import '../../platform/store.dart';
import '../../platform/telemetry.dart';
import '../../state/providers.dart';
import '../home/home_screen.dart';
import '../qibla/qibla_screen.dart';
import '../settings/settings_screen.dart';
import '../../l10n/tr.dart';

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> with WidgetsBindingObserver {
  int _index = 0;

  /// Tabs are built lazily on first visit, then kept alive in the
  /// IndexedStack: instant switches with zero rebuild jank.
  final _visited = <int>{0};

  /// True once the first-start work (location, settings sync) is done.
  bool _bootstrapped = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrap());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden || state == AppLifecycleState.paused || state == AppLifecycleState.detached) {
      // Leaving the app: send a setting change that is still being batched.
      ref.read(settingsProvider.notifier).flushPendingSync();
    }
    if (state == AppLifecycleState.resumed) {
      ref.read(todayProvider.notifier).refresh();
      ref.invalidate(prayerMomentProvider);
      ref.invalidate(reliabilityProvider);
      _adoptNativeLocationChange();
      Telemetry.retryIfPending(ref.read(settingsProvider), ref.read(settingsBoxProvider));
      // Phones keep apps alive for days: check for an update here too, not only at a
      // cold start (at most every 12 hours; a finished download or a critical update
      // that was left with Home is handled every time).
      if (_bootstrapped) Store.checkForUpdate(ref.read(settingsBoxProvider), onDownloaded: _offerRestart);
    }
  }

  /// Everything non-critical, after the first frame is on screen.
  Future<void> _bootstrap() async {
    final s = ref.read(settingsProvider);
    ref.read(scheduleRepoProvider).warm(s, DateTime.now());
    await _adoptNativeLocationChange(); // first, so we don't overwrite a travel update
    if (!mounted) return; // re-read after every await: the screen may be gone
    await ref.read(settingsProvider.notifier).syncNative();
    if (!mounted) return;
    final now = ref.read(settingsProvider); // may have changed via travel update
    if (now.location == null) {
      // No surprise prompt on launch. If permission already exists, locate
      // silently; otherwise the home "Set your location" card asks when tapped.
      if (await LocationService.hasPermission()) {
        final r = await LocationService.locate();
        if (r.location != null && mounted) ref.read(settingsProvider.notifier).setLocation(r.location!);
      }
    } else if (now.autoLocation) {
      await _refreshLocationQuietly();
    }
    if (!mounted) return;
    _storeChecks();
    _firebase();
  }

  /// Crash reports, usage statistics and announcements (platform/telemetry.dart).
  void _firebase() {
    Telemetry.onForegroundMessage = (title, body) {
      if (!mounted || (title.isEmpty && body.isEmpty)) return;
      showToast(context, title.isEmpty ? body : (body.isEmpty ? title : '$title\n$body'), icon: Icons.campaign_rounded);
    };
    Telemetry.onUpdateMessage = Store.openStorePage;
    Telemetry.init(ref.read(settingsProvider), ref.read(settingsBoxProvider)).then((_) => Telemetry.screen(_tabNames[_index]));
  }

  static const _tabNames = ['home', 'qibla', 'settings'];

  /// Google Play in-app update and rating window (see platform/store.dart).
  void _storeChecks() {
    final box = ref.read(settingsBoxProvider);
    _bootstrapped = true;
    if (!Store.enabled) return;
    Store.recordUse(box);
    Store.checkForUpdate(box, onDownloaded: _offerRestart);
    // Ask for a rating only after the person has looked at Home for a
    // moment, never in the middle of changing a setting.
    Future.delayed(const Duration(seconds: 8), () async {
      if (!mounted || _index != 0) return;
      final health = await ref.read(reliabilityProvider.future).catchError((_) => ReliabilityStatus.unknown);
      if (!mounted || _index != 0) return;
      // Never close to an Athan, and never while a recording is playing.
      final m = ref.read(prayerMomentProvider);
      final playing = ref.read(playerStateProvider).value?.playing ?? false;
      final near = playing || ReviewPolicy.isNearAthan(DateTime.now(), m.previousTime, m.nextTime);
      await Store.maybeAskForReview(box, appHealthy: health.criticalIssues == 0, nearAthan: near);
    });
  }

  void _offerRestart() {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        duration: const Duration(days: 1),
        content: Row(children: [
          const Icon(Icons.system_update_rounded, color: Colors.white, size: 20),
          const SizedBox(width: 12),
          Expanded(child: Text(tr('upd_ready'))),
        ]),
        action: SnackBarAction(label: tr('upd_restart'), onPressed: Store.completeUpdate),
      ));
  }

  Future<void> _adoptNativeLocationChange() async {
    final moved = await NativeBridge.consumeLocationUpdate();
    if (moved == null || !mounted) return;
    ref.read(settingsProvider.notifier).setLocation(LocationService.labelled(moved.$1, moved.$2));
    showToast(context, tr('shell_travel'), icon: Icons.flight_land_rounded);
  }

  /// Silent GPS refresh (OS cache first). Only applies meaningful moves.
  Future<void> _refreshLocationQuietly() async {
    final r = await LocationService.locate();
    final loc = r.location;
    final current = ref.read(settingsProvider).location;
    if (loc == null || current == null || !mounted) return;
    final km = Qibla.haversineKm(current.lat, current.lng, loc.lat, loc.lng);
    if (km >= 5) {
      ref.read(settingsProvider.notifier).setLocation(loc);
      if (km >= 25) showToast(context, tr('shell_location_updated', {'place': loc.label}), icon: Icons.my_location_rounded);
    }
  }

  void _select(int i) {
    if (i == _index) return;
    Haptics.tap();
    setState(() {
      _index = i;
      _visited.add(i);
    });
    Telemetry.screen(_tabNames[i]);
  }

  @override
  Widget build(BuildContext context) {
    Widget tab(int i, Widget Function() build) => _visited.contains(i) ? build() : const SizedBox.shrink();
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          tab(0, () => HomeScreen(onOpenTab: _select)),
          tab(1, () => QiblaScreen(active: _index == 1)),
          tab(2, () => const SettingsScreen()),
        ],
      ),
      // The bar sits on its own raised surface (card colour, rounded top,
      // hairline border and a soft upward shadow) so it never blends into
      // the page behind it, in light or dark.
      bottomNavigationBar: _NavSurface(
        child: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _select,
        labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        elevation: 0,
        height: 66,
        indicatorColor: context.waqt.gold.withValues(alpha: 0.20),
        destinations: [
          NavigationDestination(icon: const Icon(Icons.wb_twilight_outlined), selectedIcon: Icon(Icons.wb_twilight_rounded, color: context.waqt.gold), label: tr('nav_today')),
          NavigationDestination(icon: const Icon(Icons.explore_outlined), selectedIcon: Icon(Icons.explore_rounded, color: context.waqt.gold), label: tr('nav_qibla')),
          NavigationDestination(icon: const Icon(Icons.tune_outlined), selectedIcon: Icon(Icons.tune_rounded, color: context.waqt.gold), label: tr('nav_settings')),
        ],
        ),
      ),
    );
  }
}

/// Raised surface for the bottom bar.
class _NavSurface extends StatelessWidget {
  const _NavSurface({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: dark ? Color.lerp(c.card, Colors.white, 0.04) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: c.cardBorder, width: 1)),
        boxShadow: Perf.lite
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: dark ? 0.45 : 0.10),
                  blurRadius: 18,
                  offset: const Offset(0, -4),
                ),
              ],
      ),
      child: ClipRRect(borderRadius: const BorderRadius.vertical(top: Radius.circular(24)), child: child),
    );
  }
}
