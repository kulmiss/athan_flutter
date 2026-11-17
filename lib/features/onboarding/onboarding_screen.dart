import 'dart:math' as math;

// ignore: deprecated_member_use (moved to package:material_ui; see README, Flutter version)
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/prayer/prayer_calculator.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/haptics.dart';
import '../../core/ui/perf.dart';
import '../../core/ui/widgets.dart';
import '../../data/location_service.dart';
import '../../platform/native_bridge.dart';
import '../../state/providers.dart';
import '../home/next_card.dart';
import '../settings/location_sheet.dart';
import '../settings/reliability.dart';
import '../../l10n/tr.dart';

/// First-run walkthrough, in the same calm style as the app: theme colours
/// (light or dark), flat cards, and previews built from the real home
/// screen pieces.
///
/// Pages: Welcome · On time · Qibla · Widgets · Setup.
/// Location is asked only when the Setup page (which explains why) appears,
/// or silently at start if permission was already granted.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

enum _LocState { idle, locating, done, failed }

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> with SingleTickerProviderStateMixin {
  final _pc = PageController();

  /// One slow loop drives the small illustrations (compass swing, tiles).
  late final AnimationController _loop = AnimationController(vsync: this, duration: const Duration(milliseconds: 4200));
  int _page = 0;
  _LocState _loc = _LocState.idle;
  LocationFailure? _failure;
  bool _notifications = false;

  /// Back from a system settings screen: refresh the ticks.
  late final AppLifecycleListener _life = AppLifecycleListener(onResume: () {
    if (!mounted) return;
    ref.invalidate(reliabilityProvider);
    NativeBridge.status().then((s) {
      if (mounted) setState(() => _notifications = s.notifications);
    });
  });

  static const _pages = 6;

  @override
  void initState() {
    super.initState();
    if (!Perf.lite) _loop.repeat(); // Lite: illustrations stay still
    _life; // start listening
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (await LocationService.hasPermission()) _locate();
    });
    NativeBridge.status().then((s) {
      if (mounted) setState(() => _notifications = s.notifications);
    });
  }

  @override
  void dispose() {
    _life.dispose();
    _pc.dispose();
    _loop.dispose();
    super.dispose();
  }

  Future<void> _locate() async {
    if (ref.read(settingsProvider).location != null) {
      setState(() => _loc = _LocState.done);
      return;
    }
    setState(() => _loc = _LocState.locating);
    final r = await LocationService.locate(askPermission: true);
    if (!mounted) return;
    final loc = r.location;
    if (loc != null) {
      ref.read(settingsProvider.notifier).setLocation(loc);
      Haptics.success();
      setState(() => _loc = _LocState.done);
    } else {
      setState(() {
        _loc = _LocState.failed;
        _failure = r.failure;
      });
    }
  }

  void _next() {
    Haptics.tap();
    if (_page < _pages - 1) {
      _pc.nextPage(duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic);
    } else {
      _finish();
    }
  }

  void _finish() {
    Haptics.success();
    ref.read(settingsProvider.notifier).update((s) => s.copyWith(onboarded: true));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final hasLocation = ref.watch(settingsProvider.select((s) => s.location != null));
    if (hasLocation && _loc != _LocState.done) _loc = _LocState.done;
    final last = _page == _pages - 1;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
          .copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        body: SafeArea(
          child: Column(children: [
            // ------------------------------------------------ top row
            SizedBox(
              height: 48,
              child: Row(children: [
                const SizedBox(width: 12),
                AnimatedOpacity(
                  opacity: _page > 0 ? 1 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: IconButton(
                    tooltip: tr('common_back'),
                    onPressed: _page > 0
                        ? () => _pc.previousPage(duration: const Duration(milliseconds: 400), curve: Curves.easeOutCubic)
                        : null,
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                ),
                const Spacer(),
                AnimatedOpacity(
                  opacity: last ? 0 : 1,
                  duration: const Duration(milliseconds: 200),
                  child: TextButton(
                    onPressed: last
                        ? null
                        : () => _pc.animateToPage(_pages - 1,
                            duration: const Duration(milliseconds: 600), curve: Curves.easeInOutCubic),
                    child: Text(tr('onb_skip'), style: TextStyle(color: c.muted, fontWeight: FontWeight.w600)),
                  ),
                ),
                const SizedBox(width: 8),
              ]),
            ),

            // ------------------------------------------------ pages
            Expanded(
              child: PageView(
                controller: _pc,
                physics: const BouncingScrollPhysics(),
                onPageChanged: (i) {
                  setState(() => _page = i);
                  // The setup page explains why: ask for location here.
                  if (i == _pages - 1 && _loc == _LocState.idle && ref.read(settingsProvider).location == null) {
                    Future.delayed(const Duration(milliseconds: 600), () {
                      if (mounted && _page == _pages - 1) _locate();
                    });
                  }
                },
                children: [
                  _Page(
                    index: 0,
                    controller: _pc,
                    art: const _WelcomeArt(),
                    title: tr('onb_salam'),
                    body: tr('onb_welcome_body'),
                  ),
                  _Page(
                    index: 1,
                    controller: _pc,
                    art: const _TimesArt(),
                    title: tr('onb_ontime'),
                    body: tr('onb_ontime_body'),
                  ),
                  _Page(
                    index: 2,
                    controller: _pc,
                    art: _QiblaArt(loop: _loop),
                    title: tr('onb_qibla'),
                    body: tr('onb_qibla_body'),
                  ),
                  _Page(
                    index: 3,
                    controller: _pc,
                    art: _WidgetsArt(loop: _loop),
                    title: tr('onb_widgets'),
                    body: tr('onb_widgets_body'),
                  ),
                  const _ConsentPage(),
                  _SetupPage(
                    loc: _loc,
                    failure: _failure,
                    notifications: _notifications,
                    onLocate: _locate,
                    onChooseCity: () => LocationSheet.show(context),
                    onNotifications: () async {
                      Haptics.tap();
                      final ok = await NativeBridge.requestNotifications();
                      if (mounted) setState(() => _notifications = ok);
                    },
                    onReliability: () => showReliabilitySheet(context),
                  ),
                ],
              ),
            ),

            // ------------------------------------------------ dots + button
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
              child: Row(children: [
                AnimatedBuilder(
                  animation: _pc,
                  builder: (_, _) {
                    final p = _pc.hasClients && _pc.position.haveDimensions ? (_pc.page ?? 0) : 0.0;
                    return Row(children: [
                      for (var i = 0; i < _pages; i++)
                        Container(
                          margin: const EdgeInsetsDirectional.only(end: 6),
                          height: 8,
                          width: 8 + 16 * (1 - (p - i).abs()).clamp(0.0, 1.0),
                          decoration: BoxDecoration(
                            color: Color.lerp(c.cardBorder, c.gold, (1 - (p - i).abs()).clamp(0.0, 1.0)),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                    ]);
                  },
                ),
                const SizedBox(width: 12),
                // Long labels ("Continue with Makkah" in some languages, large
                // text) shrink to fit beside the six dots instead of overflowing.
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: c.gold,
                        foregroundColor: const Color(0xFF1B1405),
                        padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      onPressed: _next,
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        child: FittedBox(
                          key: ValueKey('$last$hasLocation'),
                          fit: BoxFit.scaleDown,
                          child: Text(
                            last ? (hasLocation ? tr('onb_start') : tr('onb_continue_makkah')) : tr('onb_next'),
                            maxLines: 1,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Illustration on top, title and text below. A light slide + fade follows
/// the swipe (skipped in Lite).
class _Page extends StatelessWidget {
  const _Page({required this.index, required this.controller, required this.art, required this.title, required this.body});

  final int index;
  final PageController controller;
  final Widget art;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    final t = Theme.of(context).textTheme;
    final text = Padding(
      padding: const EdgeInsets.fromLTRB(32, 0, 32, 16),
      child: Column(children: [
        Text(title, textAlign: TextAlign.center, style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        Text(body, textAlign: TextAlign.center, style: t.bodyLarge?.copyWith(color: c.muted, height: 1.45)),
      ]),
    );
    // Scales down on small screens instead of overflowing.
    final artBox = Padding(
      padding: const EdgeInsets.fromLTRB(28, 8, 28, 16),
      child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: art)),
    );
    if (Perf.lite) {
      return Column(children: [Expanded(child: artBox), text]);
    }
    return AnimatedBuilder(
      animation: controller,
      builder: (_, _) {
        final p = controller.hasClients && controller.position.haveDimensions ? (controller.page ?? 0) : 0.0;
        final d = (index - p).clamp(-1.0, 1.0);
        return Opacity(
          opacity: (1 - d.abs() * 0.7).clamp(0.0, 1.0),
          child: Column(children: [
            Expanded(child: Transform.translate(offset: Offset(d * 60, 0), child: artBox)),
            Transform.translate(offset: Offset(d * 24, 0), child: text),
          ]),
        );
      },
    );
  }
}

// ------------------------------------------------------------- illustrations

class _WelcomeArt extends StatelessWidget {
  const _WelcomeArt();

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    return Container(
      width: 168,
      height: 168,
      decoration: BoxDecoration(
        color: c.card,
        shape: BoxShape.circle,
        border: Border.all(color: c.cardBorder),
      ),
      padding: const EdgeInsets.all(30),
      child: Image.asset(
        'assets/brand/logo_mark.png',
        errorBuilder: (_, _, _) => Icon(Icons.mosque_rounded, size: 80, color: c.gold),
      ),
    );
  }
}

/// The real countdown card from the home screen, plus three prayer rows.
class _TimesArt extends ConsumerWidget {
  const _TimesArt();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayScheduleProvider);
    final m = ref.watch(prayerMomentProvider);
    final use24h = ref.watch(settingsProvider.select((s) => s.use24h));
    final c = context.waqt;
    final rows = [Prayer.dhuhr, Prayer.asr, Prayer.maghrib];
    return SizedBox(
      width: 340,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const IgnorePointer(child: NextPrayerCard()),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: c.cardBorder),
          ),
          child: Column(children: [
            for (final p in rows)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                child: Row(children: [
                  Text(p.label,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: p == m.next ? c.gold : null,
                      )),
                  const Spacer(),
                  Text(
                    timeLabel(today[p], use24h: use24h),
                    style: TextStyle(color: p == m.next ? c.gold : c.muted),
                  ),
                  const SizedBox(width: 10),
                  Icon(Icons.volume_up_rounded, size: 18, color: c.emerald),
                ]),
              ),
          ]),
        ),
      ]),
    );
  }
}

class _QiblaArt extends StatelessWidget {
  const _QiblaArt({required this.loop});
  final Animation<double> loop;

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    return SizedBox(
      width: 230,
      height: 230,
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: loop,
          builder: (_, _) => CustomPaint(
            painter: _CompassPainter(
              // The needle settles toward the Qibla and swings gently.
              swing: math.sin(loop.value * 2 * math.pi) * 0.18,
              face: c.card,
              rim: c.cardBorder,
              ink: Theme.of(context).colorScheme.onSurface,
              muted: c.muted,
              gold: c.gold,
              emerald: c.emerald,
            ),
          ),
        ),
      ),
    );
  }
}

class _CompassPainter extends CustomPainter {
  _CompassPainter({
    required this.swing,
    required this.face,
    required this.rim,
    required this.ink,
    required this.muted,
    required this.gold,
    required this.emerald,
  });

  final double swing;
  final Color face, rim, ink, muted, gold, emerald;

  @override
  void paint(Canvas canvas, Size size) {
    final ctr = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 4;
    canvas.drawCircle(ctr, r, Paint()..color = face);
    canvas.drawCircle(ctr, r, Paint()
      ..color = rim
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5);

    // Ticks every 15°, longer at the cardinal points.
    for (var i = 0; i < 24; i++) {
      final a = i * math.pi / 12;
      final long = i % 6 == 0;
      final dir = Offset(math.sin(a), -math.cos(a));
      canvas.drawLine(ctr + dir * (r - (long ? 18 : 10)), ctr + dir * (r - 4), Paint()
        ..color = long ? ink : muted
        ..strokeWidth = long ? 2 : 1.2
        ..strokeCap = StrokeCap.round);
    }
    final tp = TextPainter(
      text: TextSpan(text: 'N', style: TextStyle(color: ink, fontSize: 13, fontWeight: FontWeight.w700)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, ctr + Offset(-tp.width / 2, -r + 22));

    // Qibla marker on the rim (~135° here).
    const qibla = 2.36;
    final qDir = Offset(math.sin(qibla), -math.cos(qibla));
    canvas.drawCircle(ctr + qDir * (r - 30), 9, Paint()..color = emerald.withValues(alpha: 0.18));
    canvas.drawCircle(ctr + qDir * (r - 30), 5, Paint()..color = emerald);

    // Needle.
    final a = qibla + swing;
    final dir = Offset(math.sin(a), -math.cos(a));
    final side = Offset(-dir.dy, dir.dx);
    final tip = ctr + dir * (r - 44);
    final path = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo((ctr + side * 7).dx, (ctr + side * 7).dy)
      ..lineTo((ctr - dir * 18).dx, (ctr - dir * 18).dy)
      ..lineTo((ctr - side * 7).dx, (ctr - side * 7).dy)
      ..close();
    canvas.drawPath(path, Paint()..color = gold);
    canvas.drawCircle(ctr, 6, Paint()..color = face);
    canvas.drawCircle(ctr, 6, Paint()
      ..color = gold
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2);
  }

  @override
  bool shouldRepaint(_CompassPainter o) => o.swing != swing || o.face != face || o.gold != gold;
}

/// Three Tile widgets in different palettes, gently bobbing.
class _WidgetsArt extends StatelessWidget {
  const _WidgetsArt({required this.loop});
  final Animation<double> loop;

  static const _tiles = [
    ('prayer_fajr', '4:57', Color(0xFF301834), Color(0xFFFFC2E2)),
    ('prayer_asr', '3:30', Color(0xFF141D3B), Color(0xFFFFD36E)),
    ('prayer_maghrib', '6:02', Color(0xFF3A1725), Color(0xFFFFB38A)),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    return AnimatedBuilder(
      animation: loop,
      builder: (_, _) => Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < _tiles.length; i++)
          Transform.translate(
            offset: Offset(0, math.sin((loop.value + i / 3) * 2 * math.pi) * 6),
            child: Container(
              width: i == 1 ? 112 : 92,
              height: i == 1 ? 112 : 92,
              margin: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                color: _tiles[i].$3,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: c.cardBorder),
              ),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(tr(_tiles[i].$1),
                    style: const TextStyle(color: Color(0xFFEDEEF2), fontSize: 12, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text(Tr.digits(_tiles[i].$2),
                    style: TextStyle(
                      color: _tiles[i].$4,
                      fontSize: i == 1 ? 28 : 22,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    )),
              ]),
            ),
          ),
      ]),
    );
  }
}

// ------------------------------------------------------------------- setup

/// "Help improve Salaad": crash reports, usage statistics and announcements.
/// All on by default; the user can turn any of them off here or later in
/// Settings → Privacy & data.
class _ConsentPage extends ConsumerWidget {
  const _ConsentPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);
    final c = context.waqt;
    final t = Theme.of(context).textTheme;
    // A Material (not a decorated Container) so the tap ripple stays visible.
    Widget row(String title, String sub, bool value, void Function(bool) set) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Material(
            color: c.card,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: value ? c.emerald.withValues(alpha: 0.6) : c.cardBorder),
            ),
            child: SwitchListTile(
              contentPadding: const EdgeInsetsDirectional.fromSTEB(16, 6, 10, 6),
              title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(sub, style: TextStyle(color: c.muted, height: 1.35)),
              ),
              value: value,
              onChanged: (v) {
                Haptics.tap();
                set(v);
              },
            ),
          ),
        );
    return ListView(
      key: const ValueKey('onb_consent'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        Text(tr('con_title'), style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Text(tr('con_body'), style: t.bodyLarge?.copyWith(color: c.muted, height: 1.4)),
        const SizedBox(height: 20),
        row(tr('set_data_crash'), tr('set_data_crash_sub'), s.crashReports, (v) => n.setPrivacy(crashReports: v)),
        row(tr('set_data_usage'), tr('set_data_usage_sub'), s.usageStats, (v) => n.setPrivacy(usageStats: v)),
        row(tr('set_data_news'), tr('set_data_news_sub'), s.announcements, (v) => n.setPrivacy(announcements: v)),
      ],
    );
  }
}

class _SetupPage extends ConsumerWidget {
  const _SetupPage({
    required this.loc,
    required this.failure,
    required this.notifications,
    required this.onLocate,
    required this.onChooseCity,
    required this.onNotifications,
    required this.onReliability,
  });

  final _LocState loc;
  final LocationFailure? failure;
  final bool notifications;
  final VoidCallback onLocate;
  final VoidCallback onChooseCity;
  final VoidCallback onNotifications;
  final VoidCallback onReliability;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final label = ref.watch(settingsProvider.select((s) => s.location?.label));
    final status = ref.watch(reliabilityProvider).value;
    final batteryOk = status != null && status.batteryUnrestricted && status.exactAlarm;
    final c = context.waqt;
    final t = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        Text(tr('onb_almost'), style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Text(tr('onb_almost_body'),
            style: t.bodyLarge?.copyWith(color: c.muted, height: 1.4)),
        const SizedBox(height: 20),
        _StepCard(
          icon: Icons.place_rounded,
          tint: c.emerald,
          title: tr('onb_your_location'),
          done: label != null,
          subtitle: label ??
              switch (loc) {
            _LocState.locating => tr('onb_finding'),
            _LocState.failed => switch (failure) {
                LocationFailure.serviceOff => tr('onb_loc_off'),
                LocationFailure.denied || LocationFailure.deniedForever =>
                  tr('onb_loc_denied'),
                _ => tr('onb_loc_nofix'),
              },
            _ => tr('onb_loc_why'),
          },
          trailing: loc == _LocState.locating && label == null
              ? SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.2, color: c.gold))
              : null,
          actions: label != null
              ? [TextButton(onPressed: onChooseCity, child: Text(tr('onb_change')))]
              : [
                  TextButton(onPressed: onLocate, child: Text(tr('onb_use_gps'))),
                  TextButton(onPressed: onChooseCity, child: Text(tr('onb_choose_city'))),
                ],
        ),
        _StepCard(
          icon: Icons.notifications_active_rounded,
          tint: c.gold,
          title: tr('onb_notif'),
          done: notifications || (status?.notifications ?? false),
          subtitle: tr('onb_notif_sub'),
          actions: [if (!notifications) TextButton(onPressed: onNotifications, child: Text(tr('onb_allow')))],
        ),
        _StepCard(
          icon: Icons.verified_user_rounded,
          tint: const Color(0xFF6C8CFF),
          title: tr('onb_alarms'),
          done: batteryOk,
          optional: true,
          subtitle: tr('onb_alarms_sub'),
          actions: [TextButton(onPressed: onReliability, child: Text(batteryOk ? tr('onb_review') : tr('onb_setup')))],
        ),
      ],
    );
  }
}

class _StepCard extends StatelessWidget {
  const _StepCard({
    required this.icon,
    required this.tint,
    required this.title,
    required this.subtitle,
    required this.done,
    required this.actions,
    this.trailing,
    this.optional = false,
  });

  final IconData icon;
  final Color tint;
  final String title;
  final String subtitle;
  final bool done;
  final bool optional;
  final List<Widget> actions;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    final color = done ? c.emerald : tint;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsetsDirectional.fromSTEB(14, 14, 8, 4),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: done ? c.emerald.withValues(alpha: 0.6) : c.cardBorder),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(12)),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              transitionBuilder: (ch, a) => ScaleTransition(scale: a, child: ch),
              child: Icon(done ? Icons.check_rounded : icon, key: ValueKey(done), color: color, size: 20),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              if (optional)
                Text(tr('onb_recommended'), style: TextStyle(color: c.muted, fontSize: 12)),
            ]),
          ),
          ?trailing,
          const SizedBox(width: 8),
        ]),
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 50, top: 6, end: 8),
          child: Text(subtitle, style: TextStyle(color: c.muted, height: 1.35)),
        ),
        Row(mainAxisAlignment: MainAxisAlignment.end, children: actions),
      ]),
    );
  }
}
