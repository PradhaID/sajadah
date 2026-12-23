import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../prayer/qibla.dart';
import '../prayer/settings.dart';
import '../words.dart';
import 'palette.dart';
import 'place.dart';
import 'scene.dart';

const _compass = EventChannel('sajadah/compass');

/// A compass that turns with the phone and shows the direction of the Kaaba. Works without internet from the last place.
class QiblaPage extends StatefulWidget {
  const QiblaPage({super.key, required this.user});
  final Directory user;
  @override
  State<QiblaPage> createState() => _QiblaPageState();
}

class _QiblaPageState extends State<QiblaPage> with WidgetsBindingObserver, PlaceFinder {
  @override
  late final settings = PrayerSettings.open(widget.user);
  StreamSubscription<dynamic>? sensor;
  ({double lat, double lng})? listening;

  /// Where the top of the screen points, smoothed; null until the sensor answers.
  double? heading;
  bool weak = false, flat = true, none = false, facing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    refreshPlace();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    sensor?.cancel();
    super.dispose();
  }

  // The sensor rests while the app is not in front.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      setState(() {});
    } else if (state == AppLifecycleState.paused) {
      sensor?.cancel();
      sensor = null;
      listening = null;
    }
  }

  /// Starts the sensor for the place, and again when the place changes, as true north depends on it.
  void _listen() {
    final at = settings.position;
    if (at == null || at == listening) return;
    listening = at;
    sensor?.cancel();
    sensor = _compass
        .receiveBroadcastStream({'lat': at.lat, 'lng': at.lng})
        .listen(
          (e) {
            final m = e as Map, now = (m['heading'] as num).toDouble(), old = heading;
            final next = old == null ? now : (old + turnTo(old, now) * .25 + 360) % 360;
            final off = turnTo(next, qiblaFrom(at.lat, at.lng)).abs();
            // Leaves at a wider angle than it enters, so that it does not flicker at the edge.
            final there = off <= (facing ? 5 : 3);
            if (there && !facing) HapticFeedback.mediumImpact();
            setState(() {
              heading = next;
              facing = there;
              weak = m['weak'] == true;
              flat = m['flat'] == true;
              none = false;
            });
          },
          onError: (Object _) {
            if (mounted) setState(() => none = true);
          },
        );
  }

  @override
  Widget build(BuildContext context) {
    final at = settings.position;
    if (at != null) _listen();
    return Scaffold(
      appBar: AppBar(
        flexibleSpace: const BarArt(),
        title: Text(words.qibla),
        actions: [
          if (at != null)
            locating
                ? const Padding(
                    padding: EdgeInsets.all(14),
                    child: SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    ),
                  )
                : IconButton(tooltip: words.updateLocation, onPressed: locate, icon: const Icon(Icons.my_location)),
        ],
      ),
      body: at == null ? askPlace(context) : _dial(context, at),
    );
  }

  Widget _dial(BuildContext context, ({double lat, double lng}) at) {
    final t = words, theme = Theme.of(context), text = theme.textTheme;
    final p = Palette.of(theme.brightness);
    final qibla = qiblaFrom(at.lat, at.lng), place = settings.place;
    final turn = heading == null ? null : turnTo(heading!, qibla).round();
    final warning = none ? t.compassNone : (!flat ? t.compassFlat : (weak ? t.compassWeak : null));
    final status = turn == null ? '${qibla.round()}°' : (facing ? t.qiblaFacing : t.qiblaTurn(turn));
    final dial = LayoutBuilder(
      builder: (context, box) {
        final side = min(min(box.maxWidth, MediaQuery.sizeOf(context).height * .5), 380.0);
        return Center(
          child: ExcludeSemantics(
            child: CustomPaint(
              size: Size.square(side),
              painter: _Dial(heading ?? 0, qibla, facing && !none, p, t.compassPoints),
            ),
          ),
        );
      },
    );
    final details = Column(
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  status,
                  textAlign: TextAlign.center,
                  style: text.headlineSmall?.copyWith(color: p.brand, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  t.qiblaDetail(qibla.toStringAsFixed(1), distanceToKaaba(at.lat, at.lng).round().toString()),
                  textAlign: TextAlign.center,
                  style: text.bodyMedium,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(color: p.raised, borderRadius: BorderRadius.circular(14)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.place, size: 20, color: p.brand),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  place.isEmpty
                      ? '${at.lat.toStringAsFixed(3)}, ${at.lng.toStringAsFixed(3)}'
                      : place.take(3).join(', '),
                ),
              ),
            ],
          ),
        ),
        for (final note in [warning, problem])
          if (note != null)
            Container(
              margin: const EdgeInsets.only(top: 16),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: p.chosen,
                border: Border.all(color: p.gold),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(note, textAlign: TextAlign.center),
            ),
        const SizedBox(height: 16),
        Text(
          t.qiblaNote,
          textAlign: TextAlign.center,
          style: text.bodySmall?.copyWith(color: p.soft),
        ),
      ],
    );
    final wide = MediaQuery.orientationOf(context) == Orientation.landscape;
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        const ArchTop(),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
          child: wide
              ? Row(
                  children: [
                    Expanded(child: dial),
                    const SizedBox(width: 24),
                    Expanded(child: details),
                  ],
                )
              : Column(children: [dial, const SizedBox(height: 20), details]),
        ),
        Skyline(color: p.tint, back: p.tint.withValues(alpha: .5)),
      ],
    );
  }
}

/// The turning dial with the Kaaba on its edge, under a fixed mark for the top of the phone.
class _Dial extends CustomPainter {
  _Dial(this.heading, this.qibla, this.facing, this.p, this.points);
  final double heading, qibla;
  final bool facing;
  final Palette p;
  final List<String> points;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.width / 2 - 16;
    // The mark at the top: where the phone points.
    canvas.drawPath(
      Path()
        ..moveTo(c.dx, 15)
        ..lineTo(c.dx - 9, 0)
        ..lineTo(c.dx + 9, 0)
        ..close(),
      Paint()..color = facing ? p.brand : p.gold,
    );
    canvas.drawCircle(c, r, Paint()..color = p.paper);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = facing ? 5 : 2
        ..color = facing ? p.brand : p.line,
    );
    void at(double degrees, void Function() draw) {
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate((degrees - heading) * pi / 180);
      draw();
      canvas.restore();
    }

    for (var d = 0; d < 360; d += 10) {
      final main = d % 30 == 0;
      at(d.toDouble(), () {
        canvas.drawLine(
          Offset(0, -r + 5),
          Offset(0, -r + (main ? 17 : 11)),
          Paint()
            ..strokeWidth = main ? 2 : 1
            ..color = main ? p.control : p.line,
        );
      });
    }
    for (var i = 0; i < 4; i++) {
      at(i * 90, () {
        final letter = TextPainter(
          text: TextSpan(
            text: points[i],
            style: TextStyle(fontSize: r * .13, fontWeight: FontWeight.w700, color: i == 0 ? p.gold : p.soft),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        // Upright at any turn of the dial.
        canvas.translate(0, -r * .77);
        canvas.rotate(-(i * 90 - heading) * pi / 180);
        letter.paint(canvas, Offset(-letter.width / 2, -letter.height / 2));
        letter.dispose();
      });
    }
    // The needle to the Kaaba.
    at(qibla, () {
      final green = Paint()..color = p.brand;
      canvas.drawLine(
        Offset.zero,
        Offset(0, -r * .36),
        Paint()
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round
          ..color = p.brand,
      );
      canvas.drawPath(
        Path()
          ..moveTo(0, -r * .47)
          ..lineTo(-10, -r * .34)
          ..lineTo(10, -r * .34)
          ..close(),
        green,
      );
      final side = r * .19;
      final box = Rect.fromCenter(center: Offset(0, -r * .59), width: side, height: side);
      canvas.drawRRect(
        RRect.fromRectAndRadius(box, const Radius.circular(3)),
        Paint()..color = const Color(0xff1d1b16),
      );
      canvas.drawRect(
        Rect.fromLTWH(box.left, box.top + side * .24, side, side * .14),
        Paint()..color = const Color(0xffd9b55a),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(box, const Radius.circular(3)),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = const Color(0xffd9b55a),
      );
    });
    canvas.drawCircle(c, 7, Paint()..color = p.brand);
  }

  @override
  bool shouldRepaint(_Dial o) =>
      o.heading != heading || o.qibla != qibla || o.facing != facing || o.p.dark != p.dark || o.points != points;
}
