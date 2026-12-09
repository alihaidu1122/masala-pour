import 'dart:math' as math;
import 'dart:ui';

/// Where one jar sits on the board.
class JarSlot {
  /// Creates a slot.
  const JarSlot({
    required this.anchor,
    required this.size,
    required this.hitRect,
    required this.row,
  });

  /// Bottom-centre of the jar (world coordinates).
  final Offset anchor;

  /// Drawn jar size (taller for five-layer jars).
  final Size size;

  /// Area that responds to taps and drops for this jar (world coordinates).
  /// It is the jar's whole column cell, so it is larger than the drawn jar.
  final Rect hitRect;

  /// 0-based row index (top row is 0).
  final int row;
}

/// Responsive board layout: picks one, two or three rows, sizes the jars and
/// gives every jar a non-overlapping tap cell.
///
/// Pure geometry (no Flame), so it can be unit-tested for every screen size.
class BoardLayout {
  BoardLayout._(this.slots, this.shelves, this.rowCounts, this.jarWidth);

  /// One slot per jar, in board order.
  final List<JarSlot> slots;

  /// One shelf rectangle per row.
  final List<Rect> shelves;

  /// Number of jars in each row, top to bottom.
  final List<int> rowCounts;

  /// Drawn width shared by every jar on this board.
  final double jarWidth;

  /// Number of rows.
  int get rows => rowCounts.length;

  /// Never more than this many jars in one row.
  static const int maxPerRow = 6;

  /// Maximum number of rows.
  static const int maxRows = 3;

  /// Minimum tap cell width we aim for (logical px / dp).
  static const double minCellWidth = 52;

  /// Largest drawn jar width.
  static const double maxJarWidth = 78;

  /// Jar width ÷ height for a normal four-layer jar.
  static const double aspect = 0.46;

  /// When fewer rows already give jars at least this wide, prefer them.
  static const double comfortableJarWidth = 56;

  /// Horizontal screen margin.
  static const double sidePad = 12;

  /// Smallest gap between neighbouring jars.
  static const double minGap = 10;

  /// Height multiplier for a jar of [capacity] layers: a five-layer jar is
  /// 25% taller, so every layer has the same height as in a normal jar.
  static double heightScale(int capacity) =>
      capacity <= 4 ? 1.0 : capacity / 4.0;

  /// Splits [count] jars into [rows] balanced rows (larger rows first).
  static List<int> splitRows(int count, int rows) {
    final base = count ~/ rows;
    final extra = count % rows;
    return [for (var r = 0; r < rows; r++) base + (r < extra ? 1 : 0)];
  }

  /// Computes the layout for jars with the given [capacities] on a screen of
  /// [screen] size, keeping [topInset] and [bottomInset] free for the HUD.
  static BoardLayout compute(
    Size screen,
    List<int> capacities, {
    required double topInset,
    required double bottomInset,
  }) {
    final count = capacities.length;
    if (count == 0) return BoardLayout._(const [], const [], const [], 0);

    final scaleMax = capacities.map(heightScale).reduce(math.max);
    final areaTop = topInset;
    final areaH = math.max(120.0, screen.height - bottomInset - areaTop);
    final availW = screen.width - sidePad * 2;

    // Evaluate 1, 2 and 3 rows; keep each candidate's jar width.
    final candidates = <(List<int>, double)>[];
    for (var r = 1; r <= math.min(maxRows, count); r++) {
      final split = splitRows(count, r);
      final cols = split.reduce(math.max);
      if (cols > maxPerRow && r < math.min(maxRows, count)) continue;
      // Never leave a lonely jar on its own row.
      if (r > 1 && split.reduce(math.min) < 2) continue;
      final cell = availW / cols;
      var w = math.min(maxJarWidth, cell - minGap);
      // Row height: tallest jar + room for the selection lift and a gap.
      final rowPitch = areaH / r;
      final maxTallH = rowPitch * (r == 1 ? 0.62 : (r == 2 ? 0.70 : 0.80));
      if (w / aspect * scaleMax > maxTallH) {
        w = maxTallH / scaleMax * aspect;
      }
      candidates.add((split, w));
    }

    final best = candidates.map((c) => c.$2).reduce(math.max);
    final target = math.min(best, comfortableJarWidth);
    // Fewest rows that are already comfortable (or as good as the best).
    final chosen = candidates.firstWhere(
      (c) => c.$2 >= target - 0.01,
      orElse: () => candidates.last,
    );
    final split = chosen.$1;
    final w = chosen.$2;
    final h = w / aspect;
    final rowJarH = h * scaleMax;
    final rows = split.length;

    // Three rows sit closer; the 13% selection lift still clears the row
    // above.
    final rowGap = rows > 2
        ? rowJarH * 0.18
        : (rows > 1 ? rowJarH * 0.30 : 0.0);
    final blockH = rows * rowJarH + (rows - 1) * rowGap;
    final blockTop = areaTop + (areaH - blockH) / 2 + rowJarH * 0.04;

    final slots = <JarSlot>[];
    final shelves = <Rect>[];
    var index = 0;
    for (var row = 0; row < rows; row++) {
      final inRow = split[row];
      final fair = availW / inRow;
      // Spread jars a little on roomy rows, but keep each cell ≥ 52 when the
      // screen allows it.
      var spacing = math.min(fair, math.max(w + minGap, w * 1.45));
      spacing = math.max(spacing, math.min(minCellWidth, fair));
      final rowWidth = inRow * spacing;
      final startX = (screen.width - rowWidth) / 2 + spacing / 2;
      final bottomY = blockTop + rowJarH + row * (rowJarH + rowGap);

      final cellTop = row == 0
          ? bottomY - rowJarH - rowJarH * 0.25
          : bottomY - rowJarH - rowGap / 2;
      final cellBottom = row == rows - 1
          ? bottomY + math.max(16.0, rowGap / 2)
          : bottomY + rowGap / 2;

      for (var col = 0; col < inRow; col++) {
        final x = startX + col * spacing;
        final scale = heightScale(capacities[index]);
        slots.add(
          JarSlot(
            anchor: Offset(x, bottomY),
            size: Size(w, h * scale),
            hitRect: Rect.fromLTRB(
              x - spacing / 2,
              cellTop,
              x + spacing / 2,
              cellBottom,
            ),
            row: row,
          ),
        );
        index++;
      }
      final shelfW = math.min(screen.width - 16, rowWidth + w * 0.2);
      shelves.add(
        Rect.fromCenter(
          center: Offset(screen.width / 2, bottomY + 7),
          width: shelfW,
          height: 14,
        ),
      );
    }
    return BoardLayout._(slots, shelves, split, w);
  }
}
