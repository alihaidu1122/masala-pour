import 'package:flutter/material.dart';

import '../../config/game_config.dart';

/// Small illustrated spice parcel used in the in-level packing queue.
class SpicePackageIcon extends StatelessWidget {
  const SpicePackageIcon({super.key, required this.colorId, this.size = 32});

  final int colorId;
  final double size;

  @override
  Widget build(BuildContext context) {
    final spice = GameConfig.spiceById(colorId);
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _SpicePackagePainter(color: spice.color, symbol: spice.symbol),
      ),
    );
  }
}

/// A paper pouch with a folded top, a bright spice label, and its accessibility
/// symbol so adjacent colors remain easy to tell apart.
class _SpicePackagePainter extends CustomPainter {
  const _SpicePackagePainter({required this.color, required this.symbol});

  final Color color;
  final String symbol;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final bag = Path()
      ..moveTo(w * 0.3, h * 0.23)
      ..lineTo(w * 0.7, h * 0.23)
      ..cubicTo(w * 0.74, h * 0.31, w * 0.87, h * 0.34, w * 0.88, h * 0.43)
      ..lineTo(w * 0.92, h * 0.85)
      ..quadraticBezierTo(w * 0.5, h * 0.96, w * 0.08, h * 0.85)
      ..lineTo(w * 0.12, h * 0.43)
      ..cubicTo(w * 0.13, h * 0.34, w * 0.26, h * 0.31, w * 0.3, h * 0.23)
      ..close();
    final shadow = Paint()..color = const Color(0x55000000);
    canvas.drawPath(bag.shift(Offset(0, h * 0.04)), shadow);
    canvas.drawPath(
      bag,
      Paint()..color = Color.lerp(color, const Color(0xFFFFF2D9), 0.18)!,
    );
    canvas.drawPath(
      bag,
      Paint()
        ..color = const Color(0xCCFFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.045,
    );

    final fold = Path()
      ..moveTo(w * 0.3, h * 0.25)
      ..quadraticBezierTo(w * 0.5, h * 0.3, w * 0.7, h * 0.25)
      ..lineTo(w * 0.67, h * 0.08)
      ..quadraticBezierTo(w * 0.5, h * 0.12, w * 0.33, h * 0.08)
      ..close();
    canvas.drawPath(
      fold,
      Paint()..color = Color.lerp(color, Colors.white, 0.42)!,
    );
    canvas.drawLine(
      Offset(w * 0.32, h * 0.25),
      Offset(w * 0.68, h * 0.25),
      Paint()
        ..color = const Color(0x884E2C1A)
        ..strokeWidth = w * 0.045
        ..strokeCap = StrokeCap.round,
    );

    final label = RRect.fromRectAndRadius(
      Rect.fromLTRB(w * 0.27, h * 0.4, w * 0.73, h * 0.75),
      Radius.circular(w * 0.1),
    );
    canvas.drawRRect(label, Paint()..color = const Color(0xEFFFF8E8));
    final text = TextPainter(
      text: TextSpan(
        text: symbol,
        style: TextStyle(
          color: Color.lerp(color, Colors.black, 0.25),
          fontSize: h * 0.22,
          fontWeight: FontWeight.w900,
          height: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: w * 0.48);
    text.paint(
      canvas,
      Offset((w - text.width) / 2, h * 0.46 + (h * 0.16 - text.height) / 2),
    );
  }

  @override
  bool shouldRepaint(_SpicePackagePainter oldDelegate) =>
      color != oldDelegate.color || symbol != oldDelegate.symbol;
}
