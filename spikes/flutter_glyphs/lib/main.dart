import 'dart:developer' show Timeline;
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'glyphs.dart';

const export = bool.fromEnvironment('EXPORT'); // write every page as PNG, for comparison
const measure = bool.fromEnvironment('MEASURE'); // turn pages by itself and report frame times
/// Reader's choice of weight. Text, pages and lines are the same in both.
const weights = {'oldmadina': 'Bold', 'madina': 'Light'};
const keepEachSide = 2; // pages prepared before and after the current one

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final clock = Stopwatch()..start();
  final fonts = {for (final n in weights.keys) n: await GlyphFont.load(n)};
  debugPrint('GLYPHTEST loaded both fonts in ${clock.elapsedMilliseconds} ms');
  runApp(Directionality(textDirection: TextDirection.ltr, child: Viewer(fonts)));
  if (export) await _export(fonts);
}

Future<void> _export(Map<String, GlyphFont> fonts) async {
  for (final MapEntry(key: name, value: font) in fonts.entries) {
    final layouts = {
      for (final page in font.pages.keys)
        'glyph-$name-$page': font.layout(page, width: 1520, margin: 60, size: 68, firstLine: 90, line: 150, bottom: 80),
      for (final page in font.printedPages.keys)
        'line-$name-$page': font.printed(page, width: 1080, margin: 44, labels: false),
    };
    for (final MapEntry(key: file, value: layout) in layouts.entries) {
      final p = PageStrips(layout, 1); // the same strips the reader shows, joined together
      while (!p.ready) {
        p.prepareNext();
      }
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder)..drawColor(const Color(0xffffffff), BlendMode.src);
      p.paint(canvas);
      final image = await recorder.endRecording().toImage(layout.width.round(), layout.height.round());
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('${Directory.systemTemp.path}/$file.png').writeAsBytes(png!.buffer.asUint8List());
    }
  }
  debugPrint('GLYPHTEST exported to ${Directory.systemTemp.path}');
}

class Viewer extends StatefulWidget {
  const Viewer(this.fonts, {super.key});
  final Map<String, GlyphFont> fonts;
  @override
  State<Viewer> createState() => _ViewerState();
}

class _ViewerState extends State<Viewer> {
  final controller = PageController();
  final timings = <FrameTiming>[];
  final prepared = <int, PageStrips>{};
  var name = weights.keys.first;
  var printed = true; // the 15 printed lines, or lines that wrap to the screen
  var current = 0;
  var working = false;
  var blank = false; // control: turn empty pages, to see what the phone itself costs
  (double, double)? shape;

  Iterable<String> get pageNames => printed ? widget.fonts[name]!.printedPages.keys : widget.fonts[name]!.pages.keys;

  PageStrips strips(int i) => prepared.putIfAbsent(i, () {
    final (width, ratio) = shape!;
    final font = widget.fonts[name]!;
    final page = pageNames.elementAt(i);
    return PageStrips(
      printed
          ? font.printed(page, width: width, margin: 8)
          : font.layout(page, width: width, margin: 16, size: 30, firstLine: 44, line: 66, bottom: 36),
      ratio,
    );
  });

  void forget(bool Function(int page) which) {
    final old = [for (final i in prepared.keys.where(which).toList()) prepared.remove(i)!];
    // Pages still on screen in this frame may be using them.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      for (final p in old) {
        p.dispose();
      }
    });
  }

  bool get turning => controller.hasClients && controller.position.isScrollingNotifier.value;

  /// Prepares at most one strip per frame: the current page, then the next, then the previous.
  /// While a page is turning, only prepares what the reader could reach next.
  void work() {
    if (working || blank || !mounted) return;
    working = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      working = false;
      if (!mounted || shape == null) return;
      final count = pageNames.length;
      for (final i in [
        current,
        for (var d = 1; d <= (turning ? 1 : keepEachSide); d++) ...[current + d, current - d],
      ]) {
        if (i < 0 || i >= count || strips(i).ready) continue;
        strips(i).prepareNext();
        work();
        return;
      }
    });
    SchedulerBinding.instance.scheduleFrame();
  }

  @override
  void initState() {
    super.initState();
    if (measure) WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  /// Turns every page and reports frames that came late while a turn was moving.
  Future<void> _measure() async {
    final period = 1e6 / View.of(context).display.refreshRate;
    await Future<void>.delayed(const Duration(seconds: 2));
    SchedulerBinding.instance.addTimingsCallback(timings.addAll);
    for (final run in ['blank', ...widget.fonts.keys]) {
      blank = run == 'blank';
      final font = blank ? weights.keys.first : run;
      show(font);
      // A reader pausing briefly between turns, then one flicking without any pause.
      for (final (label, pause) in [('normal', 300), ('no pause', 0)]) {
        controller.jumpToPage(0);
        await Future<void>.delayed(const Duration(seconds: 1));
        timings.clear();
        final turns = <(int, int)>[];
        for (var i = 1; i < 10; i++) {
          final start = Timeline.now;
          await controller.animateToPage(i, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
          turns.add((start, Timeline.now));
          await Future<void>.delayed(Duration(milliseconds: pause));
        }
        await Future<void>.delayed(const Duration(milliseconds: 1200));
        _report('$run, $label', turns, period);
      }
    }
    debugPrint('GLYPHTEST measured');
  }

  void _report(String label, List<(int, int)> turns, double period) {
    var frames = 0, dropped = 0, late = 0, worst = 0.0;
    final where = <String>[];
    for (final (start, end) in turns) {
      final shown = [
        for (final t in timings)
          if (t.timestampInMicroseconds(ui.FramePhase.vsyncStart) case final v when v >= start && v <= end)
            t.timestampInMicroseconds(ui.FramePhase.rasterFinish),
      ];
      frames += shown.length;
      for (var i = 1; i < shown.length; i++) {
        final gap = (shown[i] - shown[i - 1]).toDouble();
        if (gap > worst) worst = gap;
        final missed = (gap / period).round() - 1;
        if (missed < 1) continue;
        dropped += missed;
        // Even blank pages lose a few frames as a turn starts.
        final at = (shown[i] - start) ~/ 1000;
        if (at > 100) late += missed;
        where.add('$at:$missed');
      }
    }
    String stats(Duration Function(FrameTiming) pick) {
      final ms = [for (final t in timings) pick(t).inMicroseconds / 1000]..sort();
      String at(double q) => ms[((ms.length - 1) * q).round()].toStringAsFixed(1);
      return '${at(.5)}/${at(.95)}/${at(1)}';
    }

    debugPrint(
      'GLYPHTEST $label @${(1e6 / period).round()}Hz: $frames frames in ${turns.length} turns, $dropped dropped ($late after the first 100 ms), '
      'longest wait ${(worst / 1000).toStringAsFixed(1)} ms; median/p95/max ms: build ${stats((t) => t.buildDuration)} '
      'raster ${stats((t) => t.rasterDuration)}',
    );
    debugPrint('GLYPHTEST   ms into turn:frames missed ${where.join(' ')}');
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final now = (MediaQuery.widthOf(context), MediaQuery.devicePixelRatioOf(context));
    if (now == shape) return;
    shape = now;
    forget((_) => true);
    work();
  }

  void show(String font, {bool? lines}) => setState(() {
    final page = pageNames.elementAt(current);
    name = font;
    if (lines != null && lines != printed) {
      printed = lines;
      final same = pageNames.toList().indexOf(page); // stay on the same page
      current = same < 0 ? 0 : same;
      controller.jumpToPage(current);
    }
    forget((_) => true);
    work();
  });

  @override
  Widget build(BuildContext context) {
    final font = widget.fonts[name]!;
    final pages = pageNames.toList();
    return ColoredBox(
      color: const Color(0xffffffff),
      child: SafeArea(
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Button(printed ? '15 lines' : 'Wrapped', () => show(name, lines: !printed)),
                Button(weights[name]!, () => show(weights.keys.firstWhere((w) => w != name))),
              ],
            ),
            Expanded(
              child: NotificationListener<ScrollEndNotification>(
                onNotification: (_) {
                  work(); // the rest, now that nothing moves
                  return false;
                },
                child: PageView.builder(
                  controller: controller,
                  onPageChanged: (i) {
                    current = i;
                    forget((p) => (p - i).abs() > keepEachSide);
                    work();
                  },
                  reverse: true,
                  itemCount: pages.length,
                  itemBuilder: (_, i) => blank
                      ? const ColoredBox(color: Color(0xffffffff))
                      : GlyphPage(
                          pages[i],
                          font.leftOut[pages[i]] ?? const [],
                          strips(i),
                          key: ValueKey('$name-$printed-$i'),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class Button extends StatelessWidget {
  const Button(this.label, this.onTap, {super.key});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: Container(
      height: 48,
      width: 130,
      alignment: Alignment.center,
      child: Text(label, style: const TextStyle(color: Color(0xff0b57d0), fontSize: 16)),
    ),
  );
}

class GlyphPage extends StatelessWidget {
  const GlyphPage(this.page, this.leftOut, this.strips, {super.key});
  final String page;
  final List<String> leftOut;
  final PageStrips strips;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: Column(
      children: [
        Text(
          'Page $page · test only, tajweed not reviewed'
          '${leftOut.isEmpty ? '' : '\nLeft out, mark missing from font: ${leftOut.join(', ')}'}',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Color(0xff555555), fontSize: 12),
        ),
        RepaintBoundary(
          child: CustomPaint(size: Size(strips.layout.width, strips.layout.height), painter: _Painter(strips)),
        ),
      ],
    ),
  );
}

class _Painter extends CustomPainter {
  _Painter(this.strips) : super(repaint: strips);
  final PageStrips strips;
  @override
  void paint(Canvas canvas, Size size) => strips.paint(canvas);
  @override
  bool shouldRepaint(_Painter old) => old.strips != strips;
}
