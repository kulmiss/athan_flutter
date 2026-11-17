import 'dart:math' as math;

// ignore: deprecated_member_use (moved to package:material_ui; see README, Flutter version)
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
import '../home/home_v3.dart' show prayerIcon;
import '../../l10n/tr.dart';

/// Athan page: one card per prayer.
///   Each card: prayer name, Arabic, time · Athan / Notify / Off ·
///   that prayer's muezzin (▶ to listen, tap to change).
/// Changing a muezzin opens a sheet: Full / Short, the list of voices
/// (tap to choose, ▶ to listen) and "Apply to all".
/// Previews play in-app with no notification. Older designs are in backup/.
class AthanScreen extends ConsumerStatefulWidget {
  const AthanScreen({super.key});

  @override
  ConsumerState<AthanScreen> createState() => _AthanScreenState();
}

/// The Fajr recording of the same muezzin, if there is one.
String _fajrVersionOf(String id, AthanCatalog cat) {
  if (!id.startsWith('athan_') || id.startsWith('athan_short_') || id.startsWith('athan_fajr_')) return id;
  var name = id.replaceFirst('athan_', '');
  if (name.startsWith('doha_')) name = 'doha';
  final f = 'athan_fajr_$name';
  return cat.sounds.any((s) => s.id == f) ? f : id;
}

Future<void> _preview(BuildContext context, String id, String? playing, Prayer p) async {
  Haptics.light();
  if (playing == id) {
    await NativeBridge.stopSound();
  } else if (!await NativeBridge.previewSound(id, p.index) && context.mounted) {
    showToast(context, tr('athan_preview_failed'));
  }
}

class _AthanScreenState extends ConsumerState<AthanScreen> {
  @override
  void dispose() {
    NativeBridge.stopSound();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider);
    final today = ref.watch(todayScheduleProvider);
    final cat = ref.watch(athanCatalogProvider).value ?? const AthanCatalog([]);
    final player = ref.watch(playerStateProvider).value;
    final playing = player?.playing == true ? player?.sound : null;
    final next = ref.watch(prayerMomentProvider);

    final c = context.waqt;
    final athanCount = [for (final p in Prayer.values) if (p != Prayer.sunrise && s.modes[p.index] == AlertMode.athan) p].length;

    return Scaffold(
      appBar: AppBar(title: Text(tr('set_athan'))),
      bottomNavigationBar: _NowPlaying(
        title: playing == null ? null : cat.byId(playing).title,
        onStop: () {
          Haptics.light();
          NativeBridge.stopSound();
        },
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 2, 6, 16),
            child: Text(
              athanCount == 0
                  ? tr('athan_none_hint')
                  : tr('athan_count_hint', {'n': athanCount}),
              style: TextStyle(color: c.muted, height: 1.35),
            ),
          ),
          _SoundCard(
            volume: s.athanVolume,
            fadeIn: s.athanFadeIn,
            onVolume: (v) => ref.read(settingsProvider.notifier).update((x) => x.copyWith(athanVolume: v)),
            onFadeIn: (v) {
              Haptics.tap();
              ref.read(settingsProvider.notifier).update((x) => x.copyWith(athanFadeIn: v));
            },
            onTest: () => _preview(context, s.sounds[Prayer.dhuhr.index], playing, Prayer.dhuhr),
            testing: playing != null,
          ),
          const SizedBox(height: 16),
          for (final p in Prayer.values) ...[
            _PrayerCard(
              prayer: p,
              time: today[p],
              use24h: s.use24h,
              isNext: !next.nextIsTomorrow && next.next == p,
              mode: s.modes[p.index],
              sound: cat.byId(s.sounds[p.index]),
              playing: playing == s.sounds[p.index],
              onMode: (m) {
                Haptics.tap();
                ref.read(settingsProvider.notifier).setPrayerMode(p, m);
              },
              onPlay: () => _preview(context, s.sounds[p.index], playing, p),
              onChange: () => _VoiceSheet.show(context, p),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

// ================================================================ pieces

/// Athan volume (relative to the alarm volume) and fade-in.
class _SoundCard extends StatelessWidget {
  const _SoundCard({
    required this.volume,
    required this.fadeIn,
    required this.onVolume,
    required this.onFadeIn,
    required this.onTest,
    required this.testing,
  });

  final double volume;
  final bool fadeIn;
  final ValueChanged<double> onVolume;
  final ValueChanged<bool> onFadeIn;
  final VoidCallback onTest;
  final bool testing;

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 8, 6),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: c.cardBorder),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(tr('athan_volume'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
          Text(Tr.digits('${(volume * 100).round()}%'), style: TextStyle(color: c.gold, fontWeight: FontWeight.w700)),
          IconButton(
            tooltip: testing ? tr('common_stop') : tr('common_listen'),
            onPressed: onTest,
            icon: Icon(testing ? Icons.stop_rounded : Icons.play_arrow_rounded, color: c.gold),
          ),
        ]),
        Row(children: [
          Icon(Icons.volume_mute_rounded, size: 18, color: c.muted),
          Expanded(
            child: Slider(
              value: volume.clamp(0.1, 1.0),
              min: 0.1,
              max: 1.0,
              divisions: 9,
              activeColor: c.gold,
              onChanged: onVolume,
              onChangeEnd: (_) => Haptics.tap(),
            ),
          ),
          Icon(Icons.volume_up_rounded, size: 18, color: c.muted),
          const SizedBox(width: 8),
        ]),
        Padding(
          padding: const EdgeInsetsDirectional.only(end: 8),
          child: Text(tr('athan_volume_hint'), style: TextStyle(color: c.muted, fontSize: 12)),
        ),
        Divider(height: 20, color: c.cardBorder),
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr('athan_fade'), style: const TextStyle(fontWeight: FontWeight.w600)),
              Text(tr('athan_fade_sub'), style: TextStyle(color: c.muted, fontSize: 12.5)),
            ]),
          ),
          Switch(value: fadeIn, onChanged: onFadeIn),
        ]),
        const SizedBox(height: 4),
      ]),
    );
  }
}

class _PrayerCard extends StatelessWidget {
  const _PrayerCard({
    required this.prayer,
    required this.time,
    required this.use24h,
    required this.isNext,
    required this.mode,
    required this.sound,
    required this.playing,
    required this.onMode,
    required this.onPlay,
    required this.onChange,
  });

  final Prayer prayer;
  final DateTime? time;
  final bool use24h;
  final bool isNext;
  final AlertMode mode;
  final AthanSound sound;
  final bool playing;
  final ValueChanged<AlertMode> onMode;
  final VoidCallback onPlay;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    final ink = Theme.of(context).colorScheme.onSurface;
    final off = mode == AlertMode.off;
    final compact = prayer == Prayer.sunrise; // not a prayer: smaller card
    final when = time == null ? '' : _until(time!);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: isNext ? c.gold.withValues(alpha: 0.65) : c.cardBorder, width: isNext ? 1.4 : 1),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // ---------------------------------------------- header
        Padding(
          padding: EdgeInsetsDirectional.fromSTEB(14, compact ? 10 : 14, 16, compact ? 10 : 12),
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 200),
            opacity: off ? 0.55 : 1,
            child: Row(children: [
              Container(
                width: compact ? 34 : 42,
                height: compact ? 34 : 42,
                decoration: BoxDecoration(
                  color: (isNext ? c.gold : c.muted).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(prayerIcon(prayer), size: compact ? 18 : 21, color: isNext ? c.gold : ink.withValues(alpha: 0.8)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                    Flexible(
                      child: Text(prayer.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: compact ? 15.5 : 18, fontWeight: FontWeight.w700)),
                    ),
                    const SizedBox(width: 8),
                    Text(prayer.arabic, style: TextStyle(color: c.gold, fontSize: compact ? 13 : 14.5)),
                  ]),
                  if (!compact)
                    Text(isNext ? tr('athan_next_when', {'when': when}) : when,
                        style: TextStyle(
                          color: isNext ? c.gold : c.muted,
                          fontSize: 12.5,
                          fontWeight: isNext ? FontWeight.w600 : FontWeight.w400,
                        )),
                ]),
              ),
              Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                Text(formatTime(time, use24h: use24h),
                    style: TextStyle(
                      fontSize: compact ? 17 : 22,
                      fontWeight: FontWeight.w300,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    )),
                if (!use24h) ...[
                  const SizedBox(width: 3),
                  Text(amPm(time), style: TextStyle(color: c.muted, fontSize: 11, fontWeight: FontWeight.w600)),
                ],
              ]),
            ]),
          ),
        ),

        // ---------------------------------------------- alert choice
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: _ModeChoice(mode: mode, onChanged: onMode),
        ),

        // ---------------------------------------------- muezzin
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: mode != AlertMode.athan
              ? const SizedBox(width: double.infinity)
              : Column(children: [
                  Divider(height: 1, color: c.cardBorder),
                  InkWell(
                    borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
                    onTap: () {
                      Haptics.tap();
                      onChange();
                    },
                    child: Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(6, 6, 10, 6),
                      child: Row(children: [
                        _PlayButton(playing: playing, onTap: onPlay),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(sound.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w600)),
                            Text(
                              [sound.short ? tr('athan_short') : tr('athan_full'), Tr.digits(sound.durationLabel), if (sound.fajr) tr('athan_fajr_version')]
                                  .where((e) => e.isNotEmpty)
                                  .join(' · '),
                              style: TextStyle(color: c.muted, fontSize: 12),
                            ),
                          ]),
                        ),
                        Icon(Icons.chevron_right_rounded, color: c.muted),
                      ]),
                    ),
                  ),
                ]),
        ),
      ]),
    );
  }

  static String _until(DateTime t) {
    final d = t.difference(DateTime.now());
    if (d.isNegative) return tr('athan_passed');
    final mins = (d.inSeconds / 60).ceil();
    final h = mins ~/ 60, m = mins % 60;
    return h > 0 ? tr('common_in_hm', {'h': h, 'm': m}) : tr('common_in_m', {'m': m});
  }
}

/// Three-way choice in one rounded track: Athan / Notify / Off, each with its
/// own colour so the state reads at a glance.
class _ModeChoice extends StatelessWidget {
  const _ModeChoice({required this.mode, required this.onChanged});
  final AlertMode mode;
  final ValueChanged<AlertMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    Color tint(AlertMode m) => switch (m) {
          AlertMode.athan => c.emerald,
          AlertMode.notify => c.gold,
          AlertMode.off => c.muted,
        };
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.cardBorder),
      ),
      child: Row(children: [
        for (final m in AlertMode.values)
          Expanded(
            child: Semantics(
              button: true,
              selected: m == mode,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(m),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  decoration: BoxDecoration(
                    color: m == mode ? tint(m).withValues(alpha: 0.16) : Colors.transparent,
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: m == mode ? tint(m).withValues(alpha: 0.55) : Colors.transparent),
                  ),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(m.icon, size: 16, color: m == mode ? tint(m) : c.muted),
                    const SizedBox(width: 6),
                    // Shrinks a little instead of overflowing (long words, large text).
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(m == AlertMode.notify ? tr('mode_notify_short') : m.label,
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: m == mode ? FontWeight.w700 : FontWeight.w500,
                              color: m == mode ? tint(m) : c.muted,
                            )),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.playing, required this.onTap});
  final bool playing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    return IconButton(
      tooltip: playing ? tr('common_stop') : tr('common_listen'),
      onPressed: onTap,
      icon: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(color: c.gold.withValues(alpha: playing ? 0.24 : 0.14), shape: BoxShape.circle),
        alignment: Alignment.center,
        child: playing ? SoundBars(color: c.gold, size: 16) : Icon(Icons.play_arrow_rounded, color: c.gold, size: 22),
      ),
    );
  }
}

/// Choose the muezzin for one prayer: Full / Short, then the list.
/// Tap a voice to choose it (saved at once), ▶ to listen.
class _VoiceSheet extends ConsumerStatefulWidget {
  const _VoiceSheet(this.prayer);
  final Prayer prayer;

  static Future<void> show(BuildContext context, Prayer p) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => _VoiceSheet(p),
    );
    NativeBridge.stopSound();
  }

  @override
  ConsumerState<_VoiceSheet> createState() => _VoiceSheetState();
}

class _VoiceSheetState extends ConsumerState<_VoiceSheet> {
  bool? _short;

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider);
    final cat = ref.watch(athanCatalogProvider).value ?? const AthanCatalog([]);
    final player = ref.watch(playerStateProvider).value;
    final playing = player?.playing == true ? player?.sound : null;
    final c = context.waqt;
    final p = widget.prayer;
    final chosen = s.sounds[p.index];
    final short = cat.shorts.isNotEmpty && (_short ?? cat.byId(chosen).short);

    final voices = short ? [...cat.shorts] : [...cat.full];
    if (p == Prayer.fajr) {
      voices.sort((a, b) => (b.fajr ? 1 : 0).compareTo(a.fajr ? 1 : 0)); // Fajr recordings first
    } else if (!short) {
      voices.removeWhere((x) => x.fajr); // Fajr recordings only make sense for Fajr
    }

    void choose(AthanSound x) {
      Haptics.success();
      ref.read(settingsProvider.notifier).setSound(p, x.id);
    }

    void useForAll() {
      Haptics.success();
      ref.read(settingsProvider.notifier).update((x) {
        final next = [...x.sounds];
        for (final q in Prayer.values) {
          next[q.index] = q == Prayer.fajr ? _fajrVersionOf(chosen, cat) : chosen;
        }
        return x.copyWith(sounds: next);
      });
      Navigator.of(context).pop();
      showToast(context, tr('athan_for_all', {'name': cat.byId(chosen).title}), icon: Icons.done_all_rounded);
    }

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (_, scroll) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(tr('athan_for_prayer', {'prayer': p.label}), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            if (cat.shorts.isNotEmpty)
              SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: false, label: Text(tr('athan_full_athan'))),
                  ButtonSegment(value: true, label: Text(tr('athan_short'))),
                ],
                selected: {short},
                onSelectionChanged: (v) {
                  Haptics.tap();
                  setState(() => _short = v.first);
                },
              ),
            if (short)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(tr('athan_short_hint'),
                    style: TextStyle(color: c.muted, fontSize: 12.5)),
              ),
          ]),
        ),
        Expanded(
          child: ListView.separated(
            controller: scroll,
            padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 16, 12),
            itemCount: voices.length,
            separatorBuilder: (_, _) => Divider(height: 1, indent: 56, color: c.cardBorder),
            itemBuilder: (_, i) {
              final x = voices[i];
              final sel = x.id == chosen;
              final sub = [x.region, Tr.digits(x.durationLabel), if (x.fajr) tr('prayer_fajr')].where((e) => e.isNotEmpty).join(' · ');
              return InkWell(
                onTap: () => choose(x),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(children: [
                    _PlayButton(playing: playing == x.id, onTap: () => _preview(context, x.id, playing, p)),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(x.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontWeight: FontWeight.w600, color: sel ? c.gold : null)),
                        if (sub.isNotEmpty)
                          Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.muted, fontSize: 12.5)),
                      ]),
                    ),
                    Icon(sel ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                        color: sel ? c.gold : c.cardBorder),
                  ]),
                ),
              );
            },
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Row(children: [
              Expanded(
                child: OutlinedButton(onPressed: useForAll, child: Text(tr('athan_apply_all'))),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: c.gold, foregroundColor: const Color(0xFF1B1405)),
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(tr('common_done')),
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// Slim bar at the bottom while a preview plays.
class _NowPlaying extends StatelessWidget {
  const _NowPlaying({required this.title, required this.onStop});
  final String? title;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      child: title == null
          ? const SizedBox(width: double.infinity)
          : Container(
              decoration: BoxDecoration(color: c.card, border: Border(top: BorderSide(color: c.cardBorder))),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(20, 4, 8, 4),
                  child: Row(children: [
                    SoundBars(color: c.gold, size: 16),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(tr('athan_listening', {'name': title!}),
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                    ),
                    TextButton.icon(onPressed: onStop, icon: const Icon(Icons.stop_rounded), label: Text(tr('common_stop'))),
                  ]),
                ),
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
