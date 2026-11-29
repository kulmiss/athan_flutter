import 'dart:convert';

// ignore: deprecated_member_use (moved to package:material_ui; see README, Flutter version)
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// The Basmalah calligraphy as vector paths, drawn in any colour.
///
/// Artwork: "Basmalah Arabic calligraphy (Thuluth)" by Abdelghani AZZI,
/// public domain, Wikimedia Commons (File:Basmalah-1wm.svg). The file
/// assets/data/basmalah_art.json is made by tools/basmalah/make_basmalah_art.py,
/// which only rewrites the SVG path commands (M, L, C, Q, A, Z); nothing in
/// the calligraphy is changed. test/basmalah_test.dart checks the drawing
/// against a render of the original SVG.
class BasmalahArt {
  BasmalahArt._(this.size, this.paths, this.circles, this.source);

  static const asset = 'assets/data/basmalah_art.json';

  /// Drawing size in its own units (1064 x 1397).
  final Size size;
  final List<Path> paths;
  final List<(Offset, double)> circles;

  /// Title, author, licence and link of the original artwork.
  final Map<String, String> source;

  static BasmalahArt? _cached;
  static BasmalahArt? get cached => _cached;

  /// Loads once; later calls return the same object.
  static Future<BasmalahArt?> load({AssetBundle? bundle}) async {
    if (_cached != null) return _cached;
    try {
      final raw = await (bundle ?? rootBundle).loadString(asset, cache: false);
      return _cached = parse(raw);
    } catch (_) {
      return null; // the screen then shows the Tanzil text instead
    }
  }

  static BasmalahArt parse(String raw) {
    final j = jsonDecode(raw) as Map<String, Object?>;
    final vb = (j['viewBox'] as List).map((v) => (v as num).toDouble()).toList();
    return BasmalahArt._(
      Size(vb[2], vb[3]),
      [for (final d in (j['paths'] as List)) pathFromData('$d')],
      [
        for (final c in (j['circles'] as List))
          (Offset(((c as List)[0] as num).toDouble(), (c[1] as num).toDouble()), (c[2] as num).toDouble()),
      ],
      ((j['source'] as Map?) ?? const {}).map((k, v) => MapEntry('$k', '$v')),
    );
  }

  static final _token = RegExp(r'[A-Za-z]|[-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?');

  /// Absolute path data with only M, L, C, Q, A and Z (as written by
  /// make_basmalah_art.py) -> a Flutter [Path]. Throws on anything else.
  static Path pathFromData(String d) {
    final t = _token.allMatches(d).map((m) => m.group(0)!).toList();
    final p = Path();
    var i = 0;
    var cmd = '';
    double n() {
      if (i >= t.length || RegExp(r'^[A-Za-z]$').hasMatch(t[i])) {
        throw FormatException('Path data ends early or a number is missing (token $i)');
      }
      return double.parse(t[i++]);
    }

    while (i < t.length) {
      if (RegExp(r'^[A-Za-z]$').hasMatch(t[i])) cmd = t[i++];
      switch (cmd) {
        case 'M':
          p.moveTo(n(), n());
        case 'L':
          p.lineTo(n(), n());
        case 'C':
          p.cubicTo(n(), n(), n(), n(), n(), n());
        case 'Q':
          p.quadraticBezierTo(n(), n(), n(), n());
        case 'A':
          final rx = n(), ry = n(), rotation = n(), large = n() != 0, sweep = n() != 0;
          // In SVG's y-down space, sweep-flag 1 turns clockwise on screen.
          p.arcToPoint(Offset(n(), n()),
              radius: Radius.elliptical(rx, ry), rotation: rotation, largeArc: large, clockwise: sweep);
        case 'Z':
          p.close();
          cmd = '';
        default:
          throw FormatException('Unsupported path command "$cmd" (only M, L, C, Q, A and Z)');
      }
    }
    return p;
  }
}

/// Paints [BasmalahArt] scaled to fit, centred, in one colour.
class BasmalahPainter extends CustomPainter {
  BasmalahPainter(this.art, this.color);
  final BasmalahArt art;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = (size.width / art.size.width) < (size.height / art.size.height)
        ? size.width / art.size.width
        : size.height / art.size.height;
    canvas.save();
    canvas.translate((size.width - art.size.width * s) / 2, (size.height - art.size.height * s) / 2);
    canvas.scale(s);
    final paint = Paint()
      ..color = color
      ..isAntiAlias = true;
    for (final p in art.paths) {
      canvas.drawPath(p, paint);
    }
    for (final (c, r) in art.circles) {
      canvas.drawCircle(c, r, paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(BasmalahPainter old) => old.color != color || old.art != art;
}
