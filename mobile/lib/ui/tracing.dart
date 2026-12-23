import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../words.dart';
import 'scene.dart';

/// The 29 hijaiyah letters a child learns to write, in their usual order, with their names.
/// The shapes come from the Madina font in assets/fonts (DigitalKhatt, SIL OFL 1.1), drawn as single letters.
const hijaiyah = [
  ('ا', 'Alif', 'Alif'), ('ب', 'Ba', 'Ba'), ('ت', 'Ta', 'Ta'), ('ث', 'Tsa', 'Tha'), //
  ('ج', 'Jim', 'Jim'), ('ح', 'Ha', 'Ha'), ('خ', 'Kha', 'Kha'), ('د', 'Dal', 'Dal'), //
  ('ذ', 'Dzal', 'Dhal'), ('ر', 'Ra', 'Ra'), ('ز', 'Zai', 'Zay'), ('س', 'Sin', 'Sin'), //
  ('ش', 'Syin', 'Shin'), ('ص', 'Shad', 'Sad'), ('ض', 'Dhad', 'Dad'), ('ط', 'Tha', 'Ta'), //
  ('ظ', 'Zha', 'Za'), ('ع', "'Ain", "'Ayn"), ('غ', 'Ghain', 'Ghayn'), ('ف', 'Fa', 'Fa'), //
  ('ق', 'Qaf', 'Qaf'), ('ك', 'Kaf', 'Kaf'), ('ل', 'Lam', 'Lam'), ('م', 'Mim', 'Mim'), //
  ('ن', 'Nun', 'Nun'), ('و', 'Wau', 'Waw'), ('ه', 'Ha', 'Ha'), ('ء', 'Hamzah', 'Hamza'), //
  ('ي', 'Ya', 'Ya'),
];

/// Which letters a child has traced, kept on the device in user/tracing.json.
class Traced {
  Traced(this.file, this.done);
  final File file;
  final Set<int> done;

  static Traced open(Directory user) {
    final f = File('${user.path}/tracing.json');
    try {
      return Traced(f, (jsonDecode(f.readAsStringSync()) as List).cast<int>().toSet());
    } on Object {
      return Traced(f, {});
    }
  }

  void add(int letter) {
    if (!done.add(letter)) return;
    file.parent.createSync(recursive: true);
    final tmp = File('${file.path}.tmp')..writeAsStringSync(jsonEncode(done.toList()..sort()), flush: true);
    tmp.renameSync(file.path);
  }
}

/// The letters to choose from, each with a star once traced.
class TracingPage extends StatefulWidget {
  const TracingPage({super.key, required this.user});
  final Directory user;
  @override
  State<TracingPage> createState() => _TracingPageState();
}

class _TracingPageState extends State<TracingPage> {
  late final traced = Traced.open(widget.user);

  @override
  Widget build(BuildContext context) {
    final t = words, scheme = Theme.of(context).colorScheme, id = appLanguage() == 'id';
    return Scaffold(
      appBar: AppBar(flexibleSpace: const BarArt(), title: Text(t.writing)),
      body: GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 120,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
        ),
        itemCount: hijaiyah.length,
        itemBuilder: (context, i) {
          final (letter, idName, enName) = hijaiyah[i];
          final done = traced.done.contains(i);
          return Material(
            color: done ? scheme.primaryContainer : scheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => TraceLetter(start: i, traced: traced),
                  ),
                );
                setState(() {});
              },
              child: Stack(
                children: [
                  // The letter centred above its name; low letters such as jim keep clear of the name.
                  Positioned.fill(
                    bottom: 30,
                    child: Center(
                      child: Text(letter, style: const TextStyle(fontFamily: 'Madina', fontSize: 38, height: 1)),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 10,
                    child: Text(
                      id ? idName : enName,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ),
                  if (done) const Positioned(top: 6, right: 8, child: Icon(Icons.star, color: Colors.amber, size: 22)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// One letter, large and faint, for a child to trace with a finger.
class TraceLetter extends StatefulWidget {
  const TraceLetter({super.key, required this.start, required this.traced});
  final int start;
  final Traced traced;
  @override
  State<TraceLetter> createState() => _TraceLetterState();
}

class _TraceLetterState extends State<TraceLetter> {
  late int letter = widget.start;
  final strokes = <List<Offset>>[];
  LetterInk? ink; // the letter, drawn for the current size
  double? side;
  Set<int> covered = {};
  int inside = 0, outside = 0;
  bool done = false;

  void _go(int to) => setState(() {
    letter = to;
    ink = null;
    side = null;
    _clear();
  });

  void _clear() {
    strokes.clear();
    covered = {};
    inside = outside = 0;
    done = false;
  }

  Future<void> _draw(double size) async {
    side = size;
    final made = await LetterInk.make(hijaiyah[letter].$1, size);
    if (mounted && side == size) setState(() => ink = made);
  }

  void _add(Offset p) {
    final i = ink;
    if (i == null) return;
    strokes.last.add(p);
    if (done) return setState(() {}); // drawing goes on after the star
    final r = i.brush * 0.75;
    var near = false;
    for (var n = 0; n < i.points.length; n++) {
      if ((i.points[n] - p).distance <= r) {
        covered.add(n);
        near = true;
      }
    }
    near || i.contains(p) ? inside++ : outside++;
    // Most of the letter covered, and most of the drawing on the letter: scribbling over everything earns no star.
    // Every piece must be traced too: the star waits for the last dot.
    final pieces = i.parts.isEmpty ? 0 : i.parts.reduce(math.max) + 1;
    final each = List.filled(pieces, 0), got = List.filled(pieces, 0);
    for (var n = 0; n < i.points.length; n++) {
      each[i.parts[n]]++;
      if (covered.contains(n)) got[i.parts[n]]++;
    }
    final allPieces = [for (var k = 0; k < pieces; k++) each[k] == 0 || got[k] >= each[k] * 0.6].every((b) => b);
    if (allPieces && covered.length >= i.points.length * 0.9 && outside <= (inside + outside) * 0.3) {
      done = true;
      widget.traced.add(letter);
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final t = words, scheme = Theme.of(context).colorScheme, id = appLanguage() == 'id';
    final (char, idName, enName) = hijaiyah[letter];
    final i = ink;
    final progress = i == null || i.points.isEmpty ? 0.0 : covered.length / i.points.length;
    return Scaffold(
      appBar: AppBar(
        flexibleSpace: const BarArt(),
        title: Text('${id ? idName : enName}  $char', style: const TextStyle(fontFamily: 'Madina')),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
              child: Text(
                done
                    ? t.wellDone
                    : progress >= 0.9
                    ? t.stayInside
                    : t.traceHint,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  final size = math.min(box.maxWidth, box.maxHeight) - 32;
                  if (side != size) _draw(size);
                  return Center(
                    child: Container(
                      width: size,
                      height: size,
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerLowest,
                        borderRadius: BorderRadius.circular(28),
                      ),
                      child: GestureDetector(
                        onPanStart: (d) {
                          strokes.add([]);
                          _add(d.localPosition);
                        },
                        onPanUpdate: (d) => _add(d.localPosition),
                        child: CustomPaint(
                          size: Size.square(size),
                          painter: _TracePainter(i, strokes, scheme.primary, scheme.onSurface, done),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: LinearProgressIndicator(value: progress, minHeight: 10, borderRadius: BorderRadius.circular(5)),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  IconButton.filledTonal(
                    iconSize: 32,
                    tooltip: t.previous,
                    onPressed: letter > 0 ? () => _go(letter - 1) : null,
                    icon: const Icon(Icons.arrow_back),
                  ),
                  IconButton.filledTonal(
                    iconSize: 32,
                    tooltip: t.again,
                    onPressed: () => setState(_clear),
                    icon: const Icon(Icons.refresh),
                  ),
                  IconButton.filled(
                    iconSize: 32,
                    tooltip: t.next,
                    onPressed: letter < hijaiyah.length - 1 ? () => _go(letter + 1) : null,
                    icon: const Icon(Icons.arrow_forward),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A letter drawn to fit a square, with the points inside its ink that tracing must cover.
class LetterInk {
  LetterInk(this.image, this.points, this.parts, this.brush, this._alpha, this._width);
  final ui.Image image;
  final List<Offset> points;
  final List<int> parts; // for each point, which separate piece of the letter it is on: the body, each dot
  final double brush; // stroke width of a finger line
  final List<int> _alpha;
  final int _width;

  bool contains(Offset p) {
    final x = p.dx.round(), y = p.dy.round();
    if (x < 0 || y < 0 || x >= _width || y >= _width) return false;
    return _alpha[y * _width + x] > 100;
  }

  static Future<LetterInk> make(String letter, double side) async {
    final w = side.round();
    // First pass: find where the letter's ink lies, which the font's line box does not say.
    final probe = TextPainter(
      text: TextSpan(
        text: letter,
        style: TextStyle(fontFamily: 'Madina', fontSize: side * 0.5, color: const Color(0xff000000)),
      ),
      textDirection: TextDirection.rtl,
    )..layout();
    final pad = side * 0.5;
    final first = await _raster(w * 2, (c) => probe.paint(c, Offset(pad, pad)));
    var left = w * 2, top = w * 2, right = -1, bottom = -1;
    for (var y = 0; y < w * 2; y++) {
      for (var x = 0; x < w * 2; x++) {
        if (first.$2[y * w * 2 + x] > 100) {
          left = math.min(left, x);
          right = math.max(right, x);
          top = math.min(top, y);
          bottom = math.max(bottom, y);
        }
      }
    }
    // Second pass: scale and centre the ink to fill 70% of the square.
    final inkW = math.max(1, right - left + 1), inkH = math.max(1, bottom - top + 1);
    final scale = side * 0.7 / math.max(inkW, inkH);
    final dx = (side - inkW * scale) / 2 - left * scale, dy = (side - inkH * scale) / 2 - top * scale;
    final (image, alpha) = await _raster(w, (c) {
      c.translate(dx, dy);
      c.scale(scale);
      probe.paint(c, Offset(pad, pad));
    });
    first.$1.dispose();
    // Points on a grid inside the ink: the parts a child's finger must pass over.
    final step = math.max(4, (side / 40).round());
    final points = <Offset>[];
    for (var y = step ~/ 2; y < w; y += step) {
      for (var x = step ~/ 2; x < w; x += step) {
        if (alpha[y * w + x] > 160) points.add(Offset(x.toDouble(), y.toDouble()));
      }
    }
    // Pieces come from the ink itself: pixels that touch belong to one piece, so a dot is its own piece even
    // when it sits close to the body, as in jim.
    final label = Int32List(w * w)..fillRange(0, w * w, -1);
    var count = 0;
    for (var start = 0; start < w * w; start++) {
      if (label[start] >= 0 || alpha[start] <= 100) continue;
      final stack = [start];
      label[start] = count;
      while (stack.isNotEmpty) {
        final p = stack.removeLast(), x = p % w, y = p ~/ w;
        for (final q in [if (x > 0) p - 1, if (x < w - 1) p + 1, if (y > 0) p - w, if (y < w - 1) p + w]) {
          if (label[q] < 0 && alpha[q] > 100) {
            label[q] = count;
            stack.add(q);
          }
        }
      }
      count++;
    }
    final parts = [for (final p in points) label[p.dy.round() * w + p.dx.round()]];
    return LetterInk(image, points, parts, side * 0.08, alpha, w);
  }

  static Future<(ui.Image, List<int>)> _raster(int w, void Function(Canvas) paint) async {
    final recorder = ui.PictureRecorder();
    paint(Canvas(recorder));
    final image = await recorder.endRecording().toImage(w, w);
    final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    return (image, [for (var i = 3; i < bytes.lengthInBytes; i += 4) bytes.getUint8(i)]);
  }
}

class _TracePainter extends CustomPainter {
  _TracePainter(this.ink, this.strokes, this.colour, this.guide, this.done);
  final LetterInk? ink;
  final List<List<Offset>> strokes;
  final Color colour, guide;
  final bool done;

  @override
  void paint(Canvas canvas, Size size) {
    final i = ink;
    if (i == null) return;
    canvas.clipRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(28)));
    // The letter in the text colour, faint until traced: right in light and dark themes.
    canvas.drawImage(
      i.image,
      Offset.zero,
      Paint()..colorFilter = ColorFilter.mode(guide.withValues(alpha: done ? 0.5 : 0.18), BlendMode.srcIn),
    );
    final line = Paint()
      ..color = colour
      ..strokeWidth = i.brush
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    for (final s in strokes) {
      if (s.length == 1) {
        canvas.drawCircle(s.first, i.brush / 2, line..style = PaintingStyle.fill);
        line.style = PaintingStyle.stroke;
      } else {
        canvas.drawPath(Path()..addPolygon(s, false), line);
      }
    }
    if (done) {
      final star = TextPainter(
        text: TextSpan(
          text: '⭐',
          style: TextStyle(fontSize: size.width * 0.18),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      star.paint(canvas, Offset(size.width - star.width - 16, 12));
    }
  }

  @override
  bool shouldRepaint(_TracePainter old) => true;
}
