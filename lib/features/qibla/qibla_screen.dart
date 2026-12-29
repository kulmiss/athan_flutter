import 'dart:async';
import 'dart:math' as math;

// ignore: deprecated_member_use (moved to package:material_ui; see README, Flutter version)
import 'package:flutter/material.dart';

import '../../app.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/prayer/qibla.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/haptics.dart';
import '../../platform/native_bridge.dart';
import '../../state/providers.dart';
import '../settings/location_sheet.dart';
import 'no_compass_dialog.dart';
import '../../l10n/tr.dart';

/// Qibla compass, smooth and clean.
///
/// Sensor fusion happens natively (rotation-vector sensor, declination
/// corrected). Readings only set a *target*; a frame ticker glides the dial
/// toward it with critically-damped easing, so the dial moves at the screen's
/// own frame rate (60/120 Hz) instead of jumping per sensor sample. The ticker
/// stops when the dial has settled, and sensors stop when the tab is hidden.
class QiblaScreen extends ConsumerStatefulWidget {
  const QiblaScreen({super.key, required this.active});

  /// Frames per second the dial actually animated at, measured while it was
  /// turning (for Settings → About → Diagnostics). null until measured.
  static double? measuredFps;

  /// Sensors the heading came from, or why there is none (for Diagnostics).
  static String? compassSource;

  /// No reading this long after starting: the compass is treated as missing.
  static const silentLimit = Duration(seconds: 5);
  final bool active;

  @override
  ConsumerState<QiblaScreen> createState() => _QiblaScreenState();
}

class _QiblaScreenState extends ConsumerState<QiblaScreen> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final _heading = ValueNotifier<double>(0); // what the dial shows
  final _offBy = ValueNotifier<int?>(null); // whole degrees to turn, signed; null until first reading
  final _accuracy = ValueNotifier<int>(3);
  final _interference = ValueNotifier<bool>(false);
  StreamSubscription<({double heading, int accuracy, bool interference, String source})>? _sub;
  Timer? _silent;
  late final Ticker _ticker = createTicker(_onFrame);
  Duration _last = Duration.zero;
  double _target = 0;
  double _qibla = 0;
  bool _primed = false;
  bool _aligned = false;
  bool _noCompass = false;

  static const _alignTolerance = 3.0;

  /// The app is on screen (not in the background).
  bool _visible = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.active) _listen();
  }

  @override
  void didUpdateWidget(QiblaScreen old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active && _visible) _listen();
    if (!widget.active && old.active) _stop();
  }

  /// The compass runs only while the Qibla tab is on screen. In the background
  /// (Home pressed) it stops: with a foreground service running (Keep the Athan
  /// running, Quran Radio) Android would keep delivering sensor events all day.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final visible = state == AppLifecycleState.resumed || state == AppLifecycleState.inactive;
    if (visible == _visible) return;
    _visible = visible;
    if (!visible) {
      _stop();
    } else if (widget.active) {
      _listen();
    }
  }

  void _listen() {
    final loc = ref.read(settingsProvider).effectiveLocation;
    _qibla = Qibla.bearing(loc.lat, loc.lng);
    _sub?.cancel();
    _silent?.cancel();
    // A compass that is listed but never reports (seen on some budget phones)
    // must not leave a frozen dial: after a few silent seconds, use the sun guide.
    _silent = Timer(QiblaScreen.silentLimit, () {
      QiblaScreen.compassSource = 'no reading after ${QiblaScreen.silentLimit.inSeconds} s';
      _noCompassFound();
    });
    _sub = NativeBridge.heading(loc.lat, loc.lng).listen(
      (e) {
        _silent?.cancel();
        if (e.source.isNotEmpty) QiblaScreen.compassSource = e.source;
        if (_noCompass && mounted) setState(() => _noCompass = false); // it woke up after all
        _interference.value = e.interference;
        _onReading(e.heading, e.accuracy);
      },
      // Many budget phones ship without a magnetometer: show the sun guide.
      onError: (Object _) {
        _silent?.cancel();
        QiblaScreen.compassSource = 'no compass sensor';
        _noCompassFound();
      },
    );
  }

  void _noCompassFound() {
    if (!mounted) return;
    setState(() => _noCompass = true);
    _explainNoCompass();
  }

  /// A friendly dialog the first time the Qibla page opens without a compass.
  void _explainNoCompass() {
    if (NoCompassDialog.shownThisRun || !widget.active) return;
    NoCompassDialog.shownThisRun = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.active) NoCompassDialog.show(context);
    });
  }

  void _stop() {
    _silent?.cancel();
    _sub?.cancel();
    _sub = null;
    _primed = false;
    if (_ticker.isActive) _ticker.stop();
  }

  void _onReading(double raw, int accuracy) {
    _accuracy.value = accuracy;
    if (!_primed) {
      _primed = true;
      _heading.value = raw;
      _target = raw;
      _update();
      return;
    }
    // Ignore sub-degree sensor noise so a still phone gives a still dial.
    if (_wrap(raw - _target).abs() < 0.5) return;
    _target = raw;
    if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  // FPS measurement: frames and time while the dial is moving.
  int _fpsFrames = 0;
  double _fpsTime = 0;

  void _onFrame(Duration elapsed) {
    final dt = _last == Duration.zero ? 1 / 60 : (elapsed - _last).inMicroseconds / 1e6;
    if (_last != Duration.zero && dt < 0.25) {
      _fpsFrames++;
      _fpsTime += dt;
      if (_fpsTime >= 1.0) {
        QiblaScreen.measuredFps = _fpsFrames / _fpsTime;
        _fpsFrames = 0;
        _fpsTime = 0;
      }
    }
    _last = elapsed;
    final delta = _wrap(_target - _heading.value);
    if (delta.abs() < 0.05) {
      _heading.value = _target;
      _ticker.stop();
    } else {
      // Frame-rate independent easing (about 0.15 s to settle).
      final k = 1 - math.exp(-dt * 14);
      _heading.value = (_heading.value + delta * k + 360) % 360;
    }
    _update();
  }

  void _update() {
    final diff = _wrap(_qibla - _heading.value);
    _offBy.value = diff.round();
    // Hysteresis: lock at ±3°, release at ±5°, so it doesn't buzz on the edge.
    final aligned = _aligned ? diff.abs() <= _alignTolerance + 2 : diff.abs() <= _alignTolerance;
    if (aligned && !_aligned) Haptics.lock();
    _aligned = aligned;
  }

  static double _wrap(double d) => ((d + 540) % 360) - 180;

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stop();
    _ticker.dispose();
    _heading.dispose();
    _offBy.dispose();
    _accuracy.dispose();
    _interference.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final loc = ref.watch(settingsProvider.select((s) => s.effectiveLocation));
    final hasLocation = ref.watch(settingsProvider.select((s) => s.location != null));
    // Re-subscribe with the new coordinates (magnetic declination) when the city changes.
    ref.listen(settingsProvider.select((s) => s.effectiveLocation), (_, _) {
      if (widget.active && _visible) _listen();
    });
    final qibla = Qibla.bearing(loc.lat, loc.lng);
    _qibla = qibla;
    final km = Qibla.distanceKm(loc.lat, loc.lng);
    final c = context.waqt;
    final t = Theme.of(context).textTheme;
    final ink = Theme.of(context).colorScheme.onSurface;

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        child: Column(children: [
          // ------------------------------------------------ header
          Row(children: [
            Expanded(child: Text(tr('nav_qibla'), style: t.headlineMedium?.copyWith(fontWeight: FontWeight.w700))),
            Flexible(
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => LocationSheet.show(context),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.place_rounded, size: 18, color: c.gold),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(hasLocation ? _city(loc.label) : tr('qibla_set_city'),
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: c.muted),
                  ]),
                ),
              ),
            ),
          ]),
          if (!hasLocation)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(tr('qibla_makkah_hint'), style: TextStyle(color: c.muted, fontSize: 12.5)),
            ),

          // ------------------------------------------------ compass
          Expanded(
            child: Center(
              child: _noCompass
                  ? _NoCompassGuide(lat: loc.lat, lng: loc.lng, qibla: qibla)
                  : Stack(alignment: Alignment.center, children: [
                      AspectRatio(
                        aspectRatio: 1,
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: RepaintBoundary(
                            child: CustomPaint(
                              painter: _CompassPainter(
                                heading: _heading,
                                qibla: qibla,
                                gold: c.gold,
                                emerald: c.emerald,
                                ink: ink,
                                muted: c.muted,
                                face: c.card,
                                border: c.cardBorder,
                              ),
                            ),
                          ),
                        ),
                      ),
                      // Guidance in the middle of the dial.
                      ValueListenableBuilder<int?>(
                        valueListenable: _offBy,
                        builder: (_, off, _) => _Guidance(off: off, tolerance: _alignTolerance.round()),
                      ),
                    ]),
            ),
          ),

          // ------------------------------------------------ interference / calibration hint
          ValueListenableBuilder<bool>(
            valueListenable: _interference,
            builder: (_, bad, _) => ValueListenableBuilder<int>(
            valueListenable: _accuracy,
            builder: (_, a, _) => AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: bad && !_noCompass
                  ? Container(
                      key: const ValueKey('mag'),
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE5484D).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.warning_amber_rounded, color: Color(0xFFE5484D), size: 18),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(tr('qibla_magnet'),
                              style: const TextStyle(color: Color(0xFFE5484D), fontSize: 13)),
                        ),
                      ]),
                    )
                  : a <= 1 && !_noCompass
                  ? Container(
                      key: const ValueKey('cal'),
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: c.gold.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.all_inclusive_rounded, color: c.gold, size: 18),
                        const SizedBox(width: 8),
                        Text(tr('qibla_calibrate'), style: TextStyle(color: c.gold, fontSize: 13)),
                      ]),
                    )
                  : const SizedBox.shrink(key: ValueKey('ok')),
            ),
            ),
          ),

          // ------------------------------------------------ facts
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: c.cardBorder),
            ),
            child: IntrinsicHeight(
              child: Row(children: [
                Expanded(child: _Fact(label: tr('qibla_direction'), value: '${Tr.digits(qibla.toStringAsFixed(0))}° ${_dir(qibla)}')),
                VerticalDivider(width: 1, color: c.cardBorder),
                Expanded(child: _Fact(label: tr('qibla_distance'), value: _km(km))),
              ]),
            ),
          ),
          const SizedBox(height: 10),
          Text(_noCompass ? tr('qibla_true_north') : tr('qibla_hold_flat_hint'),
              style: TextStyle(color: c.muted, fontSize: 12)),
        ]),
      ),
    );
  }

  /// "Nairobi, Kenya" -> "Nairobi"; coordinates stay as they are.
  static String _city(String label) => label.contains('°') ? label : label.split(',').first;

  static String _km(double km) {
    final n = km.round();
    final s = n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
    return tr('qibla_km', {'km': Tr.digits(km >= 100 ? s : km.toStringAsFixed(1))});
  }

  static String _dir(double b) => tr('compass_${((b + 22.5) % 360) ~/ 45}');
}

/// Big centred instruction: arrow + degrees, or a check when aligned.
class _Guidance extends StatelessWidget {
  const _Guidance({required this.off, required this.tolerance});
  final int? off;
  final int tolerance;

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    final ink = Theme.of(context).colorScheme.onSurface;
    final o = off;
    final aligned = o != null && o.abs() <= tolerance;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      child: o == null
          ? Text(tr('qibla_hold_flat'), key: const ValueKey('wait'), style: TextStyle(color: c.muted, fontSize: 15))
          : aligned
              ? Column(key: const ValueKey('ok'), mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.check_circle_rounded, color: c.emerald, size: 40),
                  const SizedBox(height: 6),
                  Text(tr('qibla_facing'), style: TextStyle(color: c.emerald, fontWeight: FontWeight.w700, fontSize: 15)),
                ])
              : Column(key: const ValueKey('turn'), mainAxisSize: MainAxisSize.min, children: [
                  Icon(o > 0 ? Icons.turn_right_rounded : Icons.turn_left_rounded, color: c.muted, size: 26),
                  Text('${Tr.digits('${o.abs()}')}°',
                      style: TextStyle(
                        color: ink,
                        fontSize: 40,
                        fontWeight: FontWeight.w300,
                        height: 1.1,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      )),
                  Text(o > 0 ? tr('qibla_turn_right') : tr('qibla_turn_left'), style: TextStyle(color: c.muted, fontSize: 13.5)),
                ]),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(children: [
        Text(label, style: TextStyle(color: context.waqt.muted, fontSize: 12)),
        const SizedBox(height: 2),
        Text(value,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, fontFeatures: [FontFeature.tabularFigures()])),
      ]);
}

/// Clean dial: thin ring, ticks every 5°, N/E/S/W, and the Kaaba on the rim
/// at the Qibla bearing. A fixed mark at the top shows where the phone
/// points; when the Kaaba reaches it the ring turns green.
class _CompassPainter extends CustomPainter {
  _CompassPainter({
    required this.heading,
    required this.qibla,
    required this.gold,
    required this.emerald,
    required this.ink,
    required this.muted,
    required this.face,
    required this.border,
  }) : super(repaint: heading);

  final ValueNotifier<double> heading;
  final double qibla;
  final Color gold, emerald, ink, muted, face, border;

  // Text layouts are cached: building TextPainters every frame causes jank
  // on low-end phones.
  static final Map<String, TextPainter> _labels = {};

  TextPainter _label(String s, Color color, double size, FontWeight w) {
    final key = '$s|${color.toARGB32()}|$size';
    return _labels.putIfAbsent(key, () {
      return TextPainter(
        // Real fonts in screenshot tests (null on phones).
        text: TextSpan(text: s, style: TextStyle(color: color, fontSize: size, fontWeight: w, fontFamily: WaqtApp.painterFont)),
        textDirection: TextDirection.ltr,
      )..layout();
    });
  }

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 14;
    final diff = (((qibla - heading.value) + 540) % 360) - 180;
    final aligned = diff.abs() <= 3;
    final accent = aligned ? emerald : gold;

    // Face and ring.
    canvas.drawCircle(center, radius, Paint()..color = face);
    canvas.drawCircle(center, radius, Paint()
      ..color = aligned ? emerald : border
      ..style = PaintingStyle.stroke
      ..strokeWidth = aligned ? 2.5 : 1.2);

    // Fixed mark at the top: where the phone points.
    final top = Offset(center.dx, center.dy - radius);
    canvas.drawPath(
      Path()
        ..moveTo(top.dx, top.dy + 4)
        ..lineTo(top.dx - 8, top.dy - 10)
        ..lineTo(top.dx + 8, top.dy - 10)
        ..close(),
      Paint()..color = aligned ? emerald : ink,
    );

    // Rotating dial.
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-heading.value * math.pi / 180);

    final minor = Paint()
      ..color = muted.withValues(alpha: 0.45)
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.round;
    final major = Paint()
      ..color = ink.withValues(alpha: 0.85)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (var d = 0; d < 360; d += 5) {
      final isMajor = d % 90 == 0;
      final isMid = d % 30 == 0;
      final a = d * math.pi / 180;
      final dir = Offset(math.sin(a), -math.cos(a));
      final outer = radius - 10;
      final inner = outer - (isMajor ? 14 : (isMid ? 9 : 5));
      canvas.drawLine(dir * inner, dir * outer, isMajor || isMid ? major : minor);
    }
    final cardinals = {tr('compass_0'): 0, tr('compass_2'): 90, tr('compass_4'): 180, tr('compass_6'): 270};
    final north = tr('compass_0');
    cardinals.forEach((s, d) {
      final a = d * math.pi / 180;
      final p = Offset(math.sin(a), -math.cos(a)) * (radius - 42);
      final tp = _label(s, s == north ? gold : muted, s == north ? 17 : 14, FontWeight.w700);
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(heading.value * math.pi / 180); // keep letters upright
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    });

    // Kaaba on the rim, with a soft arc showing the ±3° target zone.
    final qa = qibla * math.pi / 180;
    final rimRect = Rect.fromCircle(center: Offset.zero, radius: radius);
    canvas.drawArc(rimRect, qa - math.pi / 2 - 3 * math.pi / 180, 6 * math.pi / 180, false, Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round);
    final k = Offset(math.sin(qa), -math.cos(qa)) * (radius - 30);
    canvas.drawCircle(k, 17, Paint()..color = accent.withValues(alpha: 0.16));
    canvas.save();
    canvas.translate(k.dx, k.dy);
    canvas.rotate(heading.value * math.pi / 180); // Kaaba stays upright
    final cube = Rect.fromCenter(center: Offset.zero, width: 15, height: 15);
    canvas.drawRRect(RRect.fromRectAndRadius(cube, const Radius.circular(2.5)), Paint()..color = const Color(0xFF15161A));
    canvas.drawLine(cube.topLeft + const Offset(0, 4.5), cube.topRight + const Offset(0, 4.5), Paint()
      ..color = gold
      ..strokeWidth = 1.6);
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CompassPainter old) =>
      old.qibla != qibla || old.gold != gold || old.ink != ink || old.face != face || old.emerald != emerald;
}

/// Phones without a compass sensor: a still dial with North at the top and the
/// Kaaba at the Qibla bearing, plus a sun-based instruction ("Face the sun,
/// then turn 120° left") that updates every half minute. At night: degrees
/// from North.
class _NoCompassGuide extends StatefulWidget {
  const _NoCompassGuide({required this.lat, required this.lng, required this.qibla});
  final double lat, lng, qibla;

  @override
  State<_NoCompassGuide> createState() => _NoCompassGuideState();
}

class _NoCompassGuideState extends State<_NoCompassGuide> {
  final _north = ValueNotifier<double>(0);
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _north.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    final ink = Theme.of(context).colorScheme.onSurface;
    final sun = Qibla.sun(widget.lat, widget.lng, DateTime.now().toUtc());
    final turn = Qibla.turn(sun.azimuth, widget.qibla).round();
    final up = sun.altitude > 3;
    final howTo = up
        ? (turn.abs() <= 3
            ? tr('qibla_sun_ahead')
            : tr(turn > 0 ? 'qibla_sun_turn_right' : 'qibla_sun_turn_left', {'deg': turn.abs()}))
        : tr('qibla_sun_down', {'deg': widget.qibla.round()});
    final guide = Column(mainAxisSize: MainAxisSize.min, children: [
      const SizedBox(height: 8),
      Text(tr('qibla_no_compass'), textAlign: TextAlign.center, style: TextStyle(color: c.muted, fontSize: 13)),
      const SizedBox(height: 6),
      Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(up ? Icons.wb_sunny_rounded : Icons.explore_outlined, color: c.gold, size: 20),
        const SizedBox(width: 8),
        Flexible(
          child: Text(howTo,
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
        ),
      ]),
    ]);
    // The words may take up to 60% of the height and scroll if they need more
    // (very big text, long languages); the compass always keeps the rest.
    return LayoutBuilder(
      builder: (context, box) => Column(mainAxisSize: MainAxisSize.min, children: [
        Flexible(
          child: AspectRatio(
            aspectRatio: 1,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: CustomPaint(
                painter: _CompassPainter(
                  heading: _north,
                  qibla: widget.qibla,
                  gold: c.gold,
                  emerald: c.emerald,
                  ink: ink,
                  muted: c.muted,
                  face: c.card,
                  border: c.cardBorder,
                ),
              ),
            ),
          ),
        ),
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: box.maxHeight.isFinite ? box.maxHeight * 0.6 : double.infinity),
          child: SingleChildScrollView(child: guide),
        ),
      ]),
    );
  }
}
