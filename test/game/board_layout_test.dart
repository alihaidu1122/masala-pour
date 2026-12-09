import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:masala_sort/game/flame/board_layout.dart';
import 'package:masala_sort/ui/widgets/hud.dart';

/// A phone screen with its system-bar padding (logical px / dp).
class _Phone {
  const _Phone(this.name, this.size, this.padTop, this.padBottom);
  final String name;
  final Size size;
  final double padTop;
  final double padBottom;

  bool get compact => GameHud.useCompact(size.height - padTop - padBottom);

  double topInset({bool spike = false}) =>
      padTop + GameHud.topExtent(compact: compact, spike: spike);

  double get bottomInset => padBottom + GameHud.bottomExtent(compact: compact);
}

const _phones = [
  _Phone('Small Android 360x640', Size(360, 640), 24, 0),
  _Phone('Pixel 412x915', Size(412, 915), 24, 24),
  _Phone('iPhone 402x874', Size(402, 874), 62, 34),
];

void main() {
  test('compact HUD is used on the small phone only', () {
    expect(_phones[0].compact, isTrue);
    expect(_phones[1].compact, isFalse);
    expect(_phones[2].compact, isFalse);
  });

  for (final phone in _phones) {
    for (final capacity in [4, 5]) {
      for (var count = 4; count <= 13; count++) {
        for (final spike in [false, true]) {
          test('${phone.name}: $count jars, capacity $capacity'
              '${spike ? ', spike banner' : ''}', () {
            final top = phone.topInset(spike: spike);
            final layout = BoardLayout.compute(
              phone.size,
              List.filled(count, capacity),
              topInset: top,
              bottomInset: phone.bottomInset,
            );
            expect(layout.slots, hasLength(count));
            expect(layout.rows, inInclusiveRange(1, BoardLayout.maxRows));
            for (final n in layout.rowCounts) {
              expect(n, lessThanOrEqualTo(BoardLayout.maxPerRow));
            }

            // Drawn jars stay readable; tap cells are comfortable. The
            // 360x640 worst case (13 tall jars under the difficulty banner)
            // has no more height to give, so compact screens allow 36.
            expect(
              layout.jarWidth,
              greaterThanOrEqualTo(phone.compact ? 36 : 40),
            );
            for (final s in layout.slots) {
              expect(s.hitRect.width, greaterThanOrEqualTo(52));
              expect(s.hitRect.height, greaterThanOrEqualTo(s.size.height));
              final drawn = Rect.fromLTWH(
                s.anchor.dx - s.size.width / 2,
                s.anchor.dy - s.size.height,
                s.size.width,
                s.size.height,
              );
              // The cell covers the whole drawn jar.
              expect(s.hitRect.left, lessThanOrEqualTo(drawn.left));
              expect(s.hitRect.right, greaterThanOrEqualTo(drawn.right));
              expect(s.hitRect.top, lessThanOrEqualTo(drawn.top));
              expect(s.hitRect.bottom, greaterThanOrEqualTo(drawn.bottom));
              // On screen, clear of the HUD even when lifted (13%).
              expect(drawn.left, greaterThanOrEqualTo(0));
              expect(drawn.right, lessThanOrEqualTo(phone.size.width));
              expect(
                drawn.top - s.size.height * 0.13,
                greaterThanOrEqualTo(top - 0.5),
              );
              expect(
                s.anchor.dy + 14,
                lessThanOrEqualTo(phone.size.height - phone.bottomInset),
              );
              // Five-layer jars are 25% taller, same width.
              final normalH = layout.jarWidth / BoardLayout.aspect;
              expect(
                s.size.height,
                closeTo(normalH * (capacity == 5 ? 1.25 : 1.0), 0.01),
              );
            }

            // Tap cells never overlap, so every tap has one owner.
            for (var i = 0; i < count; i++) {
              for (var j = i + 1; j < count; j++) {
                final o = layout.slots[i].hitRect.intersect(
                  layout.slots[j].hitRect,
                );
                final overlap = o.width > 0.01 && o.height > 0.01;
                expect(overlap, isFalse, reason: 'cells $i and $j overlap');
              }
            }
          });
        }
      }
    }
  }

  test('balanced row split', () {
    expect(BoardLayout.splitRows(13, 3), [5, 4, 4]);
    expect(BoardLayout.splitRows(11, 2), [6, 5]);
    expect(BoardLayout.splitRows(7, 2), [4, 3]);
  });

  test('mixed capacities share one shelf line per row', () {
    final layout = BoardLayout.compute(
      const Size(412, 915),
      [4, 5, 4, 5, 4, 5],
      topInset: 120,
      bottomInset: 136,
    );
    final bottoms = layout.slots.map((s) => s.anchor.dy).toSet();
    expect(bottoms, hasLength(layout.rows));
  });

  test('layout evidence table', () {
    final lines = <String>[
      'screen | jars | cap | rows | per row | jar w×h | min cell w×h',
    ];
    for (final phone in _phones) {
      for (final capacity in [4, 5]) {
        for (final count in [4, 6, 8, 10, 12, 13]) {
          final l = BoardLayout.compute(
            phone.size,
            List.filled(count, capacity),
            topInset: phone.topInset(),
            bottomInset: phone.bottomInset,
          );
          final s = l.slots.first;
          final minCellW = l.slots
              .map((e) => e.hitRect.width)
              .reduce((a, b) => a < b ? a : b);
          final minCellH = l.slots
              .map((e) => e.hitRect.height)
              .reduce((a, b) => a < b ? a : b);
          lines.add(
            '${phone.name} | $count | $capacity | ${l.rows} | '
            '${l.rowCounts.join('/')} | '
            '${s.size.width.toStringAsFixed(0)}×'
            '${s.size.height.toStringAsFixed(0)} | '
            '${minCellW.toStringAsFixed(0)}×${minCellH.toStringAsFixed(0)}',
          );
        }
      }
    }
    // ignore: avoid_print
    print(lines.join('\n'));
  });
}
