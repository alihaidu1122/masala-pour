import 'dart:math';
import 'dart:ui';

/// Small decoration repeated along a jar's outline.
enum JarMotif { none, dots, rivets, diamonds, leaves, pearls, gems }

/// The look of a jar's frame (outline, lip and edge motifs) for one chapter.
///
/// Only the frame changes: the inside of every jar keeps the same neutral
/// backing, so spice colours read the same in every chapter.
class JarStyle {
  /// Creates a jar style.
  const JarStyle({
    required this.name,
    required this.edge,
    required this.lipTop,
    required this.lipBottom,
    this.edgeWidth = 2.2,
    this.motif = JarMotif.none,
    this.motifColor = const Color(0xFFFFFFFF),
    this.motifAccent,
  });

  /// Shown in the chapter intro / Spice Book.
  final String name;

  /// Outline colour.
  final Color edge;

  /// Outline width (logical px, scaled with the jar).
  final double edgeWidth;

  /// Lip gradient, top to bottom.
  final Color lipTop;
  final Color lipBottom;

  /// Edge decoration.
  final JarMotif motif;
  final Color motifColor;

  /// Second motif colour (gem centres, rivet shine).
  final Color? motifAccent;

  /// Plain glass, as in chapter 1.
  static const classic = JarStyle(
    name: 'Clear Glass',
    edge: Color(0xCCFFFFFF),
    edgeWidth: 1.8,
    lipTop: Color(0x33FFFFFF),
    lipBottom: Color(0x18FFFFFF),
  );

  /// One style per chapter, in chapter order.
  static const List<JarStyle> chapters = [
    classic,
    JarStyle(
      name: 'Clay Matka',
      edge: Color(0xFFC0643A),
      edgeWidth: 2.6,
      lipTop: Color(0xFFD9824F),
      lipBottom: Color(0xFF8E3F1E),
      motif: JarMotif.dots,
      motifColor: Color(0xFFFFE2C2),
    ),
    JarStyle(
      name: 'Green Glass',
      edge: Color(0xFF7FD39A),
      lipTop: Color(0xFFB6F0C6),
      lipBottom: Color(0xFF3E9A5C),
      motif: JarMotif.leaves,
      motifColor: Color(0xFF9BE8B0),
    ),
    JarStyle(
      name: 'Polished Brass',
      edge: Color(0xFFE2B348),
      edgeWidth: 2.6,
      lipTop: Color(0xFFFFE08A),
      lipBottom: Color(0xFFA8741C),
      motif: JarMotif.diamonds,
      motifColor: Color(0xFFFFF1B8),
    ),
    JarStyle(
      name: 'Blue Pottery',
      edge: Color(0xFF3F7BE0),
      edgeWidth: 2.6,
      lipTop: Color(0xFF8DB6FF),
      lipBottom: Color(0xFF1E4AA8),
      motif: JarMotif.dots,
      motifColor: Color(0xFFFFFFFF),
    ),
    JarStyle(
      name: 'Rose Enamel',
      edge: Color(0xFFF07AA8),
      edgeWidth: 2.4,
      lipTop: Color(0xFFFFC2D9),
      lipBottom: Color(0xFFC2457A),
      motif: JarMotif.pearls,
      motifColor: Color(0xFFFFE6A8),
    ),
    JarStyle(
      name: 'Turquoise Tile',
      edge: Color(0xFF34C7C0),
      edgeWidth: 2.4,
      lipTop: Color(0xFF9FF2EC),
      lipBottom: Color(0xFF15847F),
      motif: JarMotif.diamonds,
      motifColor: Color(0xFFFFFFFF),
    ),
    JarStyle(
      name: 'Hammered Copper',
      edge: Color(0xFFD27A45),
      edgeWidth: 2.8,
      lipTop: Color(0xFFF4A877),
      lipBottom: Color(0xFF8A3E17),
      motif: JarMotif.rivets,
      motifColor: Color(0xFF9A4A22),
      motifAccent: Color(0xFFFFD0A8),
    ),
    JarStyle(
      name: 'Amethyst Glass',
      edge: Color(0xFFB98CF0),
      lipTop: Color(0xFFE2CCFF),
      lipBottom: Color(0xFF7346B5),
      motif: JarMotif.leaves,
      motifColor: Color(0xFFD9C2FF),
    ),
    JarStyle(
      name: 'Silver Filigree',
      edge: Color(0xFFD7DCE6),
      edgeWidth: 2.6,
      lipTop: Color(0xFFFFFFFF),
      lipBottom: Color(0xFF8E96A8),
      motif: JarMotif.diamonds,
      motifColor: Color(0xFFF2F5FA),
    ),
    JarStyle(
      name: 'Ebony & Gold',
      edge: Color(0xFFF0C24E),
      edgeWidth: 2.8,
      lipTop: Color(0xFF6B4226),
      lipBottom: Color(0xFF2E1A0D),
      motif: JarMotif.rivets,
      motifColor: Color(0xFFC9951E),
      motifAccent: Color(0xFFFFF0B0),
    ),
    JarStyle(
      name: 'Royal Gold',
      edge: Color(0xFFFFCF4A),
      edgeWidth: 3,
      lipTop: Color(0xFFFFF0A8),
      lipBottom: Color(0xFFB07A10),
      motif: JarMotif.gems,
      motifColor: Color(0xFFFFCF4A),
      motifAccent: Color(0xFFE0245E),
    ),
  ];

  /// The style for chapter [index] (0-based, wraps around).
  static JarStyle forChapter(int index) => chapters[index % chapters.length];

  /// Draws [motif] repeatedly along [outline], skipping the open mouth
  /// above [topY]. [scale] sizes the motifs to the jar.
  void paintMotifs(Canvas canvas, Path outline, double topY, double scale) {
    if (motif == JarMotif.none) return;
    final step = 13.0 * scale;
    final r = 2.7 * scale;
    final fill = Paint()..color = motifColor;
    final accent = Paint()..color = motifAccent ?? motifColor;
    final ring = Paint()
      ..color = const Color(0x55000000)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8 * scale;
    for (final m in outline.computeMetrics()) {
      for (var d = step * 0.5; d < m.length; d += step) {
        final t = m.getTangentForOffset(d);
        if (t == null || t.position.dy < topY) continue;
        final p = t.position;
        switch (motif) {
          case JarMotif.none:
            break;
          case JarMotif.dots:
            canvas.drawCircle(p, r * 0.85, fill);
          case JarMotif.pearls:
            canvas.drawCircle(p, r, fill);
            canvas.drawCircle(
              p.translate(-r * 0.3, -r * 0.3),
              r * 0.35,
              Paint()..color = const Color(0xCCFFFFFF),
            );
          case JarMotif.rivets:
            canvas.drawCircle(p, r * 1.05, fill);
            canvas.drawCircle(p, r * 1.05, ring);
            canvas.drawCircle(p.translate(-r * 0.3, -r * 0.3), r * 0.4, accent);
          case JarMotif.diamonds:
            final a = t.angle;
            canvas.save();
            canvas.translate(p.dx, p.dy);
            canvas.rotate(-a);
            canvas.drawPath(
              Path()
                ..moveTo(-r * 1.4, 0)
                ..lineTo(0, -r)
                ..lineTo(r * 1.4, 0)
                ..lineTo(0, r)
                ..close(),
              fill,
            );
            canvas.restore();
          case JarMotif.leaves:
            final a = t.angle;
            canvas.save();
            canvas.translate(p.dx, p.dy);
            canvas.rotate(-a + pi / 4);
            canvas.drawOval(
              Rect.fromCenter(
                center: Offset.zero,
                width: r * 2.6,
                height: r * 1.2,
              ),
              fill,
            );
            canvas.restore();
          case JarMotif.gems:
            canvas.drawCircle(p, r * 1.15, fill);
            canvas.drawCircle(p, r * 0.6, accent);
            canvas.drawCircle(
              p.translate(-r * 0.2, -r * 0.25),
              r * 0.22,
              Paint()..color = const Color(0xDDFFFFFF),
            );
        }
      }
    }
  }
}
