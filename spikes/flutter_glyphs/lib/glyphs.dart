import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:flutter/services.dart' show rootBundle;

/// One shaped word: its advance and [glyph id, x, y, colour] items, in font units.
typedef Word = ({double advance, List<List<int>> items});

/// Outlines and shaped words written by ../rendering/shape.py. No Quran text is held here.
class GlyphFont {
  GlyphFont._(this.upem, this.palette, this.outlines, this.pages, this.leftOut, this.printedWidth, this.printedPages);

  final int printedWidth; // font units
  final Map<String, List<dynamic>> printedPages;

  final int upem;
  final List<Color> palette;
  final Map<int, Path> outlines;
  final Map<String, List<Word>> pages;
  final Map<String, List<String>> leftOut;

  static Future<GlyphFont> load(String name) async {
    final json = jsonDecode(await rootBundle.loadString('assets/$name.json')) as Map<String, dynamic>;
    final pages = json['pages'] as Map<String, dynamic>;
    final printed = jsonDecode(await rootBundle.loadString('assets/$name-15.json')) as Map<String, dynamic>;
    return GlyphFont._(
      json['upem'] as int,
      [
        for (final c in (json['palette'] as List).cast<String>())
          Color(0xff000000 | int.parse(c.substring(1), radix: 16)),
      ],
      {
        ...json['outlines'] as Map<String, dynamic>,
        ...printed['outlines'] as Map<String, dynamic>,
      }.map((id, ops) => MapEntry(int.parse(id), _path((ops as List).cast<int>()))),
      pages.map(
        (p, v) => MapEntry(p, [
          for (final w in v['words'] as List)
            (advance: (w[0] as num).toDouble(), items: [for (final g in w[1] as List) (g as List).cast<int>()]),
        ]),
      ),
      pages.map((p, v) => MapEntry(p, (v['left_out'] as List).cast<String>())),
      printed['width'] as int,
      (printed['pages'] as Map<String, dynamic>).cast<String, List<dynamic>>(),
    );
  }

  /// Throws when an outline is missing: an incomplete ayah must never be shown.
  Path _outline(int id) => outlines[id] ?? (throw StateError('Glyph $id has no outline'));

  static Path _path(List<int> ops) {
    final path = Path();
    var i = 0;
    double next() => ops[i++].toDouble();
    while (i < ops.length) {
      switch (ops[i++]) {
        case 0:
          path.moveTo(next(), next());
        case 1:
          path.lineTo(next(), next());
        case 2:
          path.quadraticBezierTo(next(), next(), next(), next());
        case 3:
          path.cubicTo(next(), next(), next(), next(), next(), next());
        case 4:
          path.close();
        default:
          throw FormatException('Unknown outline command at ${i - 1}');
      }
    }
    return path;
  }

  /// The 15 printed lines, placed by ../layout/draw_pages.py. Sizes are shares of the text width.
  PageLayout printed(String page, {required double width, required double margin, bool labels = true}) {
    final text = width - 2 * margin, k = text / printedWidth, unit = text / 992;
    final lines = <Line>[];
    var y = 100 * unit;
    for (final line in printedPages[page]!) {
      if (line is int) {
        final box = Rect.fromLTWH(margin, y - 74 * unit, text, 96 * unit);
        lines.add(Heading(this, k, y, box, labels ? 'Surah $line' : ''));
      } else {
        final [wide, left, items] = line as List;
        final word = (advance: 0.0, items: [for (final g in items as List) (g as List).cast<int>()]);
        lines.add(Line(this, k, y, wide: (wide as num).toDouble())..words.add((margin + (left as num) * k, word)));
      }
      y += 132 * unit;
    }
    return PageLayout(width, y - 52 * unit, lines);
  }

  /// Lays words out right to left, exactly as shape.py does. Nothing is drawn yet.
  PageLayout layout(
    String page, {
    required double width,
    required double margin,
    required double size,
    required double firstLine,
    required double line,
    required double bottom,
  }) {
    final k = size / upem;
    final lines = <Line>[Line(this, k, firstLine)];
    var x = width - margin;
    for (final word in pages[page]!) {
      if (x - word.advance * k < margin) {
        x = width - margin;
        lines.add(Line(this, k, lines.last.y + line));
      }
      x -= word.advance * k;
      lines.last.words.add((x, word));
    }
    return PageLayout(width, lines.last.y + bottom, lines);
  }
}

/// One line of placed words. Recorded only when first needed.
class Line {
  Line(this.font, this.k, this.y, {this.wide = 1});
  final GlyphFont font;
  final double k, y;
  final double wide; // letters stretched or squeezed sideways, to fill a printed line
  final words = <(double, Word)>[];

  /// The exact top and bottom of the ink, so no mark is cut off at the edge of a strip.
  late final (double, double) extent = () {
    var top = double.infinity, bottom = double.negativeInfinity;
    for (final (_, word) in words) {
      for (final [id, _, gy, _] in word.items) {
        final box = font._outline(id).getBounds(); // font units, y up
        top = math.min(top, y - (gy + box.bottom) * k);
        bottom = math.max(bottom, y - (gy + box.top) * k);
      }
    }
    return (top, bottom);
  }();

  late final Picture picture = record();

  Picture record() {
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    // PLAIN draws everything in black, to check that colours never change a shape.
    const plain = bool.fromEnvironment('PLAIN');
    final paints = [for (final c in font.palette) Paint()..color = plain ? font.palette.first : c];
    for (final (x, word) in words) {
      for (final [id, gx, gy, colour] in word.items) {
        canvas.save();
        canvas.transform(
          Float64List.fromList([k * wide, 0, 0, 0, 0, -k, 0, 0, 0, 0, 1, 0, x + gx * k * wide, y - gy * k, 0, 1]),
        );
        canvas.drawPath(font._outline(id), paints[colour]);
        canvas.restore();
      }
    }
    return recorder.endRecording();
  }
}

/// A placeholder box where the printed page has a surah heading.
class Heading extends Line {
  Heading(super.font, super.k, super.y, this.box, this.label);
  final Rect box;
  final String label;

  @override
  (double, double) get extent => (box.top - 1, box.bottom + 1);

  @override
  Picture record() {
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder)
      ..drawRRect(
        RRect.fromRectAndRadius(box, Radius.circular(box.height * .104)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = box.height / 96
          ..color = const Color(0xff999999),
      );
    if (label.isNotEmpty) {
      final text =
          (ParagraphBuilder(ParagraphStyle(textAlign: TextAlign.center, fontSize: box.height * .32))
                ..pushStyle(TextStyle(color: const Color(0xff777777)))
                ..addText(label))
              .build()
            ..layout(ParagraphConstraints(width: box.width));
      canvas.drawParagraph(text, Offset(box.left, box.center.dy - text.height / 2));
    }
    return recorder.endRecording();
  }
}

class PageLayout {
  PageLayout(this.width, this.height, this.lines);
  final double width, height;
  final List<Line> lines;

  /// Draws every line that has ink between [top] and [bottom].
  void paint(Canvas canvas, double top, double bottom) {
    for (final line in lines) {
      if (line.extent.$2 >= top - 1 && line.extent.$1 <= bottom + 1) canvas.drawPicture(line.picture);
    }
  }
}

/// A page drawn ahead of time as a stack of short strips, one strip at a time.
/// Strips start on whole device pixels, so they join without a seam.
class PageStrips extends ChangeNotifier {
  PageStrips(this.layout, this.ratio)
    : stripPixels = (120 * ratio).round(),
      strips = List.filled((layout.height * ratio / (120 * ratio).round()).ceil(), null);

  final PageLayout layout;
  final double ratio;
  final int stripPixels;
  final List<Image?> strips;
  var _next = 0;

  bool get ready => _next == strips.length;
  double get _strip => stripPixels / ratio;

  void prepareNext() {
    final top = _next * _strip;
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder)
      ..scale(ratio)
      ..translate(0, -top);
    layout.paint(canvas, top, top + _strip);
    final picture = recorder.endRecording();
    strips[_next++] = picture.toImageSync((layout.width * ratio).round(), stripPixels);
    picture.dispose();
    notifyListeners();
  }

  /// Strips that are not ready are drawn from the outlines, so a page is never shown incomplete.
  void paint(Canvas canvas) {
    for (var i = 0; i < strips.length; i++) {
      final rect = Rect.fromLTWH(0, i * _strip, layout.width, _strip);
      if (strips[i] case final image?) {
        canvas.drawImageRect(
          image,
          Rect.fromLTWH(0, 0, image.width * 1.0, image.height * 1.0),
          rect,
          Paint()..isAntiAlias = false, // no faint line where strips meet
        );
      } else {
        canvas.save();
        canvas.clipRect(rect, doAntiAlias: false);
        layout.paint(canvas, rect.top, rect.bottom);
        canvas.restore();
      }
    }
  }

  @override
  void dispose() {
    for (final image in strips) {
      image?.dispose();
    }
    super.dispose();
  }
}
