// ignore: deprecated_member_use (moved to package:material_ui; see README, Flutter version)
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/ui/haptics.dart';
import '../../core/ui/widgets.dart';
import '../../data/cities.dart';
import '../../data/location_service.dart';
import '../../data/settings.dart';
import '../../state/providers.dart';
import '../../l10n/tr.dart';

class LocationSheet {
  const LocationSheet._();

  static Future<void> show(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => _CityPicker(host: context),
      );

  /// GPS flow with friendly fallbacks for every failure mode.
  static Future<void> useGps(BuildContext context, {bool openSettings = true}) async {
    final container = ProviderScope.containerOf(context, listen: false);
    showToast(context, tr('loc_finding'), icon: Icons.gps_fixed_rounded);
    final r = await LocationService.locate(askPermission: true);
    if (!context.mounted) return;
    final loc = r.location;
    if (loc != null) {
      await _apply(context, container, loc);
      return;
    }
    if (!openSettings) {
      // Automatic prompt on launch: never bounce the user into system Settings.
      showToast(context, tr('loc_choose_city'), icon: Icons.place_rounded);
      await show(context);
      return;
    }
    switch (r.failure) {
      case LocationFailure.serviceOff:
        showToast(context, tr('loc_services_off'), icon: Icons.location_off_rounded);
        await LocationService.openSettings();
      case LocationFailure.deniedForever:
        showToast(context, tr('loc_blocked'));
        await LocationService.openAppSettings();
      default:
        showToast(context, tr('loc_no_fix'), icon: Icons.location_searching_rounded);
        if (context.mounted) await show(context);
    }
  }

  static Future<void> _apply(BuildContext context, ProviderContainer container, SavedLocation loc) async {
    container.read(settingsProvider.notifier).setLocation(loc);
    Haptics.success();
    showToast(context, tr('loc_set', {'place': loc.label}), icon: Icons.check_circle_rounded);
  }
}

class _CityPicker extends ConsumerStatefulWidget {
  const _CityPicker({required this.host});

  /// The screen that opened the sheet; stays mounted after the sheet closes,
  /// so follow-up toasts and permission prompts have a live context.
  final BuildContext host;

  @override
  ConsumerState<_CityPicker> createState() => _CityPickerState();
}

class _CityPickerState extends ConsumerState<_CityPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    final q = _query.trim().toLowerCase();
    final cities = q.isEmpty
        ? kCities
        : kCities.where((x) => x.matches(q)).toList();

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.85,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(tr('set_location'), style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () {
                Navigator.pop(context);
                if (widget.host.mounted) LocationSheet.useGps(widget.host);
              },
              icon: const Icon(Icons.gps_fixed_rounded),
              label: Text(tr('loc_use_current')),
            ),
            const SizedBox(height: 12),
            TextField(
              autofocus: false,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: tr('loc_search'),
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: c.card,
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: c.cardBorder),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: c.gold.withValues(alpha: 0.7)),
                ),
              ),
            ),
          ]),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: cities.length,
            // Rows grow with the text: a fixed 60-pixel height cut city and
            // country names with bigger phone text. (181 short rows: no cost.)
            itemBuilder: (context, i) {
              final city = cities[i];
              return ListTile(
                leading: Icon(Icons.place_outlined, color: c.muted),
                title: Text(city.name),
                subtitle: Text(city.country, style: TextStyle(color: c.muted)),
                onTap: () {
                  final container = ProviderScope.containerOf(context, listen: false);
                  Navigator.pop(context);
                  if (!widget.host.mounted) return;
                  LocationSheet._apply(
                    widget.host,
                    container,
                    SavedLocation(city.lat, city.lng, '${city.name}, ${city.country}'),
                  );
                },
              );
            },
          ),
        ),
      ]),
    );
  }
}
