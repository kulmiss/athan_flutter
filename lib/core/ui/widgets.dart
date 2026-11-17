import 'dart:math' as math;

// ignore: deprecated_member_use (moved to package:material_ui; see README, Flutter version)
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'perf.dart';
import '../../l10n/tr.dart';

/// Rounded, softly-bordered surface used for every card in the app.
class SoftCard extends StatelessWidget {
  const SoftCard({super.key, required this.child, this.padding = const EdgeInsets.all(20), this.onTap});

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.waqt;
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: BorderSide(color: c.cardBorder));
    final content = Padding(padding: padding, child: child);
    // A real Material surface (not a DecoratedBox), so ListTiles, InkWells and
    // ExpansionTiles inside paint their ripples and backgrounds correctly.
    final card = Material(
      color: c.card,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: onTap == null ? content : InkWell(onTap: onTap, child: content),
    );
    // Flat everywhere: border only, no shadow (matches the calm design).
    return card;
  }
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 10),
        child: Text(text.toUpperCase(),
            style: TextStyle(color: context.waqt.muted, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.1)),
      );
}

/// Sacred-geometry backdrop: a lattice of Rub el Hizb stars.
/// Painted once and cached (RepaintBoundary + shouldRepaint false), so it
/// costs nothing during scrolling or countdown ticks.
class GeometricPattern extends StatelessWidget {
  const GeometricPattern({super.key, required this.color, this.opacity = 0.07, this.cell = 56});

  final Color color;
  final double opacity;
  final double cell;

  @override
  Widget build(BuildContext context) => Perf.lite
      ? const SizedBox.shrink() // Lite: skip the decorative lattice entirely
      : IgnorePointer(
        child: RepaintBoundary(
          child: CustomPaint(
            isComplex: true,
            willChange: false,
            painter: _PatternPainter(color.withValues(alpha: opacity), cell),
            size: Size.infinite,
          ),
        ),
      );
}

class _PatternPainter extends CustomPainter {
  _PatternPainter(this.color, this.cell);
  final Color color;
  final double cell;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final star = _star(cell * 0.34);
    final path = Path();
    for (var y = 0.0, row = 0; y < size.height + cell; y += cell * 0.9, row++) {
      for (var x = (row.isOdd ? cell / 2 : 0.0); x < size.width + cell; x += cell) {
        path.addPath(star, Offset(x, y));
      }
    }
    canvas.drawPath(path, paint);
  }

  static Path _star(double r) {
    Path square(double rot) {
      final p = Path();
      for (var i = 0; i < 4; i++) {
        final a = rot + math.pi / 4 + i * math.pi / 2;
        final o = Offset(r * math.cos(a), r * math.sin(a));
        if (i == 0) {
          p.moveTo(o.dx, o.dy);
        } else {
          p.lineTo(o.dx, o.dy);
        }
      }
      return p..close();
    }

    return Path()
      ..addPath(square(0), Offset.zero)
      ..addPath(square(math.pi / 4), Offset.zero);
  }

  @override
  bool shouldRepaint(_PatternPainter old) => old.color != color || old.cell != cell;
}

void showToast(BuildContext context, String message, {IconData? icon}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      duration: const Duration(milliseconds: 2200),
      content: Row(children: [
        if (icon != null) ...[Icon(icon, color: Colors.white, size: 20), const SizedBox(width: 12)],
        Expanded(child: Text(message)),
      ]),
    ));
}

String formatTime(DateTime? t, {required bool use24h}) {
  if (t == null) return '--:--';
  final m = t.minute.toString().padLeft(2, '0');
  if (use24h) return Tr.digits('${t.hour.toString().padLeft(2, '0')}:$m');
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  return Tr.digits('$h:$m');
}

String amPm(DateTime? t) => t == null ? '' : (t.hour < 12 ? tr('time_am') : tr('time_pm'));

String formatCountdown(Duration d) {
  if (d.isNegative) d = Duration.zero;
  final h = d.inHours;
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return Tr.digits(h > 0 ? '$h:$m:$s' : '$m:$s');
}

/// [weekday] as in DateTime.weekday (1 = Monday).
String weekdayName(int weekday) => tr('day_$weekday');
String weekdayShort(int weekday) => tr('day_short_$weekday');

/// [month] 1-12, Gregorian.
String monthName(int month) => tr('month_$month');
String monthShort(int month) => tr('month_short_$month');

/// "Monday, 16 November" in the app language's order.
String fullDate(DateTime d) =>
    tr('date_weekday_day_month', {'weekday': weekdayName(d.weekday), 'day': d.day, 'month': monthName(d.month)});

/// Time label with AM/PM in the app language ("5:30 PM", or the Arabic "PM" letter).
String timeLabel(DateTime? t, {required bool use24h}) =>
    use24h || t == null ? formatTime(t, use24h: use24h) : tr('time_ampm', {'time': formatTime(t, use24h: false), 'ampm': amPm(t)});

/// "1 h 5 min", "45 min".
String durationShort(Duration d) {
  final mins = (d.inSeconds.abs() / 60).ceil();
  final h = mins ~/ 60, m = mins % 60;
  if (h == 0) return tr('dur_m', {'m': m});
  return m == 0 ? tr('dur_h', {'h': h}) : tr('dur_hm', {'h': h, 'm': m});
}

/// "in 25 min" / "25 min ago".
String relTime(Duration d) => tr(d.isNegative ? 'rel_ago' : 'rel_in', {'t': durationShort(d)});
