import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/ui/perf.dart';

/// Reliability checklist reported by the Android side.
@immutable
class ReliabilityStatus {
  const ReliabilityStatus({
    required this.notifications,
    required this.exactAlarm,
    required this.batteryUnrestricted,
    required this.dndAccess,
    required this.aggressiveOem,
    required this.manufacturer,
    this.helpUrl = 'https://dontkillmyapp.com/',
  });

  final bool notifications;
  final bool exactAlarm;
  final bool batteryUnrestricted;
  final bool dndAccess;
  final bool aggressiveOem;
  final String manufacturer;

  /// Illustrated, brand-specific background-activity steps (dontkillmyapp.com).
  final String helpUrl;

  /// Things that can actually stop the Athan from sounding on time.
  int get criticalIssues => [notifications, exactAlarm, batteryUnrestricted].where((ok) => !ok).length;

  static const unknown = ReliabilityStatus(
    notifications: true, exactAlarm: true, batteryUnrestricted: true,
    dndAccess: true, aggressiveOem: false, manufacturer: '',
  );

  factory ReliabilityStatus.fromMap(Map<Object?, Object?> m) => ReliabilityStatus(
        notifications: m['notifications'] == true,
        exactAlarm: m['exactAlarm'] == true,
        batteryUnrestricted: m['batteryUnrestricted'] == true,
        dndAccess: m['dndAccess'] == true,
        aggressiveOem: m['aggressiveOem'] == true,
        manufacturer: '${m['manufacturer'] ?? ''}',
        helpUrl: '${m['helpUrl'] ?? 'https://dontkillmyapp.com/'}',
      );
}

/// Thin, typed wrapper over the `waqt/native` channel (MainActivity.kt).
/// Every call is failure-tolerant: the UI must never crash because a
/// platform call failed on an exotic ROM.
class NativeBridge {
  const NativeBridge._();

  static const _ch = MethodChannel('waqt/native');
  static const _heading = EventChannel('waqt/heading');
  static const _player = EventChannel('waqt/player');
  static const _radio = EventChannel('waqt/radio');

  static Future<T?> _call<T>(String method, [Object? args]) async {
    try {
      return await _ch.invokeMethod<T>(method, args);
    } on PlatformException catch (e) {
      if (kDebugMode) debugPrint('NativeBridge.$method failed: ${e.message}');
      return null;
    } on MissingPluginException {
      return null; // tests / non-Android
    }
  }

  /// Device tier for Lite mode. Never throws; defaults to "not low-end".
  static Future<bool> isLowEndDevice() async {
    final m = await _call<Map<Object?, Object?>>('deviceClass');
    if (m == null) return false;
    return Perf.classify(
      lowRam: m['lowRam'] == true,
      totalMemMb: (m['totalMemMb'] as num?)?.toInt() ?? 0,
      cores: (m['cores'] as num?)?.toInt() ?? 8,
      sdk: (m['sdk'] as num?)?.toInt() ?? 34,
    );
  }

  static Future<void> syncConfig(String json) => _call<bool>('syncConfig', json);

  static Future<ReliabilityStatus> status() async {
    final m = await _call<Map<Object?, Object?>>('status');
    return m == null ? ReliabilityStatus.unknown : ReliabilityStatus.fromMap(m);
  }

  static Future<bool> requestNotifications() async => await _call<bool>('requestNotifications') ?? false;
  static Future<void> openExactAlarmSettings() => _call('openExactAlarmSettings');
  static Future<void> requestBatteryExemption() => _call('requestBatteryExemption');
  /// "vendor" (OEM autostart screen), "app" (app's system settings) or "none".
  static Future<String> openAutostart() async => await _call<String>('openAutostart') ?? 'none';
  static Future<void> openAppSettings() => _call('openAppSettings');

  /// Opens Android's share sheet with [text].
  static Future<void> shareText(String text) => _call('shareText', text);

  /// Opens Android's share sheet with a PNG (e.g. a daily card) and a caption.
  static Future<bool> shareImage(Uint8List png, String text) async =>
      await _call<bool>('shareImage', {'png': png, 'text': text}) ?? false;

  /// Schedules a real test Athan through the alarm path. Returns fire time (ms).
  static Future<int> scheduleTestAthan({int seconds = 10}) async =>
      await _call<int>('scheduleTest', {'seconds': seconds}) ?? 0;

  static Future<bool> openUrl(String url) async => await _call<bool>('openUrl', url) ?? false;
  static Future<void> openDndAccess() => _call('openDndAccess');
  static Future<void> openNotificationSettings() => _call('openNotificationSettings');

  static Future<List<String>> listSounds() async =>
      (await _call<List<Object?>>('listSounds'))?.map((e) => '$e').toList() ?? const [];

  static Future<bool> previewSound(String sound, int prayer) async =>
      await _call<bool>('previewSound', {'sound': sound, 'prayer': prayer}) ?? false;
  static Future<void> stopSound() => _call('stopSound');

  /// Starts Quran Radio (native RadioService). [urls] are tried in order.
  static Future<bool> radioPlay({required String id, required String name, required List<String> urls}) async =>
      await _call<bool>('radioPlay', {'id': id, 'name': name, 'urls': urls}) ?? false;
  static Future<void> radioStop() => _call('radioStop');

  /// Radio state: idle, buffering, playing, athan (paused for the Athan) or error.
  static Stream<({String state, String? id})> radioState() =>
      _radio.receiveBroadcastStream().map((e) {
        final m = e as Map<Object?, Object?>;
        return (state: '${m['state'] ?? 'idle'}', id: m['id'] as String?);
      });

  /// Diagnostics (Settings → About → tap the version 7 times).
  static Future<int> reportFirstFrame() async => await _call<int>('firstFrame') ?? -1;
  static Future<Map<Object?, Object?>?> diagnostics() => _call<Map<Object?, Object?>>('diagnostics');
  static Future<void> clearDiagnostics() => _call('clearDiagnostics');

  /// Location the native travel monitor switched to while the app was closed.
  static Future<(double, double)?> consumeLocationUpdate() async {
    final v = await _call<String>('consumeLocationUpdate');
    if (v == null) return null;
    final parts = v.split(',');
    if (parts.length != 2) return null;
    final lat = double.tryParse(parts[0]), lng = double.tryParse(parts[1]);
    return (lat == null || lng == null) ? null : (lat, lng);
  }

  /// Athan preview/playback state from the native player.
  static Stream<({bool playing, String? sound})> playerState() =>
      _player.receiveBroadcastStream().map((e) {
        final m = e as Map<Object?, Object?>;
        return (playing: m['playing'] == true, sound: m['sound'] as String?);
      });

  /// True-north heading in degrees, magnetometer accuracy (0..3) and
  /// whether a nearby magnet/metal is distorting the compass.
  /// [source] names the sensors used (for Diagnostics), e.g. "accel+mag (no gyroscope)".
  static Stream<({double heading, int accuracy, bool interference, String source})> heading(double lat, double lng) =>
      _heading.receiveBroadcastStream({'lat': lat, 'lng': lng}).map((e) {
        final m = e as Map<Object?, Object?>;
        return (
          heading: (m['h'] as num).toDouble(),
          accuracy: (m['a'] as num).toInt(),
          interference: m['i'] == true,
          source: '${m['s'] ?? ''}',
        );
      });
}
