import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'palette.dart';

/// The ground of a header: a gradation of green with a fine star-and-cross pattern in gold. [below] is the part under
/// the bar: it goes on where the bar's own part ends, so that both look like one piece.
void paintHeader(Canvas canvas, Size size, Palette p, {bool below = false}) {
  final all = Offset.zero & size;
  final top = Color.lerp(p.brandDeep, Colors.black, .32)!, light = p.brandLight;
  canvas.save();
  // Hard edges, or a pale line shows where the two parts meet.
  canvas.clipRect(all, doAntiAlias: false);
  canvas.drawRect(
    all,
    Paint()
      ..isAntiAlias = false
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: below ? [p.brandDeep, light] : [top, p.brandDeep],
      ).createShader(all),
  );
  // Eight-pointed stars whose points touch; the gaps between them are crosses.
  const cell = 46.0, r = cell / 2;
  final star = Path();
  for (var i = 0; i < 16; i++) {
    final a = i * pi / 8, d = i.isEven ? r : r * .765;
    final v = Offset(sin(a) * d, -cos(a) * d);
    i == 0 ? star.moveTo(v.dx, v.dy) : star.lineTo(v.dx, v.dy);
  }
  star.close();
  final line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = .9
    ..color = p.goldLine.withValues(alpha: .2);
  // Counted from the edge between the bar and the part below, and from the middle.
  final edge = below ? 0.0 : size.height;
  final across = (size.width / 2 / cell).ceil(), down = (size.height / cell).ceil();
  for (var x = -across; x <= across; x++) {
    for (var y = below ? 0 : -down; y <= (below ? down : 0); y++) {
      canvas.drawPath(star.shift(Offset(size.width / 2 + x * cell, edge + y * cell)), line);
    }
  }
  canvas.restore();
}

/// The decorated ground behind a bar, for AppBar.flexibleSpace.
class BarArt extends StatelessWidget {
  const BarArt({super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: CustomPaint(size: Size.infinite, painter: _BarPainter(Palette.of(Theme.of(context).brightness))),
    ),
  );
}

class _BarPainter extends CustomPainter {
  _BarPainter(this.p);
  final Palette p;
  @override
  void paint(Canvas canvas, Size size) => paintHeader(canvas, size, p);
  @override
  bool shouldRepaint(_BarPainter o) => o.p.dark != p.dark;
}

/// The part of a header below its bar, with a mihrab-shaped opening, a mosque, lanterns and a crescent.
class ArchTop extends StatelessWidget {
  const ArchTop({super.key, this.height = 132});
  final double height;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size(double.infinity, height),
        painter: _ArchPainter(Palette.of(Theme.of(context).brightness)),
      ),
    ),
  );
}

class _ArchPainter extends CustomPainter {
  _ArchPainter(this.p);
  final Palette p;

  Path _edge(Size s, double up) {
    final w = s.width, h = s.height, c = w / 2, y = h - 58 - up; // the opening is always 58 high
    return Path()
      ..moveTo(0, y + 58)
      ..cubicTo(0, y + 32, w * .1, y + 32, w * .22, y + 29)
      ..cubicTo(w * .38, y + 24, w * .46, y + 16, c, y + 2)
      ..cubicTo(w * .54, y + 16, w * .62, y + 24, w * .78, y + 29)
      ..cubicTo(w * .9, y + 32, w, y + 32, w, y + 58);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final green = _edge(size, 0)
      ..lineTo(w, -2)
      ..lineTo(0, -2)
      ..close();
    canvas.save();
    canvas.clipPath(green);
    paintHeader(canvas, size, p, below: true);
    // A warm light behind the point of the arch.
    final glow = Rect.fromCircle(center: Offset(w / 2, h - 50), radius: h - 50); // gone at the bar
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          colors: [
            p.goldLine.withValues(alpha: p.dark ? .28 : .42),
            p.goldLine.withValues(alpha: 0),
          ],
        ).createShader(glow),
    );
    final u = h * .42, dark = Paint()..color = Color.lerp(p.brandDeep, Colors.black, .12)!;
    canvas.drawPath(_mosque(max(size.width * .74, size.width - 190), h - 26, u), dark); // one mosque, opposite the moon
    canvas.restore();
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.drawPath(
      _edge(size, 6),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = p.goldLine,
    );
    canvas.restore();
    _ornaments(canvas, size);
  }

  @override
  bool shouldRepaint(_ArchPainter o) => o.p.dark != p.dark;
}

/// Domes and minarets drawn as one shape, standing on the bottom edge.
class Skyline extends StatelessWidget {
  const Skyline({super.key, required this.color, this.back, this.height = 90});
  final Color color;
  final Color? back; // a second, smaller row behind
  final double height;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(size: Size(double.infinity, height), painter: _SkylinePainter(color, back)),
  );
}

class _SkylinePainter extends CustomPainter {
  _SkylinePainter(this.color, this.back);
  final Color color;
  final Color? back;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, u = h * .5;
    if (back != null) {
      final paint = Paint()..color = back!;
      canvas.drawPath(_mosque(w * .2, h, u * .62), paint);
      canvas.drawPath(_mosque(w * .93, h, u * .55), paint);
    }
    final paint = Paint()..color = color;
    canvas.drawPath(_mosque(w * .66, h, u), paint);
    canvas.drawPath(
      Path()
        ..moveTo(0, h)
        ..lineTo(0, h * .84)
        ..cubicTo(w * .15, h * .74, w * .28, h * .92, w * .45, h * .93)
        ..cubicTo(w * .7, h * .96, w * .86, h * .9, w, h * .82)
        ..lineTo(w, h)
        ..close(),
      paint,
    );
  }

  @override
  bool shouldRepaint(_SkylinePainter o) => o.color != color || o.back != back;
}

// A dome of width w standing on y, with its finial.
void _dome(Path path, double x, double y, double w) {
  final h = w * .62;
  path
    ..moveTo(x - w / 2, y)
    ..cubicTo(x - w * .62, y - h * .55, x - w * .2, y - h * .8, x, y - h * 1.1)
    ..cubicTo(x + w * .2, y - h * .8, x + w * .62, y - h * .55, x + w / 2, y)
    ..close()
    ..addRect(Rect.fromLTWH(x - .7, y - h * 1.35, 1.4, h * .4))
    ..addOval(Rect.fromCircle(center: Offset(x, y - h * 1.38), radius: 1.8));
}

void _minaret(Path path, double x, double bottom, double h, double w) {
  path
    ..addRect(Rect.fromLTRB(x - w / 2, bottom - h * .8, x + w / 2, bottom))
    ..addRect(Rect.fromLTRB(x - w * .85, bottom - h * .6, x + w * .85, bottom - h * .57))
    ..addRect(Rect.fromLTRB(x - w * .85, bottom - h * .82, x + w * .85, bottom - h * .79));
  _dome(path, x, bottom - h * .82, w * 1.15);
}

Path _mosque(double x, double bottom, double u) {
  final path = Path()
    ..addRect(Rect.fromLTRB(x - u * 1.25, bottom - u * .5, x + u * 1.25, bottom))
    ..addRect(Rect.fromLTRB(x - u * .5, bottom - u * .72, x + u * .5, bottom - u * .4));
  _dome(path, x, bottom - u * .72, u);
  for (final s in [-1, 1]) {
    _dome(path, x + s * u * .82, bottom - u * .5, u * .46);
    _minaret(path, x + s * u * 1.42, bottom, u * 1.75, u * .13);
  }
  return path;
}

/// A crescent on the left and lanterns hanging from the top. The mosque stands on the right.
void _ornaments(Canvas canvas, Size size) {
  final w = size.width, h = size.height;
  _crescent(canvas, Offset(min(w * .25, 150), h * .36), h * .15);
  _lantern(canvas, Offset(w * .055 + 6, 0), h * .3, h * .15);
  _lantern(canvas, Offset(w * .385, 0), h * .16, h * .12);
  _lantern(canvas, Offset(w * .47, 0), h * .06, h * .1);
}

void _crescent(Canvas canvas, Offset c, double r) {
  final gold = Paint()..color = const Color(0xffe3c77c);
  canvas.drawPath(
    Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: c, radius: r)),
      Path()..addOval(Rect.fromCircle(center: c + Offset(r * .42, -r * .16), radius: r * .84)),
    ),
    gold,
  );
  final s = c + Offset(r * .62, -r * .12), a = r * .34;
  canvas.drawPath(
    Path()
      ..moveTo(s.dx, s.dy - a)
      ..quadraticBezierTo(s.dx, s.dy, s.dx + a, s.dy)
      ..quadraticBezierTo(s.dx, s.dy, s.dx, s.dy + a)
      ..quadraticBezierTo(s.dx, s.dy, s.dx - a, s.dy)
      ..quadraticBezierTo(s.dx, s.dy, s.dx, s.dy - a),
    gold,
  );
}

/// A lantern on a cord from the bar: [cord] long, its body [s] wide.
void _lantern(Canvas canvas, Offset from, double cord, double s) {
  const gold = Color(0xffe3c77c);
  canvas.save();
  canvas.translate(from.dx, from.dy);
  final line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.1
    ..color = gold;
  canvas.drawLine(Offset.zero, Offset(0, cord), line);
  canvas.translate(0, cord);
  canvas.drawCircle(
    Offset(0, s * .95),
    s * 1.5,
    Paint()
      ..shader = RadialGradient(colors: [gold.withValues(alpha: .4), gold.withValues(alpha: 0)])
          .createShader(Rect.fromCircle(center: Offset(0, s * .95), radius: s * 1.5)),
  );
  final body = Path()
    ..moveTo(-s * .34, s * .5)
    ..lineTo(s * .34, s * .5)
    ..lineTo(s * .5, s * .95)
    ..lineTo(s * .3, s * 1.45)
    ..lineTo(-s * .3, s * 1.45)
    ..lineTo(-s * .5, s * .95)
    ..close();
  canvas.drawPath(body, Paint()..color = const Color(0xfff6e3ab));
  canvas.drawPath(body, line);
  canvas.drawLine(Offset(0, s * .5), Offset(0, s * 1.45), line);
  canvas.drawLine(Offset(-s * .5, s * .95), Offset(s * .5, s * .95), line);
  final solid = Paint()..color = gold;
  canvas.drawPath(
    Path()
      ..moveTo(-s * .4, s * .5)
      ..quadraticBezierTo(-s * .3, s * .15, 0, 0)
      ..quadraticBezierTo(s * .3, s * .15, s * .4, s * .5)
      ..close(),
    solid,
  );
  canvas.drawRect(Rect.fromLTRB(-s * .36, s * 1.45, s * .36, s * 1.56), solid);
  canvas.drawLine(Offset(0, s * 1.56), Offset(0, s * 1.85), line);
  canvas.restore();
}

/// The evening sky over the prayer times: the header's ground going down into gold, with the ornaments.
class SkyArt extends StatelessWidget {
  const SkyArt({super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: CustomPaint(size: Size.infinite, painter: _SkyPainter(Palette.of(Theme.of(context).brightness))),
    ),
  );
}

class _SkyPainter extends CustomPainter {
  _SkyPainter(this.p);
  final Palette p;

  @override
  void paint(Canvas canvas, Size size) {
    paintHeader(canvas, size, p, below: true);
    final gold = p.dark ? const Color(0xff4a4524) : const Color(0xffd9c07c);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [.25, 1],
          colors: [gold.withValues(alpha: 0), gold],
        ).createShader(Offset.zero & size),
    );
    final u = size.height * .46, dark = Paint()..color = p.brandDeep.withValues(alpha: .85);
    canvas.drawPath(
      _mosque(max(size.width * .74, size.width - 190), size.height * .98, u),
      dark,
    ); // one mosque, opposite the moon
    _ornaments(canvas, Size(size.width, 118));
  }

  @override
  bool shouldRepaint(_SkyPainter o) => o.p.dark != p.dark;
}
