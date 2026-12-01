import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Home-screen widgets: a layout that lacks a view the code writes to makes
/// the launcher show "Can't load widget". This reads every Spec in Widgets.kt
/// and checks each layout has every id its flags need, that every widget is
/// registered in the manifest, and that every resource a widget layout or
/// definition points to exists.
void main() {
  const res = 'android/app/src/main/res';
  final widgetsKt = File('android/app/src/main/kotlin/com/kulmis/salaad/widget/Widgets.kt').readAsStringSync();
  final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();

  Set<String> idsIn(String layout) {
    final f = File('$res/layout/$layout.xml');
    expect(f.existsSync(), isTrue, reason: 'missing layout $layout');
    return RegExp(r'@\+id/(\w+)').allMatches(f.readAsStringSync()).map((m) => m.group(1)!).toSet();
  }

  bool exists(String type, String name) {
    if (type == 'color') {
      return Directory(res).listSync().whereType<Directory>().where((d) => d.path.contains('values')).any((d) =>
          d.listSync().whereType<File>().any((f) => f.readAsStringSync().contains('name="$name"')));
    }
    if (type == 'string') return File('$res/values/strings.xml').readAsStringSync().contains('name="$name"');
    return Directory(res).listSync().whereType<Directory>().where((d) => d.path.split('/').last.startsWith(type)).any(
        (d) => d.listSync().whereType<File>().any((f) => f.path.split('/').last.split('.').first == name));
  }

  /// Top-level arguments of every `Spec(...)` call.
  List<List<String>> specs() {
    final out = <List<String>>[];
    var i = 0;
    while ((i = widgetsKt.indexOf('Spec(R.layout.', i)) >= 0) {
      var depth = 0, j = i + 4;
      final args = <String>[];
      var cur = StringBuffer();
      for (; j < widgetsKt.length; j++) {
        final ch = widgetsKt[j];
        if (ch == '(') {
          depth++;
          if (depth == 1) continue;
        }
        if (ch == ')') {
          depth--;
          if (depth == 0) break;
        }
        if (ch == ',' && depth == 1) {
          args.add(cur.toString().trim());
          cur = StringBuffer();
          continue;
        }
        cur.write(ch);
      }
      if (cur.toString().trim().isNotEmpty) args.add(cur.toString().trim());
      out.add(args);
      i = j;
    }
    return out;
  }

  final all = specs();

  // Mihrab 3, Tile 6, Calendar 4, Horizon 4 (the other designs use the v2 renderer).
  test('Widgets.kt specs were found', () => expect(all.length, 17));

  test('v2 widgets: every layout and view the renderer uses exists', () {
    final w2 = File('android/app/src/main/kotlin/com/kulmis/salaad/widget/v2/W2.kt').readAsStringSync();
    final layouts = RegExp(r'R\.layout\.(w2_\w+)').allMatches(w2).map((m) => m.group(1)!).toSet();
    expect(layouts.length, greaterThan(10));
    final ids = <String>{for (final l in layouts) ...idsIn(l)};
    for (final m in RegExp(r'R\.id\.(w2_\w+)').allMatches(w2)) {
      expect(ids, contains(m.group(1)), reason: 'W2.kt writes to a view no w2_ layout has: ${m.group(1)}');
    }
    for (final l in layouts) {
      final xml = File('$res/layout/$l.xml').readAsStringSync();
      for (final m in RegExp(r'@(color|drawable|string|dimen)/(\w+)').allMatches(xml)) {
        if (m.group(1) == 'dimen') {
          expect(File('$res/values/w2.xml').readAsStringSync(), contains('name="${m.group(2)}"'));
        } else {
          expect(exists(m.group(1)!, m.group(2)!), isTrue, reason: '$l → @${m.group(1)}/${m.group(2)}');
        }
      }
    }
  });

  for (final a in all) {
    final layout = a[0].replaceFirst('R.layout.', '');
    test('layout $layout has every view its spec writes to', () {
      final ids = idsIn(layout);
      bool flag(int pos, String name) =>
          (pos >= 0 && a.length > pos && !a[pos].contains('=') && a[pos] == 'true') ||
          a.any((x) => x.replaceAll(' ', '').startsWith('$name=') && !x.contains('false') && !x.contains('null'));
      final need = <String>{'widget_root', 'next_name', 'countdown'};
      if (flag(3, 'cells')) need.addAll([for (var k = 0; k < 6; k++) ...['cell_$k', 'name_$k', 'time_$k']]);
      if (flag(4, 'header')) need.addAll(['location', 'hijri']);
      if (flag(5, 'arabic')) need.add('next_ar');
      if (flag(6, 'nextTime')) need.add('next_time');
      if (flag(-1, 'calendar')) {
        need.addAll(['cal_day', 'cal_month']);
        if (!flag(-1, 'calendarDayOnly')) need.add('cal_week');
      }
      if (flag(-1, 'art')) need.add('shape_art');
      if (flag(-1, 'sunLine')) need.add('sun_line');
      final tile = a.firstWhere((x) => x.startsWith('tileSize'), orElse: () => '');
      if (tile.contains('"m"') || tile.contains('"w"')) need.add('tile_date');
      expect(need.difference(ids), isEmpty, reason: '$layout is missing ${need.difference(ids)}');
    });
  }

  group('every widget is registered and complete', () {
    final infos = Directory('$res/xml').listSync().whereType<File>().where((f) => f.path.contains('widget_') && f.path.endsWith('_info.xml'));
    for (final f in infos) {
      final name = f.path.split('/').last.replaceAll('.xml', '');
      test(name, () {
        final xml = f.readAsStringSync();
        expect(manifest.contains('@xml/$name'), isTrue, reason: 'no <receiver> uses $name');
        for (final m in RegExp(r'@(layout|string|drawable)/(\w+)').allMatches(xml)) {
          expect(exists(m.group(1)!, m.group(2)!), isTrue, reason: '$name → @${m.group(1)}/${m.group(2)}');
        }
        expect(xml.contains('android:resizeMode="horizontal|vertical"'), isTrue, reason: '$name should resize both ways');
      });
    }
  });

  test('right-to-left: the app supports RTL, so Arabic widgets and notifications mirror', () {
    // Without this, Android ignores every layout direction the widgets set.
    expect(manifest, contains('android:supportsRtl="true"'));
  });

  test('widget settings: every widget that opens it points to the registered activity', () {
    const activity = 'com.kulmis.salaad.widget.WidgetSettingsActivity';
    expect(manifest, contains('android:name=".widget.WidgetSettingsActivity"'));
    expect(manifest, contains('android.appwidget.action.APPWIDGET_CONFIGURE'));
    final infos = Directory('$res/xml').listSync().whereType<File>().where((f) => f.path.endsWith('_info.xml'));
    var withSettings = 0;
    for (final f in infos) {
      final xml = f.readAsStringSync();
      final m = RegExp(r'android:configure="([\w.]+)"').firstMatch(xml);
      if (m == null) continue;
      withSettings++;
      expect(m.group(1), activity, reason: f.path);
      // Android 12+: placing works without the screen; it stays reachable later.
      expect(xml, contains('reconfigurable'), reason: f.path);
      expect(xml, contains('configuration_optional'), reason: f.path);
    }
    // Today, Countdown, Minimal, Glass, Clock + 3 merged into Today/Countdown + Hilal & Celestial (now Today)
    expect(withSettings, 10);
  });

  test('every widget receiver class exists in Kotlin', () {
    final all = Directory('android/app/src/main/kotlin/com/kulmis/salaad/widget')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.kt'))
        .map((f) => f.readAsStringSync())
        .join('\n');
    for (final m in RegExp(r'android:name="\.widget\.(\w+)"').allMatches(manifest)) {
      expect(all.contains('class ${m.group(1)}'), isTrue, reason: m.group(1));
    }
  });

  group('Quran Radio widget layouts have every view RadioWidget.kt writes to', () {
    const common = {'radio_root', 'radio_station', 'radio_status', 'radio_play', 'radio_progress', 'radio_live'};
    for (final (layout, wide) in [('widget_radio_s', false), ('widget_radio_m', false), ('widget_radio_w', true)]) {
      test(layout, () {
        final need = {...common, if (wide) ...{'radio_arabic', 'radio_prev', 'radio_next'}};
        final ids = idsIn(layout);
        expect(need.difference(ids), isEmpty, reason: '$layout is missing ${need.difference(ids)}');
        final xml = File('$res/layout/$layout.xml').readAsStringSync();
        for (final m in RegExp(r'@(color|drawable|string)/(\w+)').allMatches(xml)) {
          expect(exists(m.group(1)!, m.group(2)!), isTrue, reason: '$layout → @${m.group(1)}/${m.group(2)}');
        }
      });
    }
  });

  group('new widgets: resources they reference exist', () {
    for (final layout in [
      'widget_horizon_s', 'widget_horizon_t', 'widget_horizon_m', 'widget_horizon_w',
    ]) {
      test(layout, () {
        final xml = File('$res/layout/$layout.xml').readAsStringSync();
        for (final m in RegExp(r'@(color|drawable|string)/(\w+)').allMatches(xml)) {
          expect(exists(m.group(1)!, m.group(2)!), isTrue, reason: '$layout → @${m.group(1)}/${m.group(2)}');
        }
        // Shapes must keep their proportions: art and hexagons are never stretched.
        for (final m in RegExp(r'<ImageView[^>]*>').allMatches(xml)) {
          expect(m.group(0)!.contains('scaleType="fitCenter"'), isTrue, reason: '$layout: ImageView must be fitCenter');
        }
      });
    }
  });

  // A weighted view sized "0dp" the wrong way is invisible: in a horizontal row
  // (LinearLayout's default) a 0dp height stays 0. This hid the Horizon countdown.
  test('no widget view is squashed to 0dp by a missing orientation', () {
    final bad = <String>[];
    for (final f in Directory('$res/layout').listSync().whereType<File>().where((f) => f.path.endsWith('.xml'))) {
      final name = f.path.split('/').last;
      final open = <String?>[]; // orientation of each open LinearLayout; null for other groups
      for (final m in RegExp(r'<(/?)([A-Za-z][\w.]*)([^>]*?)(/?)>').allMatches(f.readAsStringSync())) {
        if (m.group(1) == '/') {
          if (open.isNotEmpty) open.removeLast();
          continue;
        }
        final attrs = m.group(3)!;
        final parent = open.isEmpty ? null : open.last;
        if (parent != null && attrs.contains('layout_weight=')) {
          final h0 = attrs.contains('layout_height="0dp"'), w0 = attrs.contains('layout_width="0dp"');
          final id = RegExp(r'android:id="@\+id/(\w+)"').firstMatch(attrs)?.group(1) ?? m.group(2);
          if (parent == 'horizontal' && h0 && !w0) bad.add('$name: $id is 0dp tall in a horizontal row');
          if (parent == 'vertical' && w0 && !h0) bad.add('$name: $id is 0dp wide in a vertical column');
        }
        if (m.group(4) != '/') {
          open.add(m.group(2) == 'LinearLayout'
              ? (RegExp(r'android:orientation="(\w+)"').firstMatch(attrs)?.group(1) ?? 'horizontal')
              : null);
        }
      }
    }
    expect(bad, isEmpty, reason: bad.join('\n'));
  });

  // The widget list shows only the chosen 7 (Dec 2026). Every other widget keeps its
  // code and stays registered, so ones people already placed keep working.
  test('the widget list shows exactly the 7 chosen widgets', () {
    const shown = {
      'widget_prayers_info.xml', // Today
      'widget_countdown_info.xml', // Countdown
      'widget_clock_info.xml', // Clock
      'widget_calendar_info.xml', // Calendar
      'widget_tile_info.xml', // Tile
      'widget_daily_info.xml', // Ayah & Dua
      'widget_radio_info.xml', // Quran Radio
    };
    final infos = Directory('$res/xml').listSync().whereType<File>().where((f) => f.path.endsWith('_info.xml'));
    final visible = {
      for (final f in infos)
        if (!f.readAsStringSync().contains('hide_from_picker')) f.path.split('/').last,
    };
    expect(visible, shown);
    // Hidden ones are still registered in the manifest.
    for (final f in infos) {
      final name = f.path.split('/').last.replaceAll('.xml', '');
      expect(manifest, contains('@xml/$name'), reason: '$name must stay in the manifest');
    }
  });

  // Tile: flat colours, no gradients, and the same rim / face colours as the palette
  // swatches in Settings → Appearance, so the widget looks like what the user picked.
  test('Tile widget: solid colours that match the app palette', () {
    final settings = File('lib/features/settings/settings_screen.dart').readAsStringSync();
    final palettes = RegExp(r"_TileTheme\('(\w+)', '\w+', Color\(0x(\w{8})\), Color\(0x(\w{8})\)")
        .allMatches(settings)
        .toList();
    expect(palettes.length, 7);
    String argb(String hex) => '#${hex.toUpperCase()}';
    for (final p in palettes) {
      final id = p.group(1)!, face = argb(p.group(2)!), rim = argb(p.group(3)!);
      for (final size in ['s', 'm', 'w', 'face']) {
        final xml = File('$res/drawable/tile_${id}_$size.xml').readAsStringSync();
        expect(xml.contains('<gradient'), isFalse, reason: 'tile_${id}_$size has a gradient');
        if (size != 'face') expect(xml, contains('android:color="$rim"'), reason: 'tile_${id}_$size rim');
        if (size != 'w') expect(xml, contains('android:color="$face"'), reason: 'tile_${id}_$size face');
      }
    }
    final kt = File('android/app/src/main/kotlin/com/kulmis/salaad/widget/Widgets.kt').readAsStringSync();
    for (final p in palettes) {
      expect(kt, contains('"${p.group(1)}" to (0x${p.group(3)!.toUpperCase()}.toInt() to 0x${p.group(2)!.toUpperCase()}.toInt())'),
          reason: 'badge colours for ${p.group(1)} must match the app palette');
    }
  });
}
