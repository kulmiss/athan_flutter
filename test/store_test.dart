import 'package:salaad/platform/store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final day0 = DateTime(2026, 11, 1, 9);

  /// [opens] app starts spread over [days] days, starting at [day0].
  StoreState used({required int opens, required int days}) {
    var s = const StoreState();
    for (var i = 0; i < opens; i++) {
      s = ReviewPolicy.recordUse(s, day0.add(Duration(hours: (days * 24 * i / opens).floor())));
    }
    return s;
  }

  bool ask(StoreState s, DateTime at, {bool healthy = true, bool near = false}) =>
      ReviewPolicy.shouldAsk(s, at, appHealthy: healthy, nearAthan: near);

  group('ReviewPolicy', () {
    test('counts every open, and each day once', () {
      var s = ReviewPolicy.recordUse(const StoreState(), day0);
      s = ReviewPolicy.recordUse(s, day0.add(const Duration(hours: 5)));
      expect(s.opens, 2);
      expect(s.useDays, 1);
      s = ReviewPolicy.recordUse(s, day0.add(const Duration(days: 1)));
      expect(s.opens, 3);
      expect(s.useDays, 2);
      expect(s.firstUse, DateTime(2026, 11, 1));
    });

    test('needs 10 or more opens', () {
      final later = day0.add(const Duration(days: 30));
      expect(ask(used(opens: 9, days: 20), later), isFalse);
      expect(ask(used(opens: 10, days: 20), later), isTrue);
    });

    test('needs 7 days since the first open, even with many opens', () {
      final s = used(opens: 30, days: 2);
      expect(ask(s, day0.add(const Duration(days: 6))), isFalse);
      expect(ask(s, day0.add(const Duration(days: 7))), isTrue);
    });

    test('never close to an Athan, never when the reliability check has problems', () {
      final s = used(opens: 12, days: 10);
      final at = day0.add(const Duration(days: 12));
      expect(ask(s, at, near: true), isFalse);
      expect(ask(s, at, healthy: false), isFalse);
    });

    test('isNearAthan: 10 minutes after a prayer time, 3 minutes before the next', () {
      final asr = DateTime(2026, 11, 20, 15, 30);
      final maghrib = DateTime(2026, 11, 20, 18, 0);
      expect(ReviewPolicy.isNearAthan(asr.add(const Duration(minutes: 2)), asr, maghrib), isTrue);
      expect(ReviewPolicy.isNearAthan(asr.add(const Duration(minutes: 9, seconds: 59)), asr, maghrib), isTrue);
      expect(ReviewPolicy.isNearAthan(asr.add(const Duration(minutes: 10)), asr, maghrib), isFalse);
      expect(ReviewPolicy.isNearAthan(maghrib.subtract(const Duration(minutes: 4)), asr, maghrib), isFalse);
      expect(ReviewPolicy.isNearAthan(maghrib.subtract(const Duration(minutes: 2)), asr, maghrib), isTrue);
    });

    test('at most once every 3 months (90 days), and 3 times in total', () {
      final now = day0.add(const Duration(days: 12));
      var s = used(opens: 12, days: 10).copyWith(lastReviewAsk: now, reviewAsks: 1);
      expect(ask(s, now.add(const Duration(days: 89))), isFalse);
      expect(ask(s, now.add(const Duration(days: 90))), isTrue);
      s = s.copyWith(reviewAsks: 3);
      expect(ask(s, now.add(const Duration(days: 400))), isFalse);
    });
  });

  group('UpdatePolicy', () {
    UpdateKind decide({StoreState s = const StoreState(), int code = 20, int priority = 0, bool imm = true, bool flex = true, DateTime? now}) =>
        UpdatePolicy.decide(
          state: s,
          now: now ?? day0,
          versionCode: code,
          priority: priority,
          immediateAllowed: imm,
          flexibleAllowed: flex,
        );

    test('normal updates download in the background', () {
      expect(decide(), UpdateKind.flexible);
    });

    test('critical updates (Play priority 4-5) are immediate', () {
      expect(decide(priority: 4), UpdateKind.immediate);
      expect(decide(priority: 5), UpdateKind.immediate);
    });

    test('respects "No thanks" for 3 days, for that version only', () {
      final s = const StoreState().copyWith(declinedVersion: 20, declinedAt: day0);
      expect(decide(s: s, now: day0.add(const Duration(days: 2))), UpdateKind.none);
      expect(decide(s: s, now: day0.add(const Duration(days: 3))), UpdateKind.flexible);
      expect(decide(s: s, code: 21, now: day0.add(const Duration(days: 1))), UpdateKind.flexible);
      // A critical fix is never held back.
      expect(decide(s: s, priority: 5, now: day0.add(const Duration(hours: 1))), UpdateKind.immediate);
    });

    test('nothing allowed means nothing shown', () {
      expect(decide(imm: false, flex: false), UpdateKind.none);
    });

    test('checks at most every 12 hours', () {
      final s = const StoreState().copyWith(lastUpdateCheck: day0);
      expect(UpdatePolicy.shouldCheck(const StoreState(), day0), isTrue);
      expect(UpdatePolicy.shouldCheck(s, day0.add(const Duration(hours: 11))), isFalse);
      expect(UpdatePolicy.shouldCheck(s, day0.add(const Duration(hours: 12))), isTrue);
      // Clock moved backwards (time zone or manual change): check again.
      expect(UpdatePolicy.shouldCheck(s, day0.subtract(const Duration(days: 1))), isTrue);
    });
  });

  test('state survives a save and load', () {
    final s = used(opens: 4, days: 4).copyWith(lastReviewAsk: day0, reviewAsks: 2, lastUpdateCheck: day0, declinedVersion: 7, declinedAt: day0);
    final back = StoreState.fromJson(s.toJson());
    expect(back.toJson(), s.toJson());
    expect(StoreState.fromJson(const {}).useDays, 0);
  });

  test('off in tests and outside Android', () {
    expect(Store.enabled, isFalse);
  });
}
