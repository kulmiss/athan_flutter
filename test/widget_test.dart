import 'package:salaad/core/ui/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('countdown formatting', () {
    expect(formatCountdown(const Duration(hours: 1, minutes: 2, seconds: 3)), '1:02:03');
    expect(formatCountdown(const Duration(minutes: 9, seconds: 5)), '09:05');
    expect(formatCountdown(const Duration(seconds: -4)), '00:00');
  });

  test('12/24h time formatting', () {
    final t = DateTime(2026, 1, 1, 13, 5);
    expect(formatTime(t, use24h: true), '13:05');
    expect(formatTime(t, use24h: false), '1:05');
    expect(formatTime(null, use24h: false), '--:--');
  });
}
