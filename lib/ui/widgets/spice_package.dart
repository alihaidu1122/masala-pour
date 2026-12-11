import 'package:flutter/material.dart';

import '../../config/game_config.dart';

/// Small illustrated spice jar used on the chapter card, the packing queue
/// and the Spice Book.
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

/// A small glass spice jar: filled with the spice (a heaped, speckled top),
/// a gold domed lid, and a round label with the spice's symbol so adjacent
/// colours stay easy to tell apart.
class _SpicePackagePainter extends CustomPainter {
  const _SpicePackagePainter({required this.color, required this.symbol});

  final Color color;
  final String symbol;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;

    // Jar body: short neck, round shoulders, flat base.
    final top = h * 0.30;
    final bottom = h * 0.95;
    final left = w * 0.12;
    final right = w * 0.88;
    final neckL = w * 0.30;
    final neckR = w * 0.70;
    final body = Path()
      ..moveTo(neckL, top)
      ..cubicTo(
        neckL,
        top + h * 0.08,
        left,
        top + h * 0.06,
        left,
        top + h * 0.2,
      )
      ..lineTo(left, bottom - w * 0.14)
      ..quadraticBezierTo(left, bottom, left + w * 0.14, bottom)
      ..lineTo(right - w * 0.14, bottom)
      ..quadraticBezierTo(right, bottom, right, bottom - w * 0.14)
      ..lineTo(right, top + h * 0.2)
      ..cubicTo(right, top + h * 0.06, neckR, top + h * 0.08, neckR, top)
      ..close();

    // Soft drop shadow.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, bottom + h * 0.01),
        width: w * 0.8,
        height: h * 0.08,
      ),
      Paint()..color = const Color(0x55000000),
    );

    // Dark glass interior, then the spice with a heaped top.
    canvas.save();
    canvas.clipPath(body);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()..color = const Color(0xFF2A1E33),
    );
    final fillTop = top + h * 0.14;
    final spice = Path()
      ..moveTo(0, fillTop + h * 0.04)
      ..quadraticBezierTo(cx, fillTop - h * 0.07, w, fillTop + h * 0.04)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      spice,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            Color.lerp(color, Colors.white, 0.18)!,
            color,
            Color.lerp(color, Colors.black, 0.22)!,
          ],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );
    // Speckles of powder.
    final speck = Paint()..color = Color.lerp(color, Colors.black, 0.35)!;
    final light = Paint()..color = Color.lerp(color, Colors.white, 0.5)!;
    for (final (fx, fy, dark) in const [
      (0.24, 0.62, true),
      (0.72, 0.58, false),
      (0.36, 0.86, false),
      (0.66, 0.82, true),
      (0.8, 0.72, true),
      (0.2, 0.78, false),
    ]) {
      canvas.drawCircle(
        Offset(w * fx, h * fy),
        w * 0.022,
        dark ? speck : light,
      );
    }
    canvas.restore();

    // Glass edge and highlight.
    canvas.drawPath(
      body,
      Paint()
        ..color = const Color(0xE6FFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.04,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.2, top + h * 0.2, w * 0.07, h * 0.42),
        Radius.circular(w * 0.04),
      ),
      Paint()..color = const Color(0x77FFFFFF),
    );

    // Gold domed lid with a little knob.
    final lidRect = Rect.fromLTRB(w * 0.24, h * 0.16, w * 0.76, top + h * 0.03);
    final gold = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFFFF0A8), Color(0xFFF2B53A), Color(0xFFA8700E)],
      ).createShader(Rect.fromLTWH(0, h * 0.02, w, top));
    canvas.drawRRect(
      RRect.fromRectAndRadius(lidRect, Radius.circular(w * 0.06)),
      gold,
    );
    canvas.drawArc(
      Rect.fromLTRB(w * 0.3, h * 0.07, w * 0.7, h * 0.25),
      3.1416,
      3.1416,
      true,
      gold,
    );
    canvas.drawCircle(Offset(cx, h * 0.07), w * 0.055, gold);
    canvas.drawRRect(
      RRect.fromRectAndRadius(lidRect, Radius.circular(w * 0.06)),
      Paint()
        ..color = const Color(0xAA6A4206)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.025,
    );

    // Round label with the symbol.
    final labelC = Offset(cx, h * 0.68);
    final labelR = w * 0.2;
    canvas.drawCircle(labelC, labelR, Paint()..color = const Color(0xF2FFF8E8));
    canvas.drawCircle(
      labelC,
      labelR,
      Paint()
        ..color = const Color(0xFFD9A441)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.03,
    );
    final text = TextPainter(
      text: TextSpan(
        text: symbol,
        style: TextStyle(
          color: Color.lerp(color, Colors.black, 0.3),
          fontSize: h * 0.2,
          fontWeight: FontWeight.w900,
          height: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: labelR * 2);
    text.paint(canvas, labelC - Offset(text.width / 2, text.height / 2));
  }

  @override
  bool shouldRepaint(_SpicePackagePainter oldDelegate) =>
      color != oldDelegate.color || symbol != oldDelegate.symbol;
}
