import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import '../../game/flame/jar_component.dart';
import '../../game/flame/jar_style.dart';
import '../../game/logic/jar.dart';

/// A jar drawn exactly as it looks in a level, for menus and rewards.
class JarPreview extends StatelessWidget {
  /// Shows [style] holding a few spice layers.
  const JarPreview({
    super.key,
    required this.style,
    this.width = 56,
    this.layers = const [2, 0, 1],
  });

  final JarStyle style;
  final double width;
  final List<int> layers;

  @override
  Widget build(BuildContext context) {
    final h = width * 190 / 70;
    return SizedBox(
      width: width,
      height: h,
      child: CustomPaint(
        painter: _JarPainter(style: style, layers: layers),
      ),
    );
  }
}

class _JarPainter extends CustomPainter {
  _JarPainter({required this.style, required this.layers});
  final JarStyle style;
  final List<int> layers;

  @override
  void paint(Canvas canvas, Size size) {
    final jar = JarComponent(
      jarIndex: 0,
      jar: Jar(capacity: 4, layers: layers),
      position: Vector2.zero(),
      jarSize: Vector2(size.width, size.height),
      onTap: (_) {},
      style: style,
    )..skipIntro();
    jar.render(canvas);
  }

  @override
  bool shouldRepaint(_JarPainter old) =>
      old.style != style || old.layers != layers;
}
