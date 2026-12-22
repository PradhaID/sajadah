import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import '../content/pages.dart';

// The same layout as internal/web/drawing.go, in shares of 992 units of text width.
const _unit = 992, _firstLine = 100, _lineStep = 132, _below = 80, _side = 20;

/// Outlines turned into paths once each, on the main thread, as Flutter requires.
class GlyphPaths {
  GlyphPaths(this.file);
  final PageFile file;
  final _paths = <int, Path>{};

  /// Throws for a glyph with no outline: a page must never be drawn with a letter missing.
  Path operator [](int id) => _paths[id] ??= _path(file.outlines[id] ?? (throw StateError('glyph $id has no outline')));

  static Path _path(Int32List ops) {
    final p = Path();
    var i = 0;
    double x() => ops[i++].toDouble();
    double y() => -ops[i++].toDouble(); // font units are y up
    while (i < ops.length) {
      switch (ops[i++]) {
        case 0:
          p.moveTo(x(), y());
        case 1:
          p.lineTo(x(), y());
        case 2:
          p.quadraticBezierTo(x(), y(), x(), y());
        case 3:
          p.cubicTo(x(), y(), x(), y(), x(), y());
        case 4:
          p.close();
      }
    }
    return p;
  }
}

/// Size of a page drawing in font units, side margins included.
Size pageSize(PageFile file, int lines) {
  final w = file.width;
  return Size(w * (_unit + 2 * _side) / _unit, w * (_firstLine + (lines - 1) * _lineStep + _below) / _unit);
}

/// Draws one printed page from its placed glyphs. No Quran text is drawn from a font.
class PagePainter extends CustomPainter {
  PagePainter({
    required this.lines,
    required this.paths,
    required this.dark,
    required this.heading,
    this.tajweed = true,
    this.marked = const [],
  });

  /// Boxes to draw behind, in page units: the chosen ayah.
  final List<Rect> marked;

  final List<DrawnLine> lines;
  final GlyphPaths paths;
  final bool dark, tajweed;

  /// Latin and Arabic names of a surah, for its heading.
  final (String, String) Function(int surah) heading;

  @override
  void paint(Canvas canvas, Size size) {
    final file = paths.file, w = file.width.toDouble();
    double unit(num n) => n * w / _unit;
    final full = pageSize(file, lines.length);
    final (scale, dx) = fit(full, size);
    canvas.translate(dx, 0);
    canvas.scale(scale);
    final mark = Paint()..color = dark ? const Color(0x3384c9a0) : const Color(0x330b6b3a);
    for (final r in marked) {
      canvas.drawRRect(RRect.fromRectAndRadius(r.inflate(unit(6)), Radius.circular(unit(10))), mark);
    }
    canvas.translate(unit(_side), 0);
    final colours = dark ? file.dark : file.colours;
    final paints = [for (final c in colours) Paint()..color = Color(c)];
    for (var n = 0; n < lines.length; n++) {
      final line = lines[n], y = unit(_firstLine + n * _lineStep);
      if (line.heading > 0) {
        _heading(canvas, y, w, unit, heading(line.heading), paints[0].color);
        continue;
      }
      canvas.save();
      canvas.translate(line.left, y);
      canvas.scale(line.scale, 1);
      var x = 0;
      for (final word in line.words) {
        for (var i = 0; i < word.length; i += 4) {
          x += word[i + 1];
          final rule = word[i + 3];
          canvas.save();
          canvas.translate(x.toDouble(), -word[i + 2].toDouble());
          canvas.drawPath(paths[word[i]], paints[tajweed && rule > 0 && rule < paints.length ? rule : 0]);
          canvas.restore();
        }
      }
      canvas.restore();
    }
  }

  // A surah's opening band, as on the website: a gold double frame, a star at each end, the Arabic and Latin names.
  void _heading(Canvas canvas, double y, double w, double Function(num) unit, (String, String) names, Color ink) {
    const gold = Color(0xffb8902f);
    final top = y - unit(74), h = unit(96), mid = top + h / 2;
    final band = RRect.fromRectAndRadius(Rect.fromLTWH(0, top, w, h), Radius.circular(unit(14)));
    canvas.drawRRect(band, Paint()..color = (dark ? const Color(0xff2a2a22) : const Color(0xfffbf3dc)));
    canvas.drawRRect(
      band,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = unit(3)
        ..color = gold,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(unit(8), top + unit(8), w - unit(16), h - unit(16)),
        Radius.circular(unit(8)),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = unit(1)
        ..color = gold.withValues(alpha: .7),
    );
    for (final cx in [unit(52), w - unit(52)]) {
      final r = unit(30), sq = Rect.fromCircle(center: Offset(cx, mid), radius: r);
      final fill = Paint()..color = dark ? const Color(0xff1b1d19) : const Color(0xfffffdf6);
      final line = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = unit(2)
        ..color = gold;
      canvas.drawRect(sq, fill);
      canvas.drawRect(sq, line);
      canvas.save();
      canvas.translate(cx, mid);
      canvas.rotate(0.785398);
      canvas.translate(-cx, -mid);
      canvas.drawRect(sq, fill);
      canvas.drawRect(sq, line);
      canvas.restore();
      canvas.drawCircle(Offset(cx, mid), unit(7), Paint()..color = gold);
    }
    void text(String s, double size, Color c, double cx, TextDirection dir, FontWeight weight) {
      final tp = TextPainter(
        text: TextSpan(
          text: s,
          style: TextStyle(fontSize: size, color: c, fontWeight: weight),
        ),
        textDirection: dir,
      )..layout();
      tp.paint(canvas, Offset(cx - tp.width / 2, mid - tp.height / 2));
    }

    text(
      names.$2,
      unit(44),
      dark ? const Color(0xff6fcf97) : const Color(0xff0b6b3a),
      w * .62,
      TextDirection.rtl,
      FontWeight.w600,
    );
    text(names.$1, unit(30), ink.withValues(alpha: .65), w * .35, TextDirection.ltr, FontWeight.w400);
  }

  @override
  bool shouldRepaint(PagePainter old) =>
      old.lines != lines || old.dark != dark || old.tajweed != tajweed || old.marked != marked;
}

/// A drawn word's box in page units (font units, before fitting) and its ayah.
class WordBox {
  WordBox(this.rect, this.ayah, this.line);
  final Rect rect;
  final String ayah;
  final int line;
}

/// Boxes of every word on a page, from the glyph outlines, placed as [PagePainter] places them.
List<WordBox> wordBoxes(List<DrawnLine> lines, GlyphPaths paths, List<String> Function(int line, int words) ayat) {
  final w = paths.file.width.toDouble();
  double unit(num n) => n * w / _unit;
  final out = <WordBox>[];
  for (var n = 0; n < lines.length; n++) {
    final line = lines[n];
    if (line.heading > 0) continue;
    final keys = ayat(n, line.words.length);
    if (keys.isEmpty) continue; // a basmala belongs to no ayah here
    final y = unit(_firstLine + n * _lineStep);
    var x = 0;
    for (var k = 0; k < line.words.length; k++) {
      final word = line.words[k];
      Rect? box;
      for (var i = 0; i < word.length; i += 4) {
        x += word[i + 1];
        final b = paths[word[i]].getBounds().shift(Offset(x.toDouble(), -word[i + 2].toDouble()));
        box = box == null ? b : box.expandToInclude(b);
      }
      if (box == null) continue;
      // Into page units: stretch by the line's scale, move by its left and baseline, and add the side margin.
      final r = Rect.fromLTRB(
        box.left * line.scale + line.left,
        box.top + y,
        box.right * line.scale + line.left,
        box.bottom + y,
      );
      out.add(WordBox(r.shift(Offset(unit(_side), 0)), keys[k], n));
    }
  }
  return out;
}

/// One band per line over the words of [ayah], as the website marks a chosen ayah.
List<Rect> bands(List<WordBox> boxes, String ayah) {
  final byLine = <int, Rect>{};
  for (final b in boxes) {
    if (b.ayah == ayah) byLine[b.line] = byLine[b.line]?.expandToInclude(b.rect) ?? b.rect;
  }
  return byLine.values.toList();
}

/// How a page of [full] size is fitted into [size]: scale, then a horizontal offset to centre it.
(double, double) fit(Size full, Size size) {
  final scale = (size.width / full.width).clamp(0.0, size.height / full.height);
  return (scale, (size.width - full.width * scale) / 2);
}
