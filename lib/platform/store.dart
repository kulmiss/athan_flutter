import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:in_app_update/in_app_update.dart';

/// Google Play in-app update and in-app review.
///
/// Both go through the Google Play Store app on the phone. Salaad sends no
/// personal data; it only asks Play "is there a newer version?" and "show
/// your rating window". Nothing here runs outside a Play install on Android
/// (debug builds, sideloads and tests just skip it quietly).
class Store {
  Store._();

  /// Turned off in tests and on non-Android platforms.
  static bool get enabled => debugEnabled ?? (!kIsWeb && Platform.isAndroid);
  @visibleForTesting
  static bool? debugEnabled;

  static const _key = 'store_state';

  static StoreState read(Box<String> box) {
    try {
      final raw = box.get(_key);
      if (raw != null) return StoreState.fromJson(jsonDecode(raw) as Map<String, Object?>);
    } catch (_) {}
    return const StoreState();
  }

  static void write(Box<String> box, StoreState s) => box.put(_key, jsonEncode(s.toJson()));

  // ---------------------------------------------------------------- update

  static StreamSubscription<InstallStatus>? _installSub;
  static bool _checking = false;

  /// Checks Google Play for a newer version (at most every 12 hours).
  /// Called at start and each time the app comes back to the front.
  ///
  /// * Play priority 4–5 (set when publishing a critical prayer-time fix):
  ///   Play's full-screen immediate update.
  /// * Anything else: Play's flexible update. It downloads in the
  ///   background while the app keeps working, then [onDownloaded] is
  ///   called so the app can offer "Restart".
  /// If the person says "No thanks", Salaad waits 3 days before asking about
  /// that same version again.
  ///
  /// Always, whatever the 12-hour wait says: a finished download offers
  /// Restart, and an immediate update that was left with Home is resumed
  /// (Play's rule for immediate updates).
  static Future<void> checkForUpdate(Box<String> box, {required VoidCallback onDownloaded, DateTime? now}) async {
    if (!enabled || _checking) return;
    _checking = true;
    final t = now ?? DateTime.now();
    final before = read(box);
    var s = before;
    try {
      final info = await InAppUpdate.checkForUpdate();
      // A download finished earlier (app was closed before restarting).
      if (info.installStatus == InstallStatus.downloaded) {
        onDownloaded();
        return;
      }
      if (info.updateAvailability == UpdateAvailability.developerTriggeredUpdateInProgress) {
        await InAppUpdate.performImmediateUpdate();
        return;
      }
      if (!UpdatePolicy.shouldCheck(s, t)) return;
      s = s.copyWith(lastUpdateCheck: t);
      write(box, s);
      if (info.updateAvailability != UpdateAvailability.updateAvailable) return;
      final code = info.availableVersionCode ?? 0;
      final kind = UpdatePolicy.decide(
        state: s,
        now: t,
        versionCode: code,
        priority: info.updatePriority,
        immediateAllowed: info.immediateUpdateAllowed,
        flexibleAllowed: info.flexibleUpdateAllowed,
      );
      switch (kind) {
        case UpdateKind.none:
          return;
        case UpdateKind.immediate:
          final r = await InAppUpdate.performImmediateUpdate();
          if (r == AppUpdateResult.userDeniedUpdate) write(box, s.copyWith(declinedVersion: code, declinedAt: t));
          if (r == AppUpdateResult.inAppUpdateFailed) write(box, before); // try again next time
        case UpdateKind.flexible:
          _installSub ??= InAppUpdate.installUpdateListener.listen((st) {
            if (st == InstallStatus.downloaded) onDownloaded();
          });
          final r = await InAppUpdate.startFlexibleUpdate();
          if (r == AppUpdateResult.userDeniedUpdate) write(box, s.copyWith(declinedVersion: code, declinedAt: t));
          if (r == AppUpdateResult.inAppUpdateFailed) write(box, before); // try again next time
      }
    } catch (e) {
      // Not installed from Play, Play Store missing, offline... never a problem.
      // Play gave no usable answer, so the 12-hour wait does not start.
      if (read(box).lastUpdateCheck == t) write(box, before);
      _log('in-app update skipped: $e');
    } finally {
      _checking = false;
    }
  }

  /// Installs a downloaded flexible update (the app restarts).
  static Future<void> completeUpdate() async {
    if (!enabled) return;
    try {
      await InAppUpdate.completeFlexibleUpdate();
    } catch (e) {
      _log('complete update failed: $e');
    }
  }

  // ---------------------------------------------------------------- review

  /// Counts today as a day the app was used. Call once per app start.
  static StoreState recordUse(Box<String> box, {DateTime? now}) {
    final s = ReviewPolicy.recordUse(read(box), now ?? DateTime.now());
    write(box, s);
    return s;
  }

  /// Shows Google Play's rating window if the moment is right
  /// (see [ReviewPolicy.shouldAsk]). Google also limits how often it really
  /// appears, so it may show nothing; that is normal.
  static Future<bool> maybeAskForReview(Box<String> box,
      {required bool appHealthy, required bool nearAthan, DateTime? now}) async {
    if (!enabled) return false;
    final t = now ?? DateTime.now();
    final s = read(box);
    if (!ReviewPolicy.shouldAsk(s, t, appHealthy: appHealthy, nearAthan: nearAthan)) return false;
    try {
      final review = InAppReview.instance;
      if (!await review.isAvailable()) return false;
      write(box, s.copyWith(lastReviewAsk: t, reviewAsks: s.reviewAsks + 1));
      await review.requestReview();
      return true;
    } catch (e) {
      _log('in-app review skipped: $e');
      return false;
    }
  }

  /// "Rate Salaad" in About: always opens the Play Store page.
  static Future<void> openStorePage() async {
    try {
      await InAppReview.instance.openStoreListing();
    } catch (e) {
      _log('open store failed: $e');
    }
  }
}

enum UpdateKind { none, flexible, immediate }

/// What Salaad remembers about updates and rating requests (a few numbers,
/// on this phone only).
@immutable
class StoreState {
  const StoreState({
    this.firstUse,
    this.opens = 0,
    this.useDays = 0,
    this.lastUseDay,
    this.lastReviewAsk,
    this.reviewAsks = 0,
    this.lastUpdateCheck,
    this.declinedVersion = 0,
    this.declinedAt,
  });

  final DateTime? firstUse;

  /// App starts (each cold start of the app counts once).
  final int opens;
  final int useDays;
  final DateTime? lastUseDay;
  final DateTime? lastReviewAsk;
  final int reviewAsks;
  final DateTime? lastUpdateCheck;
  final int declinedVersion;
  final DateTime? declinedAt;

  StoreState copyWith({
    DateTime? firstUse,
    int? opens,
    int? useDays,
    DateTime? lastUseDay,
    DateTime? lastReviewAsk,
    int? reviewAsks,
    DateTime? lastUpdateCheck,
    int? declinedVersion,
    DateTime? declinedAt,
  }) =>
      StoreState(
        firstUse: firstUse ?? this.firstUse,
        opens: opens ?? this.opens,
        useDays: useDays ?? this.useDays,
        lastUseDay: lastUseDay ?? this.lastUseDay,
        lastReviewAsk: lastReviewAsk ?? this.lastReviewAsk,
        reviewAsks: reviewAsks ?? this.reviewAsks,
        lastUpdateCheck: lastUpdateCheck ?? this.lastUpdateCheck,
        declinedVersion: declinedVersion ?? this.declinedVersion,
        declinedAt: declinedAt ?? this.declinedAt,
      );

  static DateTime? _d(Object? v) => v is int ? DateTime.fromMillisecondsSinceEpoch(v) : null;

  factory StoreState.fromJson(Map<String, Object?> j) => StoreState(
        firstUse: _d(j['firstUse']),
        opens: j['opens'] as int? ?? 0,
        useDays: j['useDays'] as int? ?? 0,
        lastUseDay: _d(j['lastUseDay']),
        lastReviewAsk: _d(j['lastReviewAsk']),
        reviewAsks: j['reviewAsks'] as int? ?? 0,
        lastUpdateCheck: _d(j['lastUpdateCheck']),
        declinedVersion: j['declinedVersion'] as int? ?? 0,
        declinedAt: _d(j['declinedAt']),
      );

  Map<String, Object?> toJson() => {
        'firstUse': firstUse?.millisecondsSinceEpoch,
        'opens': opens,
        'useDays': useDays,
        'lastUseDay': lastUseDay?.millisecondsSinceEpoch,
        'lastReviewAsk': lastReviewAsk?.millisecondsSinceEpoch,
        'reviewAsks': reviewAsks,
        'lastUpdateCheck': lastUpdateCheck?.millisecondsSinceEpoch,
        'declinedVersion': declinedVersion,
        'declinedAt': declinedAt?.millisecondsSinceEpoch,
      };
}

/// When to check for updates and which kind to use. Pure, so it is tested.
class UpdatePolicy {
  UpdatePolicy._();

  static const checkEvery = Duration(hours: 12);
  static const declineWait = Duration(days: 3);

  /// Play priority from this value up gets the immediate update.
  static const immediatePriority = 4;

  static bool shouldCheck(StoreState s, DateTime now) {
    final last = s.lastUpdateCheck;
    return last == null || now.difference(last) >= checkEvery || now.isBefore(last);
  }

  static UpdateKind decide({
    required StoreState state,
    required DateTime now,
    required int versionCode,
    required int priority,
    required bool immediateAllowed,
    required bool flexibleAllowed,
  }) {
    final declinedAt = state.declinedAt;
    final recentlyDeclined = state.declinedVersion == versionCode &&
        declinedAt != null &&
        now.difference(declinedAt) < declineWait &&
        !now.isBefore(declinedAt);
    if (priority >= immediatePriority && immediateAllowed) return UpdateKind.immediate;
    if (recentlyDeclined) return UpdateKind.none;
    if (flexibleAllowed) return UpdateKind.flexible;
    if (immediateAllowed && priority >= 2) return UpdateKind.immediate;
    return UpdateKind.none;
  }
}

/// When to show Google Play's rating window. Pure, so it is tested.
///
/// Only after real use: at least 7 days since the first day and 10 or more
/// app opens, the reliability check all green (no point asking someone whose
/// Athan is being blocked) and never close to an Athan (10 minutes after a
/// prayer time until 3 minutes before the next). At most once every 3 months
/// (90 days), and at most 3 times in total.
class ReviewPolicy {
  ReviewPolicy._();

  static const minOpens = 10;
  static const minAgeDays = 7;
  static const gapDays = 90;
  static const maxAsks = 3;
  static const afterPrayer = Duration(minutes: 10);
  static const beforePrayer = Duration(minutes: 3);

  /// True from a prayer time until [afterPrayer] later, and in the
  /// [beforePrayer] window before the next one: an Athan may be playing.
  static bool isNearAthan(DateTime now, DateTime previousPrayer, DateTime nextPrayer) =>
      now.difference(previousPrayer) < afterPrayer || nextPrayer.difference(now) < beforePrayer;

  static DateTime _day(DateTime t) => DateTime(t.year, t.month, t.day);

  /// Call once per app start: counts the open and the day.
  static StoreState recordUse(StoreState s, DateTime now) {
    final today = _day(now);
    final first = s.firstUse ?? today;
    final opened = s.copyWith(firstUse: first, opens: s.opens + 1);
    if (s.lastUseDay != null && _day(s.lastUseDay!) == today) return opened;
    return opened.copyWith(lastUseDay: today, useDays: s.useDays + 1);
  }

  static bool shouldAsk(StoreState s, DateTime now, {required bool appHealthy, required bool nearAthan}) {
    if (!appHealthy || nearAthan) return false;
    if (s.reviewAsks >= maxAsks) return false;
    if (s.opens < minOpens) return false;
    final first = s.firstUse;
    if (first == null || _day(now).difference(first).inDays < minAgeDays) return false;
    final last = s.lastReviewAsk;
    if (last != null && now.difference(last).inDays < gapDays) return false;
    return true;
  }
}

/// Error notes for development only; release builds print nothing.
void _log(String message) {
  if (kDebugMode) debugPrint(message);
}
