import 'dart:math' as math;

// ignore: deprecated_member_use (moved to package:material_ui; see README, Flutter version)
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../l10n/tr.dart';

/// Shown when the Qibla page opens on a phone without a compass sensor
/// (no magnetometer). Explains why the dial can't turn and points to the sun
/// guide on the page, which works without any sensor.
class NoCompassDialog extends StatelessWidget {
  const NoCompassDialog({super.key});

  /// Once per app run, so switching tabs doesn't bring it back every time.
  static bool shownThisRun = false;

  static Future<void> show(BuildContext context) {
    shownThisRun = true;
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: tr('qibla_nc_ok'),
      barrierColor: Colors.black.withValues(alpha: 0.55),
      transitionDuration: const Duration(milliseconds: 280),
      pageBuilder: (_, _, _) => const NoCompassDialog(),
      transitionBuilder: (context, anim, _, child) {
        final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutBack, reverseCurve: Curves.easeIn);
        return FadeTransition(
          opacity: anim,
          child: ScaleTransition(scale: Tween(begin: 0.9, end: 1.0).animate(curved), child: child),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    final t = Theme.of(context).textTheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
        child: Material(
          key: const ValueKey('no_compass_dialog'),
          color: c.card,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
            side: BorderSide(color: c.gold.withValues(alpha: 0.45), width: 1.2),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            // Scrolls on small screens or with large text, never overflows.
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const _CompassBadge(),
                const SizedBox(height: 20),
                Text(tr('qibla_no_compass'),
                    textAlign: TextAlign.center,
                    style: t.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                Text(tr('qibla_nc_body'),
                    textAlign: TextAlign.center, style: TextStyle(color: c.muted, fontSize: 14.5, height: 1.45)),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: c.gold.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(children: [
                    Icon(Icons.wb_sunny_rounded, color: c.gold, size: 22),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(tr('qibla_nc_tip'),
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, height: 1.35)),
                    ),
                  ]),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    key: const ValueKey('no_compass_ok'),
                    style: FilledButton.styleFrom(
                      backgroundColor: c.gold,
                      // Dark text on the bright dark-mode gold, white on the deeper light-mode gold.
                      foregroundColor: dark ? const Color(0xFF1A1305) : Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(tr('qibla_nc_ok'), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// A compass that gently searches left and right inside soft rings, with a
/// small "no sensor" mark. Still when the phone asks for reduced motion.
class _CompassBadge extends StatefulWidget {
  const _CompassBadge();

  @override
  State<_CompassBadge> createState() => _CompassBadgeState();
}

class _CompassBadgeState extends State<_CompassBadge> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _a.stop();
    } else if (!_a.isAnimating) {
      _a.repeat();
    }
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    return SizedBox(
      width: 112,
      height: 112,
      child: AnimatedBuilder(
        animation: _a,
        builder: (_, _) {
          final v = _a.value;
          return Stack(alignment: Alignment.center, children: [
            // Two soft rings that grow and fade, like a search signal.
            for (final p in [v, (v + 0.5) % 1.0])
              Container(
                width: 64 + 48 * p,
                height: 64 + 48 * p,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: c.emerald.withValues(alpha: 0.35 * (1 - p)), width: 2),
                ),
              ),
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [c.emerald.withValues(alpha: 0.25), c.gold.withValues(alpha: 0.18)],
                ),
                border: Border.all(color: c.gold.withValues(alpha: 0.6), width: 1.5),
              ),
              child: Transform.rotate(
                // The needle swings and can't settle: no sensor to guide it.
                angle: math.sin(v * 2 * math.pi) * 0.45,
                child: Icon(Icons.explore_rounded, size: 40, color: c.gold),
              ),
            ),
            Positioned(
              right: 18,
              bottom: 18,
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: c.card,
                  border: Border.all(color: c.cardBorder),
                ),
                child: Icon(Icons.sensors_off_rounded, size: 16, color: c.muted),
              ),
            ),
          ]);
        },
      ),
    );
  }
}
