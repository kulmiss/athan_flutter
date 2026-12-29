// ignore: deprecated_member_use (moved to package:material_ui; see README, Flutter version)
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/prayer/calculation_method.dart';
import '../../core/prayer/hijri.dart';
import '../../core/prayer/prayer_calculator.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/haptics.dart';
import '../../core/ui/perf.dart';
import '../../core/ui/widgets.dart';
import '../../core/website.dart';
import '../../data/athan_catalog.dart';
import '../../data/settings.dart';
import '../../state/providers.dart';
import '../timetable/timetable_screen.dart';
import '../../platform/native_bridge.dart';
import '../../platform/store.dart';
import 'athan_screen.dart';
import 'diagnostics_screen.dart';
import 'location_sheet.dart';
import 'reliability.dart';
import '../onboarding/language_screen.dart';
import '../home/daily_card.dart';
import '../../l10n/lang.dart';
import '../../l10n/tr.dart';

/// Settings, organised for clarity: one calm overview page where every row
/// says what it controls and shows its current value; details live one tap
/// deeper on small focused pages.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final status = ref.watch(reliabilityProvider).value;
    // Every item on the Reliability page, switches included.
    final issues = reliabilityPageIssues(status ?? ReliabilityStatus.unknown, s);
    final c = context.waqt;

    void push(Widget page) {
      Haptics.tap();
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    }

    final athanCount = [for (final p in Prayer.values) if (p != Prayer.sunrise && s.modes[p.index] == AlertMode.athan) p].length;
    final theme = switch (s.themeMode) {
      ThemeMode.system => tr('set_theme_system'),
      ThemeMode.light => tr('set_theme_light'),
      ThemeMode.dark => tr('set_theme_dark'),
    };

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 6, 6, 14),
            child: Text(tr('set_title'), style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
          ),

          // ------------------------------------------------ summary
          _SummaryCard(
            location: s.location?.label.split(',').first ?? tr('set_location_set'),
            method: s.method.title,
            hasLocation: s.location != null,
            issues: issues,
            onLocation: () => push(const _LocationPage()),
            onReliability: () => push(const _ReliabilityPage()),
          ),

          // ------------------------------------------------ most used
          _GroupLabel(tr('set_group_most')),
          _Section(children: [
            _NavRow(
              icon: Icons.palette_rounded,
              tint: const Color(0xFF4FB3D9),
              title: tr('set_appearance'),
              value: '$theme · ${s.use24h ? tr('set_24h_short') : tr('set_12h_short')}',
              onTap: () => push(const _AppearancePage()),
            ),
            _NavRow(
              icon: Icons.graphic_eq_rounded,
              tint: c.gold,
              title: tr('set_athan'),
              value: athanCount == 0
                  ? tr('set_athan_none')
                  : tr('set_athan_value', {'n': athanCount, 'vol': (s.athanVolume * 100).round()}),
              onTap: () => push(const AthanScreen()),
            ),
            _NavRow(
              icon: Icons.schedule_rounded,
              tint: const Color(0xFF6C8CFF),
              title: tr('set_times'),
              value: '${s.method.title.split(' (').first} · ${s.asrHanafi ? tr('set_asr_hanafi_short') : tr('set_asr_standard_short')}',
              onTap: () => push(const _TimesPage()),
            ),
            _NavRow(
              icon: Icons.notifications_rounded,
              tint: c.gold,
              title: tr('set_alerts'),
              value: [
                s.preReminder == 0 ? tr('set_reminder_none') : tr('set_reminder_before', {'n': s.preReminder}),
                s.keepAlive ? tr('set_sticky_on') : tr('set_sticky_off'),
              ].join(' · '),
              onTap: () => push(const _AlertsPage()),
            ),
            _NavRow(
              icon: Icons.do_not_disturb_on_rounded,
              tint: const Color(0xFFE27D9A),
              title: tr('set_silent'),
              value: s.silentEnabled ? tr('set_silent_on', {'n': s.silentDuration}) : tr('common_off'),
              onTap: () => push(const _SilentPage()),
            ),
          ]),

          // ------------------------------------------------ more
          _GroupLabel(tr('set_group_more')),
          _Section(children: [
            _NavRow(
              icon: Icons.translate_rounded,
              tint: const Color(0xFF3FCBA6),
              title: tr('set_language'),
              value: s.language == 'system' || s.language.isEmpty
                  ? '${tr('set_language_phone')} · ${s.appLang.nativeName}'
                  : s.appLang.nativeName,
              onTap: () => push(const _LanguagePage()),
            ),
            _NavRow(
              icon: Icons.menu_book_rounded,
              tint: c.emerald,
              title: tr('set_daily'),
              value: s.showDaily ? tr('set_daily_on') : tr('set_daily_off'),
              onTap: () => push(const _DailyPage()),
            ),
            _NavRow(
              icon: Icons.shield_outlined,
              tint: const Color(0xFF6C8CFF),
              title: tr('set_data'),
              value: _dataSummary(s),
              onTap: () => push(const _DataPage()),
            ),
            _NavRow(
              icon: Icons.calendar_month_rounded,
              tint: const Color(0xFF4FB3D9),
              title: tr('set_timetable'),
              value: tr('set_timetable_value'),
              onTap: () {
                Haptics.tap();
                TimetableScreen.open(context);
              },
            ),
            _NavRow(
              icon: Icons.nightlight_round,
              tint: const Color(0xFFB07CFF),
              title: tr('set_ramadan'),
              value: switch (s.ramadanMode) {
                1 => tr('set_ramadan_always'),
                2 => tr('common_off'),
                _ => tr('set_ramadan_auto'),
              },
              onTap: () => push(const _RamadanPage()),
            ),
            _NavRow(
              icon: Icons.verified_user_rounded,
              tint: issues == 0 ? c.emerald : c.gold,
              title: tr('set_reliability'),
              value: issues == 0 ? tr('set_all_good') : tr('set_to_fix', {'n': issues}),
              badge: issues > 0,
              onTap: () => push(const _ReliabilityPage()),
            ),
            _NavRow(
              icon: Icons.info_outline_rounded,
              tint: c.muted,
              title: tr('set_about'),
              value: tr('set_about_value'),
              onTap: () => push(const _AboutPage()),
            ),
          ]),

          const SizedBox(height: 24),
          Text(
            tr('set_footer'),
            textAlign: TextAlign.center,
            style: TextStyle(color: c.muted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

/// Top of Settings: where you are, how times are calculated, and whether
/// the Athan is guaranteed to sound.
class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.location,
    required this.method,
    required this.hasLocation,
    required this.issues,
    required this.onLocation,
    required this.onReliability,
  });

  final String location;
  final String method;
  final bool hasLocation;
  final int issues;
  final VoidCallback onLocation;
  final VoidCallback onReliability;

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    final ok = issues == 0;
    return SoftCard(
      padding: EdgeInsets.zero,
      onTap: onLocation,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(14, 14, 12, 14),
        child: Row(children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: c.emerald.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(14)),
            child: Icon(hasLocation ? Icons.place_rounded : Icons.add_location_alt_rounded, color: c.emerald),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(location,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(method, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.muted, fontSize: 13)),
            ]),
          ),
          const SizedBox(width: 8),
          // Reliability at a glance, icon only: green shield = all good,
          // gold warning shield = something to fix. Screen readers hear the words.
          Semantics(
            container: true, // its own item for screen readers, not merged into the card
            button: true,
            label: ok ? tr('set_reliable') : tr('set_to_fix', {'n': issues}),
            excludeSemantics: true,
            child: Material(
              key: const ValueKey('reliability_badge'),
              color: (ok ? c.emerald : c.gold).withValues(alpha: 0.15),
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onReliability,
                child: Padding(
                  padding: const EdgeInsets.all(9),
                  child: Icon(ok ? Icons.verified_user_rounded : Icons.gpp_maybe_rounded,
                      size: 22, color: ok ? c.emerald : c.gold),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(10, 22, 10, 8),
        child: Text(
          text.toUpperCase(),
          style: TextStyle(color: context.waqt.muted, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.1),
        ),
      );
}

// =================================================================== pages

class _LocationPage extends ConsumerWidget {
  const _LocationPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);
    final c = context.waqt;
    return _Page(title: tr('set_location'), children: [
      _Section(children: [
        ListTile(
          leading: Icon(Icons.place_rounded, color: c.emerald),
          title: Text(s.location?.label ?? tr('set_location_not_set')),
          subtitle: Text(s.location == null ? tr('set_location_makkah') : tr('set_tap_change')),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => LocationSheet.show(context),
        ),
      ]),
      _Hint(tr('set_location_hint')),
      _Section(children: [
        _SwitchRow(
          title: tr('set_auto_location'),
          subtitle: tr('set_auto_location_sub'),
          value: s.autoLocation,
          onChanged: (v) => n.update((x) => x.copyWith(autoLocation: v)),
        ),
        _SwitchRow(
          title: tr('set_travel'),
          subtitle: tr('set_travel_sub'),
          value: s.travelMode,
          onChanged: s.autoLocation ? (v) => n.update((x) => x.copyWith(travelMode: v)) : null,
        ),
      ]),
    ]);
  }
}

class _TimesPage extends ConsumerWidget {
  const _TimesPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);
    return _Page(title: tr('set_times'), children: [
      _Section(children: [
        ListTile(
          title: Text(tr('set_method')),
          subtitle: Text(s.method.title),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () async {
            final m = await _pick<CalculationMethod>(
              context,
              title: tr('set_method'),
              values: CalculationMethod.values,
              selected: s.method,
              label: (m) => m.title,
              sub: (m) => m.region,
            );
            if (m != null) n.update((x) => x.copyWith(method: m, methodChosen: true));
          },
        ),
        if (s.method == CalculationMethod.ummAlQura)
          _SwitchRow(
            title: tr('set_isha120'),
            subtitle: tr('set_isha120_sub'),
            value: s.ramadanIsha120,
            onChanged: (v) => n.update((x) => x.copyWith(ramadanIsha120: v)),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(tr('set_asr_time'), style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: false, label: Text(tr('set_asr_standard'))),
                ButtonSegment(value: true, label: Text(tr('set_asr_hanafi'))),
              ],
              selected: {s.asrHanafi},
              onSelectionChanged: (v) {
                Haptics.tap();
                n.update((x) => x.copyWith(asrHanafi: v.first));
              },
            ),
            const SizedBox(height: 6),
            Text(
              s.asrHanafi
                  ? tr('set_asr_hanafi_hint')
                  : tr('set_asr_standard_hint'),
              style: TextStyle(color: context.waqt.muted, fontSize: 12.5, height: 1.35),
            ),
          ]),
        ),
      ]),
      _Hint(tr('set_method_hint')),
      _Label(tr('set_finetune')),
      _Section(children: [
        for (final p in Prayer.values)
          _Stepper(
            label: p.label,
            value: s.offsets[p.index],
            onChanged: (v) {
              Haptics.tap();
              n.setOffset(p, v);
            },
          ),
      ]),
      _Label(tr('set_far_north')),
      _Section(children: [
        ListTile(
          title: Text(tr('set_highlat')),
          subtitle: Text(_highLatLabel(s.highLat)),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () async {
            final r = await _pick<HighLatitudeRule>(
              context,
              title: tr('set_highlat'),
              values: HighLatitudeRule.values,
              selected: s.highLat,
              label: _highLatLabel,
              sub: (r) => switch (r) {
                HighLatitudeRule.middleOfNight => tr('set_highlat_mid_sub'),
                HighLatitudeRule.seventhOfNight => tr('set_highlat_7th_sub'),
                HighLatitudeRule.twilightAngle => tr('set_highlat_angle_sub'),
              },
            );
            if (r != null) n.update((x) => x.copyWith(highLat: r));
          },
        ),
      ]),
      _Label(tr('set_hijri')),
      const _HijriCard(),
    ]);
  }
}

class _AlertsPage extends ConsumerWidget {
  const _AlertsPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);
    return _Page(title: tr('set_alerts'), children: [
      _Section(children: [
        ListTile(
          title: Text(tr('set_reminder')),
          subtitle: Text(s.preReminder == 0 ? tr('common_off') : tr('set_minutes_before', {'n': s.preReminder})),
          trailing: DropdownButton<int>(
            value: s.preReminder,
            underline: const SizedBox.shrink(),
            // A saved value that is not in the list (older options, a damaged file) is
            // listed too: DropdownButton throws when its value is not one of its items.
            items: ({0, 5, 10, 15, 20, 30, s.preReminder}.toList()..sort())
                .map((m) => DropdownMenuItem(value: m, child: Text(m == 0 ? tr('common_off') : tr('common_min', {'n': m}))))
                .toList(),
            onChanged: (v) {
              Haptics.tap();
              n.update((x) => x.copyWith(preReminder: v ?? 0));
            },
          ),
        ),
        _SwitchRow(
          title: tr('set_when_silent'),
          subtitle: tr('set_when_silent_sub'),
          value: s.athanWhenSilent,
          onChanged: (v) => n.update((x) => x.copyWith(athanWhenSilent: v)),
        ),
      ]),
      _Label(tr('set_sticky')),
      _Section(children: [
        _SwitchRow(
          title: tr('set_sticky_title'),
          subtitle: tr('set_sticky_sub'),
          value: s.keepAlive,
          onChanged: (v) => n.update((x) => x.copyWith(keepAlive: v)),
        ),
      ]),
      _Hint(tr('set_sticky_hint')),
    ]);
  }
}

/// Ramadan: Suhoor reminder before Imsak and an Iftar alert at Maghrib.
class _RamadanPage extends ConsumerWidget {
  const _RamadanPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);
    final off = s.ramadanMode == 2;
    return _Page(title: tr('set_ramadan'), children: [
      _Section(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(tr('set_ramadan_alerts'), style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            SegmentedButton<int>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: 0, label: Text(tr('set_ramadan_automatic'))),
                ButtonSegment(value: 1, label: Text(tr('set_ramadan_always_short'))),
                ButtonSegment(value: 2, label: Text(tr('common_off'))),
              ],
              selected: {s.ramadanMode},
              onSelectionChanged: (v) {
                Haptics.tap();
                n.update((x) => x.copyWith(ramadanMode: v.first));
              },
            ),
            const SizedBox(height: 6),
            Text(
              switch (s.ramadanMode) {
                1 => tr('set_ramadan_always_hint'),
                2 => tr('set_ramadan_off_hint'),
                _ => tr('set_ramadan_auto_hint'),
              },
              style: TextStyle(color: context.waqt.muted, fontSize: 12.5),
            ),
          ]),
        ),
      ]),
      if (!off) ...[
        _Label(tr('set_suhoor')),
        _Section(children: [
          ListTile(
            title: Text(tr('set_suhoor_reminder')),
            subtitle: Text(s.suhoorMinutes == 0
                ? tr('common_off')
                : tr('set_before_imsak', {'n': s.suhoorMinutes})),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () async {
              final v = await _pick<int>(
                context,
                title: tr('set_suhoor_reminder'),
                values: const [0, 15, 30, 45, 60, 90],
                selected: s.suhoorMinutes,
                label: (m) => m == 0 ? tr('common_off') : tr('set_before_imsak', {'n': m}),
                sub: (_) => '',
              );
              if (v != null) n.update((x) => x.copyWith(suhoorMinutes: v));
            },
          ),
        ]),
        _Hint(tr('set_imsak_hint')),
        _Label(tr('set_iftar')),
        _Section(children: [
          _SwitchRow(
            title: tr('set_iftar_alert'),
            subtitle: tr('set_iftar_alert_sub'),
            value: s.iftarAlert,
            onChanged: (v) => n.update((x) => x.copyWith(iftarAlert: v)),
          ),
        ]),
      ],
    ]);
  }
}

/// Hijri date correction with a live preview (a block on the Prayer times page). Moon sighting differs by
/// country, so the calculated date can be a day or two off locally.
class _HijriCard extends ConsumerWidget {
  const _HijriCard();

  static const _min = -3;
  static const _max = 3;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);
    final c = context.waqt;
    final t = Theme.of(context).textTheme;
    final now = DateTime.now();
    final h = HijriDate.fromGregorian(now, adjustDays: s.hijriAdjust);
    final calculated = HijriDate.fromGregorian(now);
    final adj = s.hijriAdjust;

    void set(int v) {
      Haptics.tap();
      n.update((x) => x.copyWith(hijriAdjust: v.clamp(_min, _max)));
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // ---------------------------------------------- live preview
      SoftCard(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
        child: Column(children: [
          Text(tr('common_today'), style: TextStyle(color: c.muted, fontSize: 13)),
          const SizedBox(height: 4),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: Column(key: ValueKey(adj), children: [
              Text(h.dayMonth,
                  textAlign: TextAlign.center,
                  style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w700, color: c.gold)),
              Text(h.yearLabel, style: t.titleMedium?.copyWith(color: c.muted)),
            ]),
          ),
          const SizedBox(height: 18),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            IconButton.filledTonal(
              tooltip: tr('set_hijri_earlier'),
              onPressed: adj > _min ? () => set(adj - 1) : null,
              icon: const Icon(Icons.remove_rounded),
            ),
            SizedBox(
              width: 110,
              child: Column(children: [
                Text(Tr.digits(adj == 0 ? '0' : '${adj > 0 ? '+' : ''}$adj'),
                    style: t.headlineMedium?.copyWith(fontWeight: FontWeight.w300, fontFeatures: const [FontFeature.tabularFigures()])),
                Text(tr('set_days_word', {'n': adj.abs()}), style: TextStyle(color: c.muted, fontSize: 12.5)),
              ]),
            ),
            IconButton.filledTonal(
              tooltip: tr('set_hijri_later'),
              onPressed: adj < _max ? () => set(adj + 1) : null,
              icon: const Icon(Icons.add_rounded),
            ),
          ]),
          if (adj != 0) ...[
            const SizedBox(height: 8),
            TextButton(onPressed: () => set(0), child: Text(tr('set_hijri_reset'))),
          ],
        ]),
      ),
      _Hint(adj == 0
          ? tr('set_hijri_hint')
          : tr('set_hijri_calculated', {'date': calculated.label})),
      _Hint(tr('set_hijri_applies')),
    ]);
  }
}

class _SilentPage extends ConsumerWidget {
  const _SilentPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);
    return _Page(title: tr('set_silent'), children: [
      _Section(children: [
        _SwitchRow(
          title: tr('set_silent_title'),
          subtitle: tr('set_silent_sub'),
          value: s.silentEnabled,
          onChanged: (v) => n.update((x) => x.copyWith(silentEnabled: v)),
        ),
      ]),
      if (s.silentEnabled) ...[
        _Label(tr('set_silent_how')),
        _Section(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<bool>(
                segments: [
                  ButtonSegment(value: false, label: Text(tr('set_vibrate')), icon: const Icon(Icons.vibration_rounded)),
                  ButtonSegment(value: true, label: Text(tr('set_silent_mode')), icon: const Icon(Icons.volume_off_rounded)),
                ],
                selected: {s.silentFull},
                onSelectionChanged: (v) {
                  Haptics.tap();
                  n.update((x) => x.copyWith(silentFull: v.first));
                  if (v.first) showReliabilitySheet(context);
                },
              ),
            ),
          ),
        ]),
        _Label(tr('set_silent_how_long')),
        _Section(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Text(tr('common_minutes', {'n': s.silentDuration}), style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
          Slider(
            // A saved value outside 5..60 (older limits, a damaged file) must not break the page.
            value: s.silentDuration.clamp(5, 60).toDouble(),
            min: 5,
            max: 60,
            divisions: 11,
            label: tr('common_min', {'n': s.silentDuration}),
            onChanged: (v) => n.update((x) => x.copyWith(silentDuration: v.round())),
            onChangeEnd: (_) => Haptics.tap(),
          ),
          _Stepper(
            label: tr('set_silent_delay'),
            value: s.silentDelay,
            min: 0,
            max: 30,
            onChanged: (v) {
              Haptics.tap();
              n.update((x) => x.copyWith(silentDelay: v));
            },
          ),
        ]),
      ],
    ]);
  }
}

class _ReliabilityPage extends StatelessWidget {
  const _ReliabilityPage();

  @override
  Widget build(BuildContext context) => _Page(title: tr('set_reliability'), children: [
        _Hint(tr('set_reliability_hint')),
        const _Section(children: [
          Padding(padding: EdgeInsetsDirectional.fromSTEB(16, 8, 8, 8), child: ReliabilityChecklist()),
        ]),
      ]);
}

class _AppearancePage extends ConsumerWidget {
  const _AppearancePage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);
    return _Page(title: tr('set_appearance'), children: [
      _Section(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<ThemeMode>(
              segments: [
                ButtonSegment(value: ThemeMode.system, label: Text(tr('set_theme_system_short'))),
                ButtonSegment(value: ThemeMode.light, label: Text(tr('set_theme_light'))),
                ButtonSegment(value: ThemeMode.dark, label: Text(tr('set_theme_dark'))),
              ],
              selected: {s.themeMode},
              onSelectionChanged: (v) {
                Haptics.tap();
                n.update((x) => x.copyWith(themeMode: v.first));
              },
            ),
          ),
        ),
      ]),
      const SizedBox(height: 14),
      _Section(children: [
        _SwitchRow(
          title: tr('set_24h'),
          value: s.use24h,
          onChanged: (v) => n.update((x) => x.copyWith(use24h: v)),
        ),
        _SwitchRow(
          title: tr('set_haptics'),
          value: s.haptics,
          onChanged: (v) => n.update((x) => x.copyWith(haptics: v)),
        ),
        _SwitchRow(
          title: tr('set_basmalah'),
          subtitle: tr('set_basmalah_sub'),
          value: s.basmalahOnOpen,
          onChanged: (v) => n.update((x) => x.copyWith(basmalahOnOpen: v)),
        ),
      ]),
      _Label(tr('set_performance')),
      _Section(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<int>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: 0, label: Text(tr('set_perf_auto'))),
                ButtonSegment(value: 1, label: Text(tr('set_perf_lite'))),
                ButtonSegment(value: 2, label: Text(tr('set_perf_full'))),
              ],
              selected: {s.liteMode},
              onSelectionChanged: (v) {
                Haptics.tap();
                n.update((x) => x.copyWith(liteMode: v.first));
              },
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
          child: Text(
            Perf.lite
                ? (s.liteMode == 0 ? tr('set_lite_on_auto') : tr('set_lite_on'))
                : tr('set_full_on'),
            style: TextStyle(color: context.waqt.muted, fontSize: 13, height: 1.4),
          ),
        ),
      ]),
      const _WidgetSettings(),
    ]);
  }
}

/// Widget colours (a block on the Appearance & widgets page).
class _WidgetSettings extends ConsumerWidget {
  const _WidgetSettings();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _Label(tr('set_tile_colour')),
      _Section(children: [
        _SwitchRow(
          title: tr('set_auto_colour'),
          subtitle: tr('set_auto_colour_sub'),
          value: s.tileAuto,
          onChanged: (v) => n.update((x) => x.copyWith(tileAuto: v)),
        ),
        AnimatedCrossFade(
          duration: const Duration(milliseconds: 250),
          sizeCurve: Curves.easeOutCubic,
          crossFadeState: s.tileAuto ? CrossFadeState.showSecond : CrossFadeState.showFirst,
          // One colour for the whole day.
          firstChild: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
            child: Row(children: [
              for (final t in _tileThemes)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: _TileSwatch(
                    theme: t,
                    selected: s.tileTheme == t.id,
                    onTap: () {
                      Haptics.tap();
                      n.update((x) => x.copyWith(tileTheme: t.id));
                    },
                  ),
                ),
            ]),
          ),
          // A colour per prayer: six mini tiles, tap one to pick its colour.
          secondChild: Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
            child: GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.05,
              children: [
                for (final p in Prayer.values)
                  _MiniTile(
                    label: p.label,
                    theme: _tileThemes.firstWhere((t) => t.id == s.tileAutoMap[p.index], orElse: () => _tileThemes.first),
                    onTap: () async {
                      Haptics.tap();
                      final picked = await _pickTileColour(context, p.label, s.tileAutoMap[p.index]);
                      if (picked != null) {
                        n.update((x) => x.copyWith(tileAutoMap: [...x.tileAutoMap]..[p.index] = picked));
                      }
                    },
                  ),
              ],
            ),
          ),
        ),
      ]),
      _Hint(tr('set_widget_hint')),
    ]);
  }
}

/// Everything "about" in one place: the app, privacy, terms, recording
/// credits and open-source licences.

class _AboutPage extends StatelessWidget {
  const _AboutPage();

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    return _Page(title: tr('set_about'), children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 20),
        child: Column(children: [
          Image.asset('assets/brand/logo_mark.png', width: 72, height: 72, errorBuilder: (_, _, _) => const SizedBox(height: 72)),
          const SizedBox(height: 12),
          Text('Salaad', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(tr('about_tagline'), style: TextStyle(color: c.muted)),
        ]),
      ),
      _DocSection(
        title: tr('about_what'),
        body: tr('about_what_body'),
      ),
      _DocSection(
        title: tr('about_private'),
        body: tr('about_private_body'),
      ),
      _DocSection(
        title: tr('about_how'),
        body: tr('about_how_body'),
      ),
      const SizedBox(height: 4),
      _Section(children: [
        _Fold(icon: Icons.lock_outline_rounded, tint: c.emerald, title: tr('about_privacy'), child: const _PrivacyText()),
        _Fold(icon: Icons.gavel_rounded, tint: const Color(0xFF6C8CFF), title: tr('about_terms'), child: const _TermsText()),
        _Fold(icon: Icons.graphic_eq_rounded, tint: c.gold, title: tr('about_credits'), child: const _CreditsText()),
        ListTile(
          leading: Icon(Icons.star_rate_rounded, color: c.gold),
          title: Text(tr('about_rate')),
          subtitle: Text(tr('about_rate_sub')),
          trailing: const Icon(Icons.open_in_new_rounded, size: 18),
          onTap: Store.openStorePage,
        ),
        ListTile(
          leading: Icon(Icons.description_outlined, color: c.muted),
          title: Text(tr('about_oss')),
          trailing: const Icon(Icons.open_in_new_rounded, size: 18),
          onTap: () => showLicensePage(context: context, applicationName: 'Salaad: Athan & Qibla'),
        ),
      ]),
      const SizedBox(height: 18),
      Text(tr('set_footer'),
          textAlign: TextAlign.center, style: TextStyle(color: c.muted, fontSize: 12)),
      const _VersionTap(),
    ]);
  }
}

/// "Version 1.0.0". Tapping it 7 times opens the hidden Diagnostics screen.
class _VersionTap extends StatefulWidget {
  const _VersionTap();

  @override
  State<_VersionTap> createState() => _VersionTapState();
}

class _VersionTapState extends State<_VersionTap> {
  String _version = '';
  int _taps = 0;

  @override
  void initState() {
    super.initState();
    NativeBridge.diagnostics().then((d) {
      if (mounted) setState(() => _version = '${d?['version'] ?? ''}');
    });
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (++_taps >= 7) {
            _taps = 0;
            DiagnosticsScreen.open(context);
          }
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Text(_version.isEmpty ? tr('about_version') : tr('about_version_n', {'v': _version}),
              textAlign: TextAlign.center, style: TextStyle(color: context.waqt.muted, fontSize: 12)),
        ),
      );
}

class _PrivacyText extends StatelessWidget {
  const _PrivacyText();

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _DocMeta(tr('privacy_updated')),
        const _OnlineLink('privacy'),
        _DocSection(
          title: tr('privacy_short'),
          body: tr('privacy_short_body'),
        ),
        _DocSection(
          title: tr('privacy_radio'),
          body: tr('privacy_radio_body'),
        ),
        _DocSection(
          title: tr('privacy_play'),
          body: tr('privacy_play_body'),
        ),
        _DocSection(
          title: tr('privacy_firebase'),
          body: tr('privacy_firebase_body'),
        ),
        _DocSection(
          title: tr('privacy_location'),
          body: tr('privacy_location_body'),
        ),
        _DocSection(
          title: tr('privacy_permissions'),
          body: tr('privacy_permissions_body'),
        ),
        _DocSection(
          title: tr('privacy_data'),
          body: tr('privacy_data_body'),
        ),
        _DocSection(
          title: tr('privacy_delete'),
          body: tr('privacy_delete_body'),
        ),
        _DocSection(
          title: tr('privacy_children'),
          body: tr('privacy_children_body'),
        ),
        _DocSection(
          title: tr('privacy_rights'),
          body: tr('privacy_rights_body'),
        ),
        _DocSection(
          title: tr('privacy_links'),
          body: tr('privacy_links_body'),
        ),
        _DocSection(
          title: tr('privacy_changes'),
          body: tr('privacy_changes_body'),
        ),
        _DocSection(
          title: tr('privacy_contact'),
          body: tr('privacy_contact_body'),
        ),
      ]);
}

class _TermsText extends StatelessWidget {
  const _TermsText();

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _DocMeta(tr('terms_updated')),
        const _OnlineLink('terms'),
        _DocSection(
          title: tr('terms_using'),
          body: tr('terms_using_body'),
        ),
        _DocSection(
          title: tr('terms_free'),
          body: tr('terms_free_body'),
        ),
        _DocSection(
          title: tr('terms_times'),
          body: tr('terms_times_body'),
        ),
        _DocSection(
          title: tr('terms_alarms'),
          body: tr('terms_alarms_body'),
        ),
        _DocSection(
          title: tr('terms_recordings'),
          body: tr('terms_recordings_body'),
        ),
        _DocSection(
          title: tr('terms_licences'),
          body: tr('terms_licences_body'),
        ),
        _DocSection(
          title: tr('terms_warranty'),
          body: tr('terms_warranty_body'),
        ),
        _DocSection(
          title: tr('terms_changes'),
          body: tr('terms_changes_body'),
        ),
        _DocSection(
          title: tr('terms_contact'),
          body: tr('terms_contact_body'),
        ),
      ]);
}

/// All bundled Athan recordings with their muezzin, source and licence.
class _CreditsText extends ConsumerWidget {
  const _CreditsText();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(athanCatalogProvider).value;
    final c = context.waqt;
    final full = catalog?.full ?? const <AthanSound>[];
    final shorts = catalog?.shorts.length ?? 0;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _Label(tr('credits_quran_title')),
      _Hint(tr('credits_quran')),
      if (ref.watch(dailyContentProvider).value case final d?)
        _Hint(tr('credits_meanings', {'list': [for (final e in d.translators.entries) '${_langName(e.key)}: ${e.value}'].join(' · ')})),
      _Label(tr('credits_basmalah_title')),
      _Hint(tr('credits_basmalah')),
      _Label(tr('credits_athan_title')),
      _Hint(shorts > 0
          ? '${tr('credits_count', {'n': full.length})} ${tr('credits_shorts', {'n': shorts})}'
          : tr('credits_count', {'n': full.length})),
      const SizedBox(height: 4),
      if (catalog == null)
        const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))
      else
        _Section(children: [
          for (final x in full)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(x.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                if (x.region.isNotEmpty) Text(x.region, style: TextStyle(color: c.muted, fontSize: 12.5)),
                if (x.credit.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(x.credit, style: TextStyle(color: c.muted, fontSize: 12.5, height: 1.35)),
                ],
                if (x.licence.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(tr('credits_licence', {'licence': x.licence}), style: TextStyle(color: c.muted, fontSize: 12.5, height: 1.35)),
                ],
                if (x.source.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  SelectableText(x.source, style: TextStyle(color: c.gold, fontSize: 12)),
                ],
              ]),
            ),
        ]),
      const SizedBox(height: 12),
      _Hint(tr('credits_radio')),
    ]);
  }
}

/// A row that folds open in place (no extra page).
class _Fold extends StatelessWidget {
  const _Fold({required this.icon, required this.tint, required this.title, required this.child});
  final IconData icon;
  final Color tint;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          leading: Icon(icon, color: tint),
          title: Text(title),
          childrenPadding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
          onExpansionChanged: (_) => Haptics.tap(),
          children: [child],
        ),
      );
}

class _DocMeta extends StatelessWidget {
  const _DocMeta(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
        child: Text(text, style: TextStyle(color: context.waqt.muted, fontSize: 12.5)),
      );
}

/// "Read online": opens the same policy on the Salaad website, in the app's language.
class _OnlineLink extends StatelessWidget {
  const _OnlineLink(this.page);
  final String page;

  @override
  Widget build(BuildContext context) => Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton.icon(
          onPressed: () {
            Haptics.tap();
            NativeBridge.openUrl(Website.page(page));
          },
          icon: const Icon(Icons.open_in_new_rounded, size: 18),
          label: Text(tr('about_online')),
        ),
      );
}

/// Heading + paragraph in a flat card, for About / Privacy / Terms.
class _DocSection extends StatelessWidget {
  const _DocSection({required this.title, required this.body});
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: SoftCard(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            const SizedBox(height: 6),
            Text(body, style: TextStyle(color: context.waqt.muted, height: 1.5)),
          ]),
        ),
      );
}

// ============================================================ tile swatches

class _TileTheme {
  const _TileTheme(this.id, this.name, this.face, this.rim, this.digits, [this.title = const Color(0xFFEDEEF2)]);
  final String id;
  final String name;
  final Color face;
  final Color rim;
  final Color digits;
  final Color title;
}

const _tileThemes = [
  _TileTheme('midnight', 'Midnight', Color(0xFF141D3B), Color(0xFF3F4D7A), Color(0xFFFFD36E)),
  _TileTheme('plum', 'Plum', Color(0xFF301834), Color(0xFF784B73), Color(0xFFFFC2E2)),
  _TileTheme('ocean', 'Ocean', Color(0xFF0D3242), Color(0xFF3F7E95), Color(0xFF84E9FF)),
  _TileTheme('sand', 'Sand', Color(0xFFF8F1E2), Color(0xFFDDCCAA), Color(0xFFA4621A), Color(0xFF6D5B3D)),
  _TileTheme('graphite', 'Graphite', Color(0xFF1D2025), Color(0xFF50555D), Color(0xFF8FF2C3)),
  _TileTheme('amber', 'Amber', Color(0xFF3B2810), Color(0xFFA27741), Color(0xFFFFD08A)),
  _TileTheme('sunset', 'Sunset', Color(0xFF3A1725), Color(0xFFB7645A), Color(0xFFFFB38A)),
];

/// Mini preview of the Tile widget in a palette.
class _TileSwatch extends StatelessWidget {
  const _TileSwatch({required this.theme, required this.selected, required this.onTap});
  final _TileTheme theme;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    return GestureDetector(
      onTap: onTap,
      child: Column(children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 54,
          height: 54,
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: theme.rim,
            borderRadius: BorderRadius.circular(17),
            border: Border.all(color: selected ? c.gold : Colors.transparent, width: 2.5),
            boxShadow: selected ? [BoxShadow(color: c.gold.withValues(alpha: 0.35), blurRadius: 12)] : null,
          ),
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(color: theme.face, borderRadius: BorderRadius.circular(12)),
            child: Text('01:06',
                style: TextStyle(color: theme.digits, fontSize: 11, fontWeight: FontWeight.w800)),
          ),
        ),
        const SizedBox(height: 6),
        Text(tr('tile_${theme.id}'),
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? c.gold : c.muted,
            )),
      ]),
    );
  }
}

/// Mini preview of the Tile in one prayer's colour (Auto mode grid).
class _MiniTile extends StatelessWidget {
  const _MiniTile({required this.label, required this.theme, required this.onTap});
  final String label;
  final _TileTheme theme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(color: theme.rim, borderRadius: BorderRadius.circular(20)),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            decoration: BoxDecoration(color: theme.face, borderRadius: BorderRadius.circular(15)),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(label, style: TextStyle(color: theme.title, fontSize: 12, fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text('01:06', style: TextStyle(color: theme.digits, fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(tr('tile_${theme.id}'), style: TextStyle(color: theme.title.withValues(alpha: 0.6), fontSize: 10)),
            ]),
          ),
        ),
      );
}

Future<String?> _pickTileColour(BuildContext context, String prayer, String current) => showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr('set_prayer_colour', {'prayer': prayer}), style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          Wrap(spacing: 14, runSpacing: 14, children: [
            for (final t in _tileThemes)
              _TileSwatch(theme: t, selected: t.id == current, onTap: () => Navigator.pop(ctx, t.id)),
          ]),
        ]),
      ),
    );

// ============================================================ daily

String _langName(String code) => AppLangX.fromCode(code)?.nativeName ?? code;

class _DailyPage extends ConsumerWidget {
  const _DailyPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);
    final saved = ref.watch(bookmarksProvider).length;
    return _Page(title: tr('set_daily'), children: [
      _Section(children: [
        _SwitchRow(
          title: tr('set_daily_show'),
          subtitle: tr('set_daily_show_sub'),
          value: s.showDaily,
          onChanged: (v) {
            Haptics.tap();
            n.update((x) => x.copyWith(showDaily: v));
          },
        ),
        _NavRow(
          icon: Icons.bookmark_rounded,
          tint: context.waqt.gold,
          title: tr('daily_saved_title'),
          value: tr('daily_saved_count', {'n': saved}),
          onTap: () {
            Haptics.tap();
            Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SavedVersesScreen()));
          },
        ),
      ]),
      _Hint(tr('set_daily_hint')),
    ]);
  }
}

// ============================================================ privacy & data

String _dataSummary(AppSettings s) {
  final on = [s.crashReports, s.usageStats, s.announcements].where((v) => v).length;
  return on == 3 ? tr('set_data_all_on') : (on == 0 ? tr('set_data_all_off') : tr('set_data_some_on', {'n': on}));
}

/// Crash reports, usage statistics and announcements (Firebase), each with
/// its own switch. See platform/telemetry.dart.
class _DataPage extends ConsumerWidget {
  const _DataPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);
    return _Page(title: tr('set_data'), children: [
      _Section(children: [
        _SwitchRow(
          title: tr('set_data_crash'),
          subtitle: tr('set_data_crash_sub'),
          value: s.crashReports,
          onChanged: (v) {
            Haptics.tap();
            n.setPrivacy(crashReports: v);
          },
        ),
        _SwitchRow(
          title: tr('set_data_usage'),
          subtitle: tr('set_data_usage_sub'),
          value: s.usageStats,
          onChanged: (v) {
            Haptics.tap();
            n.setPrivacy(usageStats: v);
          },
        ),
        _SwitchRow(
          title: tr('set_data_news'),
          subtitle: tr('set_data_news_sub'),
          value: s.announcements,
          onChanged: (v) {
            Haptics.tap();
            n.setPrivacy(announcements: v);
          },
        ),
      ]),
      _Hint(tr('set_data_hint')),
    ]);
  }
}

// ============================================================ language

class _LanguagePage extends ConsumerStatefulWidget {
  const _LanguagePage();

  @override
  ConsumerState<_LanguagePage> createState() => _LanguagePageState();
}

class _LanguagePageState extends ConsumerState<_LanguagePage> {
  @override
  void initState() {
    super.initState();
    LangSwitch.preload(); // Amharic font and all strings ready before a tap
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);
    final followsPhone = s.language == 'system' || s.language.isEmpty;
    final phone = Tr.phoneLang();
    return _Page(title: tr('set_language'), children: [
      _Section(children: [
        _SwitchRow(
          title: tr('set_language_phone'),
          subtitle: tr('set_language_phone_sub', {'lang': phone.nativeName}),
          value: followsPhone,
          onChanged: (v) {
            Haptics.tap();
            n.setLanguage(v ? 'system' : Tr.lang.code);
          },
        ),
      ]),
      const SizedBox(height: 14),
      LanguageList(
        selected: followsPhone ? null : s.appLang,
        onPick: (l) {
          Haptics.tap();
          n.setLanguage(l.code);
        },
      ),
      if (s.appLang == AppLang.ar) ...[
        _Label(tr('set_digits')),
        _Section(children: [
          _SwitchRow(
            title: tr('set_digits_arabic'),
            subtitle: tr('set_digits_arabic_sub'),
            value: s.arabicDigits,
            onChanged: (v) {
              Haptics.tap();
              n.setLanguage(s.language.isEmpty ? 'system' : s.language, arabicDigits: v);
            },
          ),
        ]),
      ],
      _Hint(tr('set_language_hint')),
    ]);
  }
}

// ============================================================ building blocks

class _Page extends StatelessWidget {
  const _Page({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: children),
      );
}

class _Section extends StatelessWidget {
  const _Section({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) items.add(const Divider(indent: 16, endIndent: 16));
      items.add(children[i]);
    }
    return SoftCard(padding: const EdgeInsets.symmetric(vertical: 4), child: Column(children: items));
  }
}

class _NavRow extends StatelessWidget {
  const _NavRow({
    required this.icon,
    required this.tint,
    required this.title,
    required this.value,
    required this.onTap,
    this.badge = false,
  });

  final IconData icon;
  final Color tint;
  final String title;
  final String value;
  final VoidCallback onTap;
  final bool badge;

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 10, 12),
        child: Row(children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: tint.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: tint, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.muted, fontSize: 13)),
            ]),
          ),
          if (badge)
            Container(
              width: 8,
              height: 8,
              margin: const EdgeInsetsDirectional.only(end: 6),
              decoration: BoxDecoration(color: c.gold, shape: BoxShape.circle),
            ),
          Icon(Icons.chevron_right_rounded, color: c.muted),
        ]),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({required this.title, this.subtitle, required this.value, required this.onChanged});
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => SwitchListTile(
        title: Text(title),
        subtitle: subtitle == null ? null : Text(subtitle!),
        value: value,
        onChanged: onChanged == null
            ? null
            : (v) {
                Haptics.tap();
                onChanged!(v);
              },
      );
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(10, 22, 10, 8),
        child: Text(text.toUpperCase(),
            style: TextStyle(color: context.waqt.muted, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.1)),
      );
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 10, 8, 4),
        child: Text(text, style: TextStyle(color: context.waqt.muted, fontSize: 13, height: 1.4)),
      );
}

class _Stepper extends StatelessWidget {
  const _Stepper({required this.label, required this.value, required this.onChanged, this.min = -30, this.max = 30});

  final String label;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    // Screen readers name the buttons "Fajr −1 minute" / "Fajr +1 minute"
    // (built from texts that are already translated).
    final oneMinute = tr('common_minutes', {'n': 1});
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 2, 8, 2),
      child: Row(children: [
        Expanded(child: Text(label)),
        IconButton(
          tooltip: '$label −$oneMinute',
          onPressed: value > min ? () => onChanged(value - 1) : null,
          icon: const Icon(Icons.remove_circle_outline_rounded),
        ),
        SizedBox(
          width: 40,
          child: Text(
            Tr.digits(value > 0 ? '+$value' : '$value'),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: value == 0 ? c.muted : c.gold,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        IconButton(
          tooltip: '$label +$oneMinute',
          onPressed: value < max ? () => onChanged(value + 1) : null,
          icon: const Icon(Icons.add_circle_outline_rounded),
        ),
      ]),
    );
  }
}

String _highLatLabel(HighLatitudeRule r) => switch (r) {
      HighLatitudeRule.middleOfNight => tr('set_highlat_mid'),
      HighLatitudeRule.seventhOfNight => tr('set_highlat_7th'),
      HighLatitudeRule.twilightAngle => tr('set_highlat_angle'),
    };

Future<T?> _pick<T>(
  BuildContext context, {
  required String title,
  required List<T> values,
  required T selected,
  required String Function(T) label,
  required String Function(T) sub,
}) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.92,
        builder: (ctx, scroll) => ListView(
          controller: scroll,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
              child: Text(title, style: Theme.of(ctx).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
            ),
            for (final v in values)
              ListTile(
                title: Text(label(v)),
                subtitle: sub(v).isEmpty ? null : Text(sub(v)),
                trailing: v == selected ? Icon(Icons.check_rounded, color: ctx.waqt.gold) : null,
                onTap: () {
                  Haptics.tap();
                  Navigator.pop(ctx, v);
                },
              ),
          ],
        ),
      ),
    );
