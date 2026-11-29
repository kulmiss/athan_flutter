import 'dart:convert';

// ignore: deprecated_member_use (moved to package:material_ui; see README, Flutter version)
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';
import '../../core/ui/widgets.dart';
import '../../platform/native_bridge.dart';
import '../qibla/qibla_screen.dart';

/// Hidden measurements screen (Settings → About → tap the version 7 times).
///
/// Shows real numbers from this phone:
///  - Athan delay: due time → first sound (target: under 1 second)
///  - Alarm delay: due time → the app woken by Android
///  - Cold start: app process start → first frame on screen
///  - Qibla: frames per second while the dial turns
/// "Copy report" puts everything on the clipboard to send to the developer.
/// Nothing leaves the phone unless you paste it somewhere yourself.
class DiagnosticsScreen extends StatefulWidget {
  const DiagnosticsScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const DiagnosticsScreen()));

  @override
  State<DiagnosticsScreen> createState() => _DiagnosticsScreenState();
}

class _Event {
  _Event(this.kind, this.due, this.ms, this.prayer);
  final String kind; // "alarm" or "sound"
  final DateTime due;
  final int ms;
  final int prayer; // -1 = test
}

class _DiagnosticsScreenState extends State<DiagnosticsScreen> {
  Map<Object?, Object?>? _data;
  List<_Event> _events = const [];
  List<int> _starts = const [];

  static const _names = ['Fajr', 'Sunrise', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final d = await NativeBridge.diagnostics();
    if (!mounted) return;
    List<dynamic> parse(Object? raw) {
      try {
        return jsonDecode('${raw ?? '[]'}') as List<dynamic>;
      } catch (_) {
        return const [];
      }
    }

    setState(() {
      _data = d;
      _events = [
        for (final e in parse(d?['events']).cast<Map<String, dynamic>>())
          _Event('${e['kind']}', DateTime.fromMillisecondsSinceEpoch((e['due'] as num).toInt()),
              (e['ms'] as num).toInt(), (e['prayer'] as num?)?.toInt() ?? -1),
      ].reversed.toList();
      _starts = [for (final e in parse(d?['coldStarts']).cast<Map<String, dynamic>>()) (e['ms'] as num).toInt()];
    });
  }

  static int? _median(List<int> v) {
    if (v.isEmpty) return null;
    final s = [...v]..sort();
    return s[s.length ~/ 2];
  }

  static int? _max(List<int> v) => v.isEmpty ? null : v.reduce((a, b) => a > b ? a : b);

  String _report() {
    final sound = _events.where((e) => e.kind == 'sound').map((e) => e.ms).toList();
    final alarm = _events.where((e) => e.kind == 'alarm').map((e) => e.ms).toList();
    final fps = QiblaScreen.measuredFps;
    final b = StringBuffer()
      ..writeln('Athan diagnostics')
      ..writeln('Device: ${_data?['device'] ?? '?'}')
      ..writeln('Exact alarms allowed: ${_data?['exactAlarms']} · Alarm-clock mode: ${_data?['alarmClockMode']}')
      ..writeln('Athan delay (due → sound) ms: median ${_median(sound) ?? '-'}, max ${_max(sound) ?? '-'}, n=${sound.length}')
      ..writeln('Alarm delay (due → app woken) ms: median ${_median(alarm) ?? '-'}, max ${_max(alarm) ?? '-'}, n=${alarm.length}')
      ..writeln('Cold start ms: median ${_median(_starts) ?? '-'}, all $_starts')
      ..writeln('Qibla fps: ${fps == null ? 'not measured' : fps.toStringAsFixed(0)}')
      ..writeln('Qibla compass: ${QiblaScreen.compassSource ?? 'Qibla page not opened yet'}')
      ..writeln('Events (newest first):');
    for (final e in _events) {
      b.writeln('  ${e.kind} ${e.prayer < 0 ? 'test' : _names[e.prayer.clamp(0, 5)]} due ${_hms(e.due)} +${e.ms} ms');
    }
    return b.toString();
  }

  static String _hms(DateTime t) =>
      '${t.year}-${_two(t.month)}-${_two(t.day)} ${_two(t.hour)}:${_two(t.minute)}:${_two(t.second)}';
  static String _two(int n) => n.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    final sound = _events.where((e) => e.kind == 'sound').map((e) => e.ms).toList();
    final alarm = _events.where((e) => e.kind == 'alarm').map((e) => e.ms).toList();
    final fps = QiblaScreen.measuredFps;

    Widget metric(String label, String value, String hint, {bool? good}) => SoftCard(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(hint, style: TextStyle(color: c.muted, fontSize: 12.5)),
              ]),
            ),
            const SizedBox(width: 12),
            Text(value,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: good == null ? null : (good ? c.emerald : const Color(0xFFE5484D)),
                )),
          ]),
        );

    final ms = _median(sound);
    return Scaffold(
      appBar: AppBar(title: const Text('Diagnostics'), actions: [
        IconButton(tooltip: 'Refresh', onPressed: _load, icon: const Icon(Icons.refresh_rounded)),
      ]),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
        Text('${_data?['device'] ?? ''}', style: TextStyle(color: c.muted, fontSize: 12.5)),
        Text(
          'Exact alarms: ${_data?['exactAlarms'] == true ? 'allowed' : 'NOT allowed'} · '
          'Alarm-clock mode: ${_data?['alarmClockMode'] == true ? 'on' : 'off'}',
          style: TextStyle(color: c.muted, fontSize: 12.5),
        ),
        const SizedBox(height: 12),
        metric('Athan delay', ms == null ? '–' : '$ms ms',
            'Due time → first sound. Median of ${sound.length}; max ${_max(sound) ?? '–'} ms. Target < 1000 ms.',
            good: ms == null ? null : ms < 1000),
        const SizedBox(height: 8),
        metric('Alarm delay', _median(alarm) == null ? '–' : '${_median(alarm)} ms',
            'Due time → app woken by Android. Max ${_max(alarm) ?? '–'} ms.'),
        const SizedBox(height: 8),
        metric('Cold start', _median(_starts) == null ? '–' : '${_median(_starts)} ms',
            'App start → first frame. Close the app from Recents, open it, then refresh.'),
        const SizedBox(height: 8),
        metric('Qibla smoothness', fps == null ? '–' : '${fps.toStringAsFixed(0)} fps',
            'Open the Qibla tab and turn the phone, then come back.'),
        const SizedBox(height: 10),
        metric('Qibla compass', QiblaScreen.compassSource ?? '–',
            'Which sensors turn the dial. Without a gyroscope it uses accelerometer + magnetometer.'),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: () async {
            await NativeBridge.scheduleTestAthan(seconds: 15);
            if (context.mounted) showToast(context, 'Lock the phone now. The Athan plays in 15 s.', icon: Icons.lock_clock);
          },
          icon: const Icon(Icons.timer_outlined),
          label: const Text('Test the Athan delay (15 s, lock the phone)'),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: _report()));
                if (context.mounted) showToast(context, 'Report copied', icon: Icons.copy_rounded);
              },
              icon: const Icon(Icons.copy_rounded, size: 18),
              label: const Text('Copy report'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () async {
                await NativeBridge.clearDiagnostics();
                await _load();
              },
              icon: const Icon(Icons.delete_outline_rounded, size: 18),
              label: const Text('Clear'),
            ),
          ),
        ]),
        const SizedBox(height: 16),
        if (_events.isNotEmpty) Text('Recent', style: TextStyle(color: c.muted, fontWeight: FontWeight.w700)),
        for (final e in _events)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(children: [
              Icon(e.kind == 'sound' ? Icons.volume_up_rounded : Icons.alarm_rounded, size: 16, color: c.muted),
              const SizedBox(width: 8),
              Expanded(
                child: Text('${e.prayer < 0 ? 'Test' : _names[e.prayer.clamp(0, 5)]} · ${_hms(e.due)}',
                    style: const TextStyle(fontSize: 13)),
              ),
              Text('+${e.ms} ms',
                  style: TextStyle(
                    fontSize: 13,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: e.ms < 1000 ? c.emerald : const Color(0xFFE5484D),
                  )),
            ]),
          ),
      ]),
    );
  }
}
