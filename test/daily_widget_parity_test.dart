import 'dart:io';

import 'package:salaad/data/daily_content.dart';
import 'package:flutter_test/flutter_test.dart';

/// The home-screen widget (Kotlin, DailyContent.pick) must show the same Ayah and Dua
/// as the app. Same table as android/app/src/test/.../DailyWidgetTest.kt.
void main() {
  test('the widget and the app pick the same card every day', () {
    for (final (day, n, salt, want) in [
    (0, 59, 0, 0),
    (0, 44, 17, 19),
    (0, 1, 0, 0),
    (0, 2, 0, 0),
    (0, 10, 3, 1),
    (1, 59, 0, 36),
    (1, 44, 17, 2),
    (1, 1, 0, 0),
    (1, 2, 0, 1),
    (1, 10, 3, 8),
    (7, 59, 0, 16),
    (7, 44, 17, 32),
    (7, 1, 0, 0),
    (7, 2, 0, 1),
    (7, 10, 3, 0),
    (20409, 59, 0, 56),
    (20409, 44, 17, 6),
    (20409, 1, 0, 0),
    (20409, 2, 0, 1),
    (20409, 10, 3, 4),
    (20410, 59, 0, 33),
    (20410, 44, 17, 33),
    (20410, 1, 0, 0),
    (20410, 2, 0, 0),
    (20410, 10, 3, 1),
    (20774, 59, 0, 39),
    (20774, 44, 17, 5),
    (20774, 1, 0, 0),
    (20774, 2, 0, 0),
    (20774, 10, 3, 9),
    (99999, 59, 0, 20),
    (99999, 44, 17, 20),
    (99999, 1, 0, 0),
    (99999, 2, 0, 1),
    (99999, 10, 3, 4),
    ]) {
      expect(DailyContent.pick(day, n, salt: salt), want, reason: 'day=$day n=$n salt=$salt');
    }
  });

  test('the widget reads the file the app bundles', () {
    final kt = File('android/app/src/main/kotlin/com/kulmis/salaad/widget/Widgets.kt').readAsStringSync();
    expect(kt, contains('"flutter_assets/${DailyContent.asset}"'));
    expect(File(DailyContent.asset).existsSync(), isTrue);
  });
}
