import 'dart:async';
import 'dart:io' show Platform;

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:hive_ce/hive_ce.dart';

import '../data/settings.dart';
import 'native_bridge.dart';

/// Firebase: Crashlytics (crash reports), Analytics (usage statistics) and
/// Cloud Messaging (announcements).
///
/// Each one follows its own switch in Settings → Privacy & data. All three
/// are also off in AndroidManifest.xml, so nothing is sent before the app has
/// read those switches (the SDKs remember the last choice natively, so a
/// crash in an Athan alarm with the app closed is still reported when the
/// switch is on).
///
/// Without android/app/google-services.json, Firebase does not start and
/// everything here quietly does nothing. Prayer times, the Athan and the
/// Qibla never depend on it.
class Telemetry {
  Telemetry._();

  static bool get supported => debugSupported ?? (!kIsWeb && Platform.isAndroid);
  @visibleForTesting
  static bool? debugSupported;

  static bool _ready = false;
  static bool get ready => _ready;
  static bool _usage = false;

  /// Topic changes need the internet. If the last try failed (offline), it is
  /// tried again on the next [retryIfPending] (app back in front).
  static bool _topicsPending = false;

  /// Network steps give up after this; they are retried later.
  static const netTimeout = Duration(seconds: 20);

  /// Shows a message that arrives while the app is open (set by AppShell).
  static void Function(String title, String body)? onForegroundMessage;

  /// Opens the Play Store page; set by AppShell (used by "update" messages).
  static VoidCallback? onUpdateMessage;

  /// Call once after the first frame.
  static Future<void> init(AppSettings s, Box<String> box) async {
    if (!supported || _ready) return;
    try {
      await Firebase.initializeApp();
      _ready = true;
    } catch (e) {
      _log('Firebase not configured: $e');
      return;
    }
    // Errors are only sent when crash reports are on (Crashlytics checks).
    final previous = FlutterError.onError;
    FlutterError.onError = (details) {
      FirebaseCrashlytics.instance.recordFlutterFatalError(details);
      previous?.call(details);
    };
    PlatformDispatcher.instance.onError = (error, stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return false; // keep the default logging too
    };
    FirebaseMessaging.onMessage.listen(_foreground);
    FirebaseMessaging.onMessageOpenedApp.listen(_opened);
    unawaited(FirebaseMessaging.instance.getInitialMessage().then((m) {
      if (m != null) _opened(m);
    }).catchError((_) {}));
    await apply(s, box);
  }

  /// Applies the three switches and the app language. Cheap; call on change.
  static Future<void> apply(AppSettings s, Box<String> box) async {
    if (!_ready) return;
    try {
      await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(s.crashReports);
      _usage = s.usageStats;
      await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(s.usageStats);
      if (s.usageStats) {
        await FirebaseAnalytics.instance.setUserProperty(name: 'app_language', value: s.appLang.name);
      }
      await FirebaseCrashlytics.instance.setCustomKey('app_language', s.appLang.name);
    } catch (e) {
      _log('Firebase settings not applied: $e');
    }
    // Crash reports and statistics need no internet now: Firebase keeps them on
    // the phone and sends them when a connection is available. Only the
    // announcement topics need the internet at the moment they change.
    try {
      await _syncTopics(s, box).timeout(netTimeout);
      _topicsPending = false;
    } catch (e) {
      _topicsPending = true;
      _log('Announcement topics not synced yet (offline?): $e');
    }
  }

  /// Call when the app comes back to the front: finishes a topic change that
  /// failed while the phone was offline.
  static Future<void> retryIfPending(AppSettings s, Box<String> box) async {
    if (_ready && _topicsPending) await apply(s, box);
  }

  /// Usage event. Sent only while usage statistics are on. Never pass
  /// location, names or free text here.
  static void log(String name, [Map<String, Object>? params]) {
    if (!_ready || !_usage) return;
    unawaited(FirebaseAnalytics.instance.logEvent(name: name, parameters: params).catchError((_) {}));
  }

  static void screen(String name) {
    if (!_ready || !_usage) return;
    unawaited(FirebaseAnalytics.instance.logScreenView(screenName: name).catchError((_) {}));
  }

  // ------------------------------------------------------------ messaging

  static const _topicsKey = 'push_topics';

  /// Topics for these settings: everyone, updates, and the app language.
  static Set<String> topicsFor(AppSettings s) =>
      s.announcements ? {PushTopics.all, PushTopics.updates, PushTopics.language(s.appLang.name)} : <String>{};

  static Future<void> _syncTopics(AppSettings s, Box<String> box) async {
    final m = FirebaseMessaging.instance;
    final want = topicsFor(s);
    final have = (box.get(_topicsKey) ?? '').split(',').where((t) => t.isNotEmpty).toSet();
    if (s.announcements) {
      await m.setAutoInitEnabled(true);
      if (have.isEmpty) await m.register(); // first time, or turned back on
    }
    for (final t in have.difference(want)) {
      await m.unsubscribeFromTopic(t);
    }
    for (final t in want.difference(have)) {
      await m.subscribeToTopic(t);
    }
    await box.put(_topicsKey, want.join(','));
    if (!s.announcements) {
      await m.setAutoInitEnabled(false);
      if (have.isNotEmpty) await m.unregister();
    }
  }

  static void _foreground(RemoteMessage msg) {
    final n = msg.notification;
    if (n == null) return;
    onForegroundMessage?.call(n.title ?? '', n.body ?? '');
  }

  static void _opened(RemoteMessage msg) {
    final link = PushTopics.linkFrom(msg.data);
    if (link != null) {
      unawaited(NativeBridge.openUrl(link.toString()));
    } else if (PushTopics.isUpdate(msg.data)) {
      onUpdateMessage?.call();
    }
  }
}

/// FCM topic names. Send from the Firebase console (Messaging → New
/// campaign → Topic), see README "Firebase".
class PushTopics {
  PushTopics._();
  static const all = 'all';
  static const updates = 'updates';
  static String language(String code) => 'lang_$code';

  /// A message with the custom data `type = update` opens the Play Store
  /// page when tapped.
  static bool isUpdate(Map<String, dynamic> data) => data['type'] == 'update';

  /// A message with the custom data `url = https://...` opens that page in
  /// the browser when tapped. Only https links are opened.
  static Uri? linkFrom(Map<String, dynamic> data) {
    final raw = data['url'];
    if (raw is! String) return null;
    final uri = Uri.tryParse(raw.trim());
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return null;
    return uri;
  }
}

/// Error notes for development only; release builds print nothing.
void _log(String message) {
  if (kDebugMode) debugPrint(message);
}
