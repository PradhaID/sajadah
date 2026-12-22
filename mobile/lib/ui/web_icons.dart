import 'package:material_ui/material_ui.dart';

/// The website's line icons (24-unit, 2-unit stroke, round caps), drawn the same way in the app.
enum WebIcon { menu, notes, calendar, settings }

class WebIconView extends StatelessWidget {
  const WebIconView(this.icon, {super.key, this.size = 24, this.color});
  final WebIcon icon;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _WebIconPainter(icon, color ?? IconTheme.of(context).color ?? Colors.black),
  );
}

class _WebIconPainter extends CustomPainter {
  _WebIconPainter(this.icon, this.color);
  final WebIcon icon;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    void line(double x1, double y1, double x2, double y2) => canvas.drawLine(Offset(x1, y1), Offset(x2, y2), p);
    switch (icon) {
      case WebIcon.menu: // M4 6h16M4 12h16M4 18h16
        line(4, 6, 20, 6);
        line(4, 12, 20, 12);
        line(4, 18, 20, 18);
      case WebIcon.notes: // M6 3h9l4 4v14H6z M9 11h7M9 15h7
        canvas.drawPath(
          Path()
            ..moveTo(6, 3)
            ..lineTo(15, 3)
            ..lineTo(19, 7)
            ..lineTo(19, 21)
            ..lineTo(6, 21)
            ..close(),
          p,
        );
        line(9, 11, 16, 11);
        line(9, 15, 16, 15);
      case WebIcon.calendar: // rect 4,5 16x15 rx2; M4 10h16M9 3v4M15 3v4
        canvas.drawRRect(RRect.fromLTRBR(4, 5, 20, 20, const Radius.circular(2)), p);
        line(4, 10, 20, 10);
        line(9, 3, 9, 7);
        line(15, 3, 15, 7);
      case WebIcon.settings: // M4 7h10M18 7h2M4 17h4M12 17h8, circles (16,7) and (10,17) r2
        line(4, 7, 14, 7);
        line(18, 7, 20, 7);
        line(4, 17, 8, 17);
        line(12, 17, 20, 17);
        canvas.drawCircle(const Offset(16, 7), 2, p);
        canvas.drawCircle(const Offset(10, 17), 2, p);
    }
  }

  @override
  bool shouldRepaint(_WebIconPainter old) => old.icon != icon || old.color != color;
}
