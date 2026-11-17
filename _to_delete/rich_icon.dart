import 'package:flutter/material.dart';

import 'perf.dart';

/// The app's icon badge: a small glossy tile in the icon's colour.
///
///   * diagonal gradient (lighter top-start → deeper bottom-end)
///   * a soft highlight on the upper half, like light on enamel
///   * a thin light rim, a white icon with a faint drop shadow
///   * a coloured glow underneath (skipped in Lite mode)
///
/// One widget everywhere (home shortcuts, Settings rows, quick actions) so
/// the icons look like one family.
class RichIcon extends StatelessWidget {
  const RichIcon(this.icon, {super.key, required this.color, this.size = 40, this.iconSize});

  final IconData icon;
  final Color color;
  final double size;
  final double? iconSize;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * 0.32);
    final light = Color.lerp(color, Colors.white, 0.22)!;
    final deep = Color.lerp(color, Colors.black, 0.18)!;
    return SizedBox(
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: [light, color, deep],
            stops: const [0, 0.45, 1],
          ),
          border: Border.all(color: Colors.white.withValues(alpha: 0.28), width: 0.8),
          boxShadow: Perf.lite
              ? null
              : [BoxShadow(color: color.withValues(alpha: 0.34), blurRadius: size * 0.28, offset: Offset(0, size * 0.1))],
        ),
        child: Stack(alignment: Alignment.center, children: [
          // Gloss on the upper half.
          Positioned(
            left: 1,
            right: 1,
            top: 1,
            height: size * 0.48,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.vertical(top: Radius.circular(size * 0.3), bottom: Radius.circular(size * 0.5)),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.white.withValues(alpha: 0.30), Colors.white.withValues(alpha: 0.0)],
                ),
              ),
            ),
          ),
          Icon(
            icon,
            size: iconSize ?? size * 0.52,
            color: Colors.white,
            shadows: [Shadow(color: Colors.black.withValues(alpha: 0.22), blurRadius: 3, offset: const Offset(0, 1))],
          ),
        ]),
      ),
    );
  }
}
