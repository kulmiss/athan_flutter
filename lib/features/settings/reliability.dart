import 'dart:async';

// ignore: deprecated_member_use (moved to package:material_ui; see README, Flutter version)
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/ui/haptics.dart';
import '../../core/ui/widgets.dart';
import '../../data/settings.dart';
import '../../platform/native_bridge.dart';
import '../../state/providers.dart';
import '../../l10n/tr.dart';

Future<void> showReliabilitySheet(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 28),
        child: ReliabilityChecklist(showIntro: true),
      ),
    );

/// Everything on the Reliability page that is not on: the 3 Android
/// permissions, Do Not Disturb access (only when full silence is used),
/// "Maximum reliability" and "Keep the Athan running". Shown on the Settings
/// top-card shield and the Reliability row. The home banner and the rating
/// prompt still use [ReliabilityStatus.criticalIssues] (what can actually stop
/// the Athan), so new users are not warned about an optional switch on home.
int reliabilityPageIssues(ReliabilityStatus s, AppSettings a) =>
    s.criticalIssues +
    (a.silentEnabled && a.silentFull && !s.dndAccess ? 1 : 0) +
    (a.alarmClockMode ? 0 : 1) +
    (a.keepAlive ? 0 : 1);

/// Compact home-screen nudge, only when something can delay the Athan.
class ReliabilityBanner extends ConsumerWidget {
  const ReliabilityBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(reliabilityProvider).value;
    if (status == null || status.criticalIssues == 0) return const SizedBox.shrink();
    final c = context.waqt;
    return SoftCard(
      onTap: () => showReliabilitySheet(context),
      padding: const EdgeInsets.all(16),
      child: Row(children: [
        _Lead(icon: Icons.shield_moon_outlined, color: c.gold),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('rel_make_reliable'), style: Theme.of(context).textTheme.titleMedium),
            Text(
              tr('rel_issues', {'n': status.criticalIssues}),
              style: TextStyle(color: c.muted),
            ),
          ]),
        ),
        Icon(Icons.chevron_right_rounded, color: c.muted),
      ]),
    );
  }
}

/// Everything that affects on-time Athan, with one-tap fixes that open a
/// standard Android screen (no fragile vendor deep links), a switch for the
/// most robust alarm mode, and a real end-to-end test.
class ReliabilityChecklist extends ConsumerStatefulWidget {
  const ReliabilityChecklist({super.key, this.showIntro = false});
  final bool showIntro;

  @override
  ConsumerState<ReliabilityChecklist> createState() => _ReliabilityChecklistState();
}

class _ReliabilityChecklistState extends ConsumerState<ReliabilityChecklist> {
  DateTime? _testAt;
  Timer? _testTimer;

  /// Re-check every time the user comes back from a system settings screen,
  /// so ticks turn green as soon as they return.
  late final AppLifecycleListener _life = AppLifecycleListener(
    onResume: () {
      if (mounted) ref.invalidate(reliabilityProvider);
    },
  );

  @override
  void initState() {
    super.initState();
    _life; // start listening
  }

  @override
  void dispose() {
    _life.dispose();
    _testTimer?.cancel();
    super.dispose();
  }

  Future<void> _fix(Future<void> Function() action) async {
    Haptics.tap();
    await action();
    // Re-check when the user comes back from the system screen.
    Future.delayed(const Duration(milliseconds: 600), () {
      if (mounted) ref.invalidate(reliabilityProvider);
    });
  }

  Future<void> _runTest() async {
    Haptics.tap();
    final at = await NativeBridge.scheduleTestAthan(seconds: 10);
    if (!mounted || at == 0) return;
    setState(() => _testAt = DateTime.fromMillisecondsSinceEpoch(at));
    _testTimer?.cancel();
    _testTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      if (DateTime.now().isAfter(_testAt!.add(const Duration(seconds: 30)))) {
        t.cancel();
        setState(() => _testAt = null);
      } else {
        setState(() {});
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(reliabilityProvider).value ?? ReliabilityStatus.unknown;
    final settings = ref.watch(settingsProvider);
    final silentFull = settings.silentEnabled && settings.silentFull;
    final c = context.waqt;
    final t = Theme.of(context).textTheme;

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (widget.showIntro) ...[
        Text(tr('rel_title'), style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Text(
          tr('rel_intro'),
          style: TextStyle(color: c.muted, height: 1.4),
        ),
        const SizedBox(height: 16),
      ],
      _Item(
        ok: s.notifications,
        title: tr('rel_notif'),
        body: tr('rel_notif_body'),
        onFix: () => _fix(() async {
          final granted = await NativeBridge.requestNotifications();
          if (!granted) await NativeBridge.openNotificationSettings();
        }),
      ),
      _Item(
        ok: s.exactAlarm,
        title: tr('rel_alarms'),
        body: tr('rel_alarms_body'),
        onFix: () => _fix(NativeBridge.openExactAlarmSettings),
      ),
      _Item(
        ok: s.batteryUnrestricted,
        title: tr('rel_battery'),
        body: tr('rel_battery_body'),
        onFix: () => _fix(NativeBridge.requestBatteryExemption),
      ),
      if (silentFull)
        _Item(
          ok: s.dndAccess,
          title: tr('rel_dnd'),
          body: tr('rel_dnd_body'),
          onFix: () => _fix(NativeBridge.openDndAccess),
        ),
      // Keep Athan running: persistent native service + quiet notification.
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _Lead(icon: settings.keepAlive ? Icons.check_rounded : Icons.shield_moon_outlined,
              color: settings.keepAlive ? c.emerald : c.gold),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr('rel_keep'), style: t.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(
                tr('rel_keep_body'),
                style: TextStyle(color: c.muted, fontSize: 13, height: 1.35),
              ),
            ]),
          ),
          Switch(
            value: settings.keepAlive,
            onChanged: (v) {
              Haptics.tap();
              ref.read(settingsProvider.notifier).update((x) => x.copyWith(keepAlive: v));
              showToast(context, v ? tr('rel_keep_on') : tr('rel_keep_off'));
            },
          ),
        ]),
      ),
      // Maximum reliability: alarm-clock scheduling survives most OEM battery
      // managers because the system treats it like the clock app's alarm.
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _Lead(icon: settings.alarmClockMode ? Icons.check_rounded : Icons.alarm_on_rounded,
              color: settings.alarmClockMode ? c.emerald : c.gold),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr('rel_max'), style: t.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(
                settings.alarmClockMode
                    ? tr('rel_max_on')
                    : tr('rel_max_off'),
                style: TextStyle(color: c.muted, fontSize: 13, height: 1.35),
              ),
            ]),
          ),
          Switch(
            value: settings.alarmClockMode,
            onChanged: (v) {
              Haptics.tap();
              ref.read(settingsProvider.notifier).update((x) => x.copyWith(alarmClockMode: v));
            },
          ),
        ]),
      ),
      const SizedBox(height: 8),
      // End-to-end test: one quiet line.
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          _Lead(icon: Icons.play_arrow_rounded, color: c.muted),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              _testAt == null ? tr('rel_test') : _countdownText(),
              style: TextStyle(color: c.muted, fontSize: 13, height: 1.3),
            ),
          ),
          TextButton(
            onPressed: _testAt == null ? _runTest : null,
            child: Text(_buttonText(), style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()])),
          ),
        ]),
      ),
      if (s.aggressiveOem) ...[
        const SizedBox(height: 10),
        TextButton.icon(
          onPressed: () async {
            Haptics.tap();
            final ok = await NativeBridge.openUrl(s.helpUrl);
            if (!ok && context.mounted) showToast(context, tr('rel_open_url', {'url': s.helpUrl}));
          },
          icon: const Icon(Icons.open_in_new_rounded, size: 18),
          label: Text(tr('rel_guide', {'brand': s.manufacturer})),
        ),
      ],
    ]);
  }

  /// "Test" → "10 s" … "1 s" → "Playing".
  String _buttonText() {
    if (_testAt == null) return tr('rel_test_short');
    final left = (_testAt!.difference(DateTime.now()).inMilliseconds / 1000).ceil();
    return left > 0 ? tr('common_seconds_short', {'n': left}) : tr('rel_playing');
  }

  String _countdownText() {
    final left = _testAt!.difference(DateTime.now()).inSeconds;
    if (left > 0) return tr('rel_lock_now');
    return tr('rel_playing_now');
  }
}

class _Item extends StatelessWidget {
  const _Item({required this.ok, required this.title, required this.body, required this.onFix});

  final bool ok;
  final String title;
  final String body;
  final VoidCallback onFix;

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _Lead(icon: ok ? Icons.check_rounded : Icons.priority_high_rounded, color: ok ? c.emerald : c.gold),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(body, style: TextStyle(color: c.muted, fontSize: 13, height: 1.35)),
          ]),
        ),
        if (!ok) TextButton(onPressed: onFix, child: Text(tr('rel_fix'))),
      ]),
    );
  }
}

/// Tinted rounded-square icon, as used in Settings rows.
class _Lead extends StatelessWidget {
  const _Lead({required this.icon, required this.color});
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(11)),
        child: Icon(icon, color: color, size: 19),
      );
}
