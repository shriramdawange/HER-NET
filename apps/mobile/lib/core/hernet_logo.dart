import 'package:flutter/material.dart';

import 'app_theme.dart';

/// The HER-NET shield-and-check brand mark used throughout the mobile app.
class HerNetLogoMark extends StatelessWidget {
  const HerNetLogoMark({
    super.key,
    this.size = 28,
    this.color = AppTheme.brand,
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _HerNetLogoPainter(color),
  );
}

class _HerNetLogoPainter extends CustomPainter {
  const _HerNetLogoPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 28;
    canvas.save();
    canvas.scale(scale);

    final shield = Path()
      ..moveTo(14, 2.2)
      ..lineTo(24.2, 6.1)
      ..lineTo(23.4, 14.2)
      ..cubicTo(22.8, 19.2, 19.1, 23.1, 14, 25.8)
      ..cubicTo(8.9, 23.1, 5.2, 19.2, 4.6, 14.2)
      ..lineTo(3.8, 6.1)
      ..close();

    final outline = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(shield, outline);

    final check = Path()
      ..moveTo(9, 13.8)
      ..lineTo(12.3, 17.1)
      ..lineTo(19.2, 10.2);
    canvas.drawPath(
      check,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.1
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _HerNetLogoPainter oldDelegate) =>
      oldDelegate.color != color;
}
