import 'dart:math' as math;

// ignore: deprecated_member_use (moved to package:material_ui; see README, Flutter version)
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/ui/haptics.dart';
import '../../core/ui/perf.dart';
import '../../core/ui/widgets.dart';
import '../../platform/native_bridge.dart';
import '../../platform/telemetry.dart';
import '../../state/providers.dart';
import 'radio_stations.dart';
import '../../l10n/tr.dart';

/// Live state of the native Quran Radio player.
final radioStateProvider = StreamProvider<({String state, String? id})>((ref) => NativeBridge.radioState());

/// Home card: 24/7 Quran Radio.
///
/// Idle: the sound wave drifts gently in a soft tone, inviting a tap.
/// Playing: the card, wave and button glow emerald and breathe, the LIVE dot
/// pulses and ripples spread from the stop button. Buffering: a ring spins
/// around the button. During an Athan the radio pauses itself and says so.
///
/// In Lite mode or with reduced motion the card is still (the glow stays).
class RadioCard extends ConsumerStatefulWidget {
  const RadioCard({super.key});

  @override
  ConsumerState<RadioCard> createState() => _RadioCardState();
}

class _RadioCardState extends ConsumerState<RadioCard> with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  void _syncAnimation() {
    final run = !(Perf.lite || MediaQuery.of(context).disableAnimations);
    if (run == _anim.isAnimating) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (run) {
        _anim.repeat();
      } else {
        _anim.stop();
      }
    });
  }

  Future<void> _play(RadioStation st) async {
    Haptics.tap();
    // The player and its Stop button live in the notification bar; Android 13+
    // hides it unless notifications are allowed (asks once, instant if granted).
    final allowed = await NativeBridge.requestNotifications();
    if (!allowed && mounted) {
      showToast(context, tr('radio_allow_notif'),
          icon: Icons.notifications_off_outlined);
    }
    final ok = await NativeBridge.radioPlay(id: st.id, name: st.displayName, urls: st.urls);
    Telemetry.log('radio_play', {'station': st.id, 'started': ok ? 1 : 0});
    if (!ok && mounted) showToast(context, tr('radio_start_failed'), icon: Icons.error_outline_rounded);
  }

  void _stop() {
    Haptics.tap();
    NativeBridge.radioStop();
  }

  Future<void> _choose() async {
    final current = ref.read(settingsProvider).radioStation;
    final picked = await showModalBottomSheet<RadioStation>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => _StationSheet(selected: current),
    );
    if (picked == null) return;
    ref.read(settingsProvider.notifier).update((s) => s.copyWith(radioStation: picked.id));
    await _play(picked);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    final chosen = RadioStation.byId(ref.watch(settingsProvider.select((s) => s.radioStation)));
    final ({String state, String? id}) rs = ref.watch(radioStateProvider).value ?? (state: 'idle', id: null);
    // Show what is actually streaming, even if the saved choice differs.
    final st = (rs.id != null && rs.state != 'idle') ? RadioStation.byId(rs.id) : chosen;
    final state = rs.state;
    final playing = state == 'playing';
    final buffering = state == 'buffering';
    final athan = state == 'athan';
    final error = state == 'error';
    final active = playing || buffering || athan;
    _syncAnimation();

    final accent = c.emerald;
    final status = switch (state) {
      'playing' => tr('radio_live'),
      'buffering' => tr('radio_connecting'),
      'athan' => tr('radio_paused_athan'),
      'error' => tr('radio_offline'),
      _ => tr('radio_247'),
    };
    final statusColor = switch (state) {
      'playing' => const Color(0xFFE5484D),
      'athan' => c.gold,
      'error' => c.muted,
      _ => accent,
    };

    final body = Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(18, 14, 14, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Header: live badge · title · change
        Row(children: [
          // Long translations shrink instead of overflowing on small phones.
          Flexible(child: _LiveBadge(anim: _anim, color: statusColor, label: status, pulse: playing)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(tr('privacy_radio'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: c.muted, fontWeight: FontWeight.w600, fontSize: 13)),
          ),
          TextButton.icon(
            onPressed: _choose,
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              foregroundColor: accent,
              padding: const EdgeInsets.symmetric(horizontal: 10),
            ),
            icon: const Icon(Icons.queue_music_rounded, size: 18),
            label: Text(tr('onb_change')),
          ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          _PlayButton(
            anim: _anim,
            color: accent,
            playing: playing,
            busy: buffering,
            active: active,
            onTap: active ? _stop : () => _play(st),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(st.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(
                error ? tr('radio_retry') : st.subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: c.muted, fontSize: 13),
              ),
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        SizedBox(
          height: 34,
          width: double.infinity,
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _WavePainter(
                anim: _anim,
                color: athan ? c.gold : accent,
                live: playing,
                dim: !active,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          athan ? tr('radio_resumes') : tr('radio_footer'),
          style: TextStyle(color: athan ? c.gold : c.muted, fontSize: 11.5),
        ),
      ]),
    );

    final glow = playing ? accent : (athan ? c.gold : null);
    return AnimatedBuilder(
      animation: _anim,
      child: Material(
        color: glow == null ? c.card : Color.alphaBlend(glow.withValues(alpha: 0.04), c.card),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: glow == null ? c.cardBorder : glow.withValues(alpha: 0.45), width: glow == null ? 1 : 1.2),
        ),
        clipBehavior: Clip.antiAlias,
        child: body,
      ),
      builder: (context, card) {
        // Breathing glow while playing (steady in Lite mode, since the controller is still).
        final b = playing ? 0.5 + 0.5 * math.sin(_anim.value * 2 * math.pi) : 0.0;
        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            boxShadow: glow == null
                ? const []
                : [
                    BoxShadow(
                      color: glow.withValues(alpha: playing ? 0.10 + 0.07 * b : 0.08),
                      blurRadius: playing ? 8 + 4 * b : 6,
                    ),
                  ],
          ),
          child: card,
        );
      },
    );
  }
}

/// "● LIVE" pill; the dot breathes while playing.
class _LiveBadge extends StatelessWidget {
  const _LiveBadge({required this.anim, required this.color, required this.label, required this.pulse});
  final Animation<double> anim;
  final Color color;
  final String label;
  final bool pulse;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        AnimatedBuilder(
          animation: anim,
          builder: (_, _) {
            // Two breaths per loop.
            final t = pulse ? 0.5 + 0.5 * math.sin(anim.value * 4 * math.pi) : 1.0;
            return Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.45 + 0.55 * t),
                shape: BoxShape.circle,
                boxShadow: pulse ? [BoxShadow(color: color.withValues(alpha: 0.5 * t), blurRadius: 6 * t)] : null,
              ),
            );
          },
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: color, fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 0.8)),
        ),
      ]),
    );
  }
}

/// Round play/stop button. Playing: soft ripples spread outward.
/// Connecting: a thin ring spins around it.
class _PlayButton extends StatelessWidget {
  const _PlayButton({
    required this.anim,
    required this.color,
    required this.playing,
    required this.busy,
    required this.active,
    required this.onTap,
  });
  final Animation<double> anim;
  final Color color;
  final bool playing, busy, active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const size = 56.0;
    return SizedBox(
      width: size + 16,
      height: size + 16,
      child: Stack(alignment: Alignment.center, children: [
        if (playing)
          RepaintBoundary(
            child: CustomPaint(size: const Size(size + 16, size + 16), painter: _RipplePainter(anim, color)),
          ),
        if (busy)
          SizedBox(
            width: size + 8,
            height: size + 8,
            child: CircularProgressIndicator(strokeWidth: 2.5, color: color),
          ),
        AnimatedContainer(
          duration: const Duration(milliseconds: 400),
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: playing ? [BoxShadow(color: color.withValues(alpha: 0.35), blurRadius: 8)] : const [],
          ),
        ),
        Material(
          color: active ? color : color.withValues(alpha: 0.14),
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: size,
              height: size,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                transitionBuilder: (w, a) => ScaleTransition(scale: a, child: w),
                child: Icon(
                  active ? Icons.stop_rounded : Icons.play_arrow_rounded,
                  key: ValueKey(active),
                  size: 30,
                  color: active ? Colors.white : color,
                  semanticLabel: active ? tr('radio_stop') : tr('radio_play'),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

class _RipplePainter extends CustomPainter {
  _RipplePainter(this.anim, this.color) : super(repaint: anim);
  final Animation<double> anim;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final base = size.shortestSide / 2 - 8; // button radius
    // Two ripples, half a loop apart, each grows 8 px and fades out.
    for (final offset in const [0.0, 0.5]) {
      final t = (anim.value * 2 + offset) % 1.0;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = color.withValues(alpha: 0.45 * (1 - t));
      canvas.drawCircle(center, base + 1 + 7 * t, paint);
    }
  }

  @override
  bool shouldRepaint(_RipplePainter old) => old.color != color;
}

/// A row of rounded bars. Live: each bar moves on its own rhythm, like a
/// voice, with a soft glow under it. Idle: a low wave drifting slowly.
/// Integer speeds keep the loop seamless.
class _WavePainter extends CustomPainter {
  _WavePainter({required this.anim, required this.color, required this.live, required this.dim})
      : super(repaint: anim);
  final Animation<double> anim;
  final Color color;
  final bool live, dim;

  static const _bars = 36;

  @override
  void paint(Canvas canvas, Size size) {
    const gap = 3.0;
    final w = (size.width - gap * (_bars - 1)) / _bars;
    final t = anim.value * 2 * math.pi;
    final paint = Paint()..color = color.withValues(alpha: dim ? 0.32 : 0.95);
    final glowPaint = Paint()
      ..color = color.withValues(alpha: 0.3)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5);
    for (var i = 0; i < _bars; i++) {
      final x = i / (_bars - 1);
      // Envelope: taller in the middle, like a voice print.
      final env = 0.35 + 0.65 * math.sin(math.pi * x);
      double h;
      if (live) {
        final a = 0.5 + 0.5 * math.sin((1 + i % 3) * t + i * 0.9);
        final b = 0.6 + 0.4 * math.sin((2 + i % 2) * t - i * 0.55);
        h = 0.18 + 0.82 * a * b;
      } else {
        h = 0.2 + 0.22 * (0.5 + 0.5 * math.sin(i * 0.5 - t));
      }
      final bh = math.max(3.0, size.height * h * env);
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(i * (w + gap), (size.height - bh) / 2, w, bh),
        Radius.circular(w / 2),
      );
      if (live) canvas.drawRRect(rect, glowPaint);
      canvas.drawRRect(rect, paint);
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) => old.live != live || old.color != color || old.dim != dim;
}

/// Bottom sheet: pick a reciter. Tapping one starts it right away.
class _StationSheet extends StatelessWidget {
  const _StationSheet({required this.selected});
  final String selected;

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.92,
      builder: (context, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          Text(tr('radio_choose'), style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(tr('radio_choose_sub'), style: TextStyle(color: c.muted)),
          const SizedBox(height: 12),
          for (final st in RadioStation.all)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: st.id == selected ? c.emerald.withValues(alpha: 0.10) : c.card,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: st.id == selected ? c.emerald.withValues(alpha: 0.6) : c.cardBorder),
                ),
                child: ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  leading: CircleAvatar(
                    backgroundColor: c.emerald.withValues(alpha: 0.14),
                    child: Icon(st.id == 'mix' ? Icons.radio_rounded : Icons.mic_none_rounded, color: c.emerald),
                  ),
                  title: Text(st.displayName, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(st.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: st.id == selected
                      ? Icon(Icons.check_circle_rounded, color: c.emerald)
                      : Icon(Icons.play_circle_outline_rounded, color: c.muted),
                  onTap: () => Navigator.of(context).pop(st),
                ),
              ),
            ),
          const SizedBox(height: 6),
          Text(
            tr('radio_pure'),
            style: TextStyle(color: c.muted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
