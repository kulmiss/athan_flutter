import 'package:flutter_test/flutter_test.dart';

import 'app_harness.dart';

/// Language picker order: English, العربية, Soomaali, አማርኛ, Afaan Oromoo.
void main() {
  testWidgets('Amharic comes before Afaan Oromoo', (t) async {
    final h = await AppHarness.open(t, settings: {'onboarded': false, 'language': '', 'location': null});
    await h.pump(t);
    for (var i = 0; i < 10; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump(const Duration(milliseconds: 100));
    }
    double y(String name) => t.getTopLeft(find.text(name).first).dy;
    final order = ['English', 'العربية', 'Soomaali', 'አማርኛ', 'Afaan Oromoo'];
    for (var i = 1; i < order.length; i++) {
      expect(y(order[i - 1]), lessThan(y(order[i])), reason: '${order[i - 1]} above ${order[i]}');
    }
    await AppHarness.close(t);
  });
}
