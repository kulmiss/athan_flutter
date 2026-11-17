import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/prayer/prayer_calculator.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/haptics.dart';
import '../../core/ui/widgets.dart';
import '../../data/athan_catalog.dart';
import '../../data/settings.dart';
import '../../platform/native_bridge.dart';
import '../../state/providers.dart';

/// Athan per prayer, redesigned around one prayer at a time:
///   prayer pills → prayer card → alert type → muezzin list (inline)
/// with a floating mini-player while a preview plays.
class AthanScreen extends ConsumerStatefulWidget {
  const AthanScreen({super.key});

  @override
  ConsumerState<AthanScreen> createState() => _AthanScreenState();
}

class _AthanScreenState extends ConsumerState<AthanScreen> {
  late Prayer _prayer = _initialPrayer();
  String _filter = 'All';

  /// Full Athan vs Short (takbeer only). null = follow the prayer's choice.
  bool? _short;

  Prayer _initialPrayer() {
    final next = ref.read(prayerMomentProvider).next;
    return next == Prayer.sunrise ? Prayer.dhuhr : next;
  }

  @override
  void dispose() {
    NativeBridge.stopSound();
    super.dispose();
  }

  void _select(Prayer p) {
    if (p == _prayer) return;
    Haptics.tap();
    setState(() {
      _prayer = p;
      _short = null;
      _filter = p == Prayer.fajr ? 'Fajr' : 'All';
    });
  }

  Future<void> _togglePreview(String id, String? playing) async {
    Haptics.light();
    if (playing == id) {
      await NativeBridge.stopSound();
    } else {
      final ok = await NativeBridge.previewSound(id, _prayer.index);
      if (!ok && mounted) showToast(context, "Couldn't play the preview");
    }
  }

  void _choose(AthanSound s) {
    Haptics.success();
    ref.read(settingsProvider.notifier).setSound(_prayer, s.id);
  }

  void _applyToAll(String id, AthanCatalog catalog) {
    Haptics.success();
    ref.read(settingsProvider.notifier).update((x) {
      final next = [...x.sounds];
      for (final p in Prayer.values) {
        if (p != Prayer.fajr && p != Prayer.sunrise) next[p.index] = id;
      }
      return x.copyWith(sounds: next);
    });
    showToast(context, '${catalog.byId(id).label} for Dhuhr to Isha', icon: Icons.done_all_rounded);
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider);
    final today = ref.watch(todayScheduleProvider);
    final catalog = ref.watch(athanCatalogProvider).value ?? const AthanCatalog([]);
    final player = ref.watch(playerStateProvider).value;
    final playing = player?.playing == true ? player?.sound : null;
    final mode = s.modes[_prayer.index];
    final selectedId = s.sounds[_prayer.index];
    final c = context.waqt;

    final hasShorts = catalog.shorts.isNotEmpty;
    final showShort = hasShorts && (_short ?? catalog.byId(selectedId).short);
    final filters = ['All', 'Fajr', ...catalog.regions];
    final sounds = showShort
        ? catalog.shorts
        : [
            AthanSound.systemDefault,
            ...catalog.full.where((x) {
              if (_filter == 'Fajr') return x.fajr;
              if (_filter != 'All') return x.region == _filter;
              return true;
            }),
          ];
    if (!showShort && _prayer == Prayer.fajr && _filter == 'All') {
      // Fajr versions first for Fajr.
      sounds.sort((a, b) => (b.fajr ? 1 : 0).compareTo(a.fajr ? 1 : 0));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Athan')),
      bottomNavigationBar: _MiniPlayer(
        playingTitle: playing == null ? null : catalog.byId(playing).label,
        onStop: () {
          Haptics.light();
          NativeBridge.stopSound();
        },
      ),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        slivers: [
          // ------------------------------------------------ prayer pills
          SliverToBoxAdapter(
            child: SizedBox(
              height: 64,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                itemCount: Prayer.values.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final p = Prayer.values[i];
                  final sel = p == _prayer;
                  final m = s.modes[p.index];
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    decoration: BoxDecoration(
                      color: sel ? c.gold.withValues(alpha: 0.16) : c.card,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: sel ? c.gold.withValues(alpha: 0.7) : c.cardBorder),
                    ),
                    child: Material(
                      type: MaterialType.transparency,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(24),
                        onTap: () => _select(p),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Row(children: [
                            Text(
                              p.label,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: sel ? c.gold : Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Icon(m.icon,
                                size: 16,
                                color: m == AlertMode.off ? c.muted : c.emerald),
                          ]),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),

          // ------------------------------------------------ prayer card
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            sliver: SliverToBoxAdapter(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                transitionBuilder: (ch, a) => FadeTransition(
                  opacity: a,
                  child: SlideTransition(
                    position: Tween(begin: const Offset(0.04, 0), end: Offset.zero).animate(a),
                    child: ch,
                  ),
                ),
                child: _PrayerHeader(
                  key: ValueKey(_prayer),
                  prayer: _prayer,
                  time: today[_prayer],
                  use24h: s.use24h,
                  mode: mode,
                  soundTitle: catalog.byId(selectedId).label,
                ),
              ),
            ),
          ),

          // ------------------------------------------------ alert type
          const SliverToBoxAdapter(child: _Heading('Alert')),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            sliver: SliverToBoxAdapter(
              child: Row(children: [
                for (final m in AlertMode.values)
                  Expanded(
                    child: _ModeCard(
                      mode: m,
                      selected: m == mode,
                      onTap: () {
                        Haptics.tap();
                        ref.read(settingsProvider.notifier).setPrayerMode(_prayer, m);
                      },
                    ),
                  ),
              ]),
            ),
          ),

          // ------------------------------------------------ muezzin list
          if (mode == AlertMode.athan) ...[
            SliverToBoxAdapter(
              child: _Heading(
                'Muezzin',
                trailing: _prayer == Prayer.fajr
                    ? null
                    : TextButton.icon(
                        onPressed: () => _applyToAll(selectedId, catalog),
                        icon: const Icon(Icons.done_all_rounded, size: 18),
                        label: const Text('Apply to all'),
                      ),
              ),
            ),
            if (hasShorts)
              SliverToBoxAdapter(
                child: _LengthSwitch(
                  short: showShort,
                  onChanged: (v) {
                    Haptics.tap();
                    setState(() => _short = v);
                  },
                ),
              ),
            if (showShort)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 2, 24, 0),
                  child: Text(
                    'Just the first two takbeers, "Allahu akbar, Allahu akbar". About 10 to 25 seconds.',
                    style: TextStyle(color: c.muted, fontSize: 12.5, height: 1.4),
                  ),
                ),
              )
            else
            SliverToBoxAdapter(
              child: SizedBox(
                height: 40,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: filters.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, i) => ChoiceChip(
                    label: Text(filters[i]),
                    selected: _filter == filters[i],
                    showCheckmark: false,
                    onSelected: (_) {
                      Haptics.tap();
                      setState(() => _filter = filters[i]);
                    },
                  ),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              sliver: SliverList.builder(
                itemCount: sounds.length,
                itemBuilder: (_, i) {
                  final x = sounds[i];
                  return _SoundRow(
                    sound: x,
                    selected: x.id == selectedId,
                    playing: playing == x.id,
                    onPlay: () => _togglePreview(x.id, playing),
                    onSelect: () => _choose(x),
                  );
                },
              ),
            ),
          ] else
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
                child: Text(
                  mode == AlertMode.notify
                      ? 'You\'ll get a notification with the default sound at ${_prayer.label} time.'
                      : 'No alert for ${_prayer.label}. It still shows in the app and widgets.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: c.muted, height: 1.4),
                ),
              ),
            ),

          // Credits and licences now live in Settings → Recording credits.
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }
}

// ================================================================ pieces

class _Heading extends StatelessWidget {
  const _Heading(this.text, {this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 22, 12, 8),
        child: Row(children: [
          Expanded(
            child: Text(text.toUpperCase(),
                style: TextStyle(
                  color: context.waqt.muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.1,
                )),
          ),
          if (trailing != null) trailing!,
        ]),
      );
}

/// Full Athan / Short (takbeer) switch above the muezzin list.
class _LengthSwitch extends StatelessWidget {
  const _LengthSwitch({required this.short, required this.onChanged});
  final bool short;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    Widget seg(bool value, IconData icon, String label, String sub) {
      final sel = value == short;
      return Expanded(
        child: Semantics(
          button: true,
          selected: sel,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onChanged(value),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
              decoration: BoxDecoration(
                color: sel ? c.gold.withValues(alpha: 0.16) : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(icon, size: 18, color: sel ? c.gold : c.muted),
                const SizedBox(width: 8),
                Flexible(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: sel ? c.gold : null,
                        )),
                    Text(sub,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: c.muted,
                        )),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: c.cardBorder),
        ),
        child: Row(children: [
          seg(false, Icons.graphic_eq_rounded, 'Full Athan', '2 to 4 min'),
          seg(true, Icons.timer_outlined, 'Short · Takbeer', '10 to 25 s'),
        ]),
      ),
    );
  }
}

class _PrayerHeader extends StatelessWidget {
  const _PrayerHeader({
    super.key,
    required this.prayer,
    required this.time,
    required this.use24h,
    required this.mode,
    required this.soundTitle,
  });

  final Prayer prayer;
  final DateTime? time;
  final bool use24h;
  final AlertMode mode;
  final String soundTitle;

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    final t = Theme.of(context).textTheme;
    final summary = switch (mode) {
      AlertMode.athan => soundTitle,
      AlertMode.notify => 'Notification only',
      AlertMode.off => 'No alert',
    };
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: c.cardBorder),
      ),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
              Text(prayer.label, style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(width: 10),
              Text(prayer.arabic, style: TextStyle(color: c.gold, fontSize: 17)),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              Icon(mode.icon, size: 16, color: mode == AlertMode.off ? c.muted : c.emerald),
              const SizedBox(width: 6),
              Flexible(
                child: Text(summary,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.muted)),
              ),
            ]),
          ]),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('Today', style: TextStyle(color: c.muted, fontSize: 12)),
          Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
            Text(
              formatTime(time, use24h: use24h),
              style: t.headlineMedium?.copyWith(
                fontWeight: FontWeight.w300,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            if (!use24h) ...[
              const SizedBox(width: 4),
              Text(amPm(time), style: TextStyle(color: c.muted, fontSize: 12)),
            ],
          ]),
        ]),
      ]),
    );
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({required this.mode, required this.selected, required this.onTap});
  final AlertMode mode;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    final tint = mode == AlertMode.off ? c.muted : (mode == AlertMode.athan ? c.gold : c.emerald);
    final sub = switch (mode) {
      AlertMode.athan => 'Full Athan',
      AlertMode.notify => 'Short sound',
      AlertMode.off => 'Silent',
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: selected ? tint.withValues(alpha: 0.14) : c.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? tint : c.cardBorder, width: selected ? 1.6 : 1),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
              child: Column(children: [
                Icon(mode.icon, color: selected ? tint : c.muted, size: 26),
                const SizedBox(height: 8),
                Text(mode == AlertMode.notify ? 'Notify' : mode.label,
                    style: TextStyle(fontWeight: FontWeight.w700, color: selected ? tint : null)),
                const SizedBox(height: 2),
                Text(sub, style: TextStyle(color: c.muted, fontSize: 11.5)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _SoundRow extends StatelessWidget {
  const _SoundRow({
    required this.sound,
    required this.selected,
    required this.playing,
    required this.onPlay,
    required this.onSelect,
  });

  final AthanSound sound;
  final bool selected;
  final bool playing;
  final VoidCallback onPlay;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    final sub = [sound.region, sound.durationLabel].where((x) => x.isNotEmpty).join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: selected ? c.gold.withValues(alpha: 0.10) : c.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: selected ? c.gold.withValues(alpha: 0.7) : c.cardBorder, width: selected ? 1.4 : 1),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onSelect,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 6, 14, 6),
              child: Row(children: [
                IconButton(
                  tooltip: playing ? 'Stop' : 'Preview',
                  onPressed: onPlay,
                  icon: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: c.gold.withValues(alpha: playing ? 0.22 : 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(playing ? Icons.stop_rounded : Icons.play_arrow_rounded, color: c.gold, size: 24),
                  ),
                ),
                const SizedBox(width: 2),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Flexible(
                        child: Text(sound.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontWeight: selected ? FontWeight.w700 : FontWeight.w600)),
                      ),
                      if (sound.fajr) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(
                            color: c.emerald.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text('FAJR', style: TextStyle(color: c.emerald, fontSize: 10, fontWeight: FontWeight.w700)),
                        ),
                      ],
                    ]),
                    if (sub.isNotEmpty)
                      Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.muted, fontSize: 12.5)),
                  ]),
                ),
                if (playing) ...[SoundBars(color: c.gold, size: 18), const SizedBox(width: 10)],
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  transitionBuilder: (ch, a) => ScaleTransition(scale: a, child: ch),
                  child: selected
                      ? Icon(Icons.check_circle_rounded, key: const ValueKey('on'), color: c.gold)
                      : Icon(Icons.radio_button_unchecked_rounded, key: const ValueKey('off'), color: c.cardBorder),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Floating mini-player while a preview is playing.
class _MiniPlayer extends StatelessWidget {
  const _MiniPlayer({required this.playingTitle, required this.onStop});
  final String? playingTitle;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    return AnimatedSize(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      child: playingTitle == null
          ? const SizedBox(width: double.infinity)
          : SafeArea(
              top: false,
              child: Container(
                margin: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                padding: const EdgeInsets.fromLTRB(16, 8, 6, 8),
                decoration: BoxDecoration(
                  color: c.card,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: Color.lerp(c.cardBorder, c.gold, 0.3)!),
                ),
                child: Row(children: [
                  SoundBars(color: c.gold, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text('Now playing', style: TextStyle(color: c.muted, fontSize: 11)),
                      Text(playingTitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                    ]),
                  ),
                  IconButton(
                    onPressed: onStop,
                    tooltip: 'Stop',
                    icon: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(color: c.gold.withValues(alpha: 0.18), shape: BoxShape.circle),
                      child: Icon(Icons.stop_rounded, color: c.gold),
                    ),
                  ),
                ]),
              ),
            ),
    );
  }
}

/// Small animated equalizer shown while an Athan is playing.
class SoundBars extends StatefulWidget {
  const SoundBars({super.key, required this.color, this.size = 18});
  final Color color;
  final double size;

  @override
  State<SoundBars> createState() => _SoundBarsState();
}

class _SoundBarsState extends State<SoundBars> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        width: widget.size,
        height: widget.size,
        child: RepaintBoundary(child: CustomPaint(painter: _BarsPainter(_c, widget.color))),
      );
}

class _BarsPainter extends CustomPainter {
  _BarsPainter(this.anim, this.color) : super(repaint: anim);
  final Animation<double> anim;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const n = 4;
    final w = size.width / (n * 2 - 1);
    final p = Paint()..color = color;
    for (var i = 0; i < n; i++) {
      final h = size.height * (0.3 + 0.7 * (0.5 + 0.5 * math.sin(anim.value * 2 * math.pi + i * 1.3)));
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(i * 2 * w, size.height - h, w, h), Radius.circular(w / 2)),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) => old.color != color;
}
