import 'dart:convert';

import 'package:flutter/services.dart';
import '../l10n/tr.dart';

/// One bundled Athan recording (`android/app/src/main/res/raw/<id>.ogg`).
class AthanSound {
  const AthanSound({
    required this.id,
    required String title,
    required String region,
    required this.fajr,
    required this.duration,
    this.short = false,
    this.credit = '',
    this.licence = '',
    this.source = '',
  })  : titleRaw = title,
        regionRaw = region;

  /// Raw resource name without extension, e.g. `athan_makkah`.
  final String id;

  /// English data from athans.json; [title] and [region] are the localized views.
  final String titleRaw;
  final String regionRaw;

  /// Recording names are proper names and stay as they are; only the generic
  /// English words around them are translated.
  String get title => localizeTitle(titleRaw);

  String get region {
    if (regionRaw.isEmpty) return '';
    final def = regionRaw.startsWith('default');
    final rest = def ? regionRaw.substring(7).replaceFirst(' · ', '') : regionRaw;
    final place = rest.isEmpty ? '' : tr('region_${rest.toLowerCase().replaceAll(' ', '_')}');
    final shown = place.startsWith('region_') ? rest : place;
    if (!def) return shown;
    return shown.isEmpty ? tr('athan_default') : '${tr('athan_default')} · $shown';
  }

  static String localizeTitle(String t) => t
      .replaceAll('(muezzin not named)', tr('athan_unnamed_paren'))
      .replaceAll('Unnamed muezzin', tr('athan_unnamed'))
      .replaceAll('(Shia adhan)', tr('athan_shia'))
      .replaceAll('Turkish adhan', tr('athan_turkish'))
      .replaceAll('Fajr adhan', tr('athan_fajr_adhan'))
      .replaceAll(' - Fajr', ' - ${tr('prayer_fajr')}')
      .replaceAll(' - Dhuhr', ' - ${tr('prayer_dhuhr')}')
      .replaceAll(' - Asr', ' - ${tr('prayer_asr')}')
      .replaceAll(' - Maghrib', ' - ${tr('prayer_maghrib')}')
      .replaceAll(' - Isha', ' - ${tr('prayer_isha')}')
      .replaceAll('(Fajr)', '(${tr('prayer_fajr')})');
  final bool fajr;
  final Duration duration;

  /// Opening takbeer only (~20-40 s), clipped from a full recording.
  final bool short;
  final String credit;
  final String licence;
  final String source;

  /// The app's default Athan: Nasser Al-Qatami, short (first two takbeers).
  /// Also what a saved "default" plays (AthanService.Sounds mirrors this).
  static const defaultId = 'athan_short_nasser_al_qatami';

  /// Used only if [defaultId] is missing from the APK.
  static const systemDefault = AthanSound(
    id: 'default',
    title: 'Default',
    region: 'First bundled Athan, or the phone alarm tone',
    fajr: false,
    duration: Duration.zero,
  );

  /// Title with a "Short" tag, for places that show the chosen sound.
  String get label => short ? '$title · ${tr('athan_short')}' : title;

  String get durationLabel {
    if (duration == Duration.zero) return '';
    final m = duration.inMinutes;
    final s = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  /// Fallback title from a file name: athan_fajr_madinah -> "Madinah (Fajr)".
  static String prettify(String id) {
    final parts = id.replaceFirst('athan_short_', '').replaceFirst('athan_', '').split('_').where((p) => p.isNotEmpty && p != 'fajr').toList();
    final name = parts.map((w) => w[0].toUpperCase() + w.substring(1)).join(' ');
    return id.contains('fajr') ? '$name (Fajr)' : name;
  }
}

/// Catalogue = metadata from assets/data/athans.json, filtered to the files
/// that are actually present in the APK (reported natively), plus any extra
/// athan_* files the developer dropped in res/raw without metadata.
class AthanCatalog {
  const AthanCatalog(this.sounds);
  final List<AthanSound> sounds;

  /// "default" (and anything missing) means the app default, Nasser Al-Qatami short.
  AthanSound byId(String id) {
    final want = id == 'default' ? AthanSound.defaultId : id;
    for (final s in sounds) {
      if (s.id == want) return s;
    }
    for (final s in sounds) {
      if (s.id == AthanSound.defaultId) return s;
    }
    return AthanSound.systemDefault;
  }

  List<AthanSound> get full => sounds.where((s) => !s.short).toList();

  /// Short Athans, the default (Nasser Al-Qatami) first.
  List<AthanSound> get shorts => sounds.where((s) => s.short).toList()
    ..sort((a, b) => (b.id == AthanSound.defaultId ? 1 : 0).compareTo(a.id == AthanSound.defaultId ? 1 : 0));

  List<String> get regions => {for (final s in full) s.regionRaw}.where((r) => r.isNotEmpty).toList()..sort();

  static Future<AthanCatalog> load(List<String> presentIds) async {
    final meta = <String, AthanSound>{};
    try {
      final raw = await rootBundle.loadString('assets/data/athans.json');
      for (final e in jsonDecode(raw) as List) {
        final m = e as Map<String, dynamic>;
        final id = (m['file'] as String).split('.').first;
        final region = m['region'] as String? ?? '';
        meta[id] = AthanSound(
          id: id,
          title: m['title'] as String? ?? AthanSound.prettify(id),
          region: id == AthanSound.defaultId ? (region.isEmpty ? 'default' : 'default · $region') : region,
          fajr: m['fajr'] as bool? ?? id.contains('fajr'),
          short: m['short'] as bool? ?? id.startsWith('athan_short_'),
          duration: Duration(milliseconds: (((m['duration_s'] as num?) ?? 0) * 1000).round()),
          credit: m['credit'] as String? ?? '',
          licence: m['licence'] as String? ?? '',
          source: m['source_url'] as String? ?? '',
        );
      }
    } catch (_) {
      // No metadata file: fall back to names only.
    }
    final sounds = [
      for (final id in presentIds)
        meta[id] ?? AthanSound(
              id: id,
              title: AthanSound.prettify(id),
              region: '',
              fajr: id.contains('fajr'),
              short: id.startsWith('athan_short_'),
              duration: Duration.zero,
            ),
    ]..sort((a, b) => a.title.compareTo(b.title));
    return AthanCatalog(sounds);
  }
}
