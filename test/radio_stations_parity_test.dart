import 'dart:io';

import 'package:athan/features/radio/radio_stations.dart';
import 'package:flutter_test/flutter_test.dart';

/// The home-screen radio widget keeps its own copy of the station list
/// (RadioStations.kt). It must match the app's list exactly, in order.
void main() {
  test('Kotlin and Dart radio station lists match', () {
    final kt = File('android/app/src/main/kotlin/com/kulmis/athan/athan/alarm/RadioStations.kt').readAsStringSync();
    final native = RegExp(r'Station\("([^"]+)", "([^"]+)", "([^"]+)", "([^"]+)"\)')
        .allMatches(kt)
        .map((m) => [m.group(1), m.group(2), m.group(3), m.group(4)])
        .toList();
    final dart = [for (final s in RadioStation.all) [s.id, s.name, s.arabic, s.style]];
    expect(native, dart);
    expect(kt.contains('const val FEATURED = "${RadioStation.featured}"'), isTrue);
  });
}
