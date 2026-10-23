import 'package:flutter/material.dart';

/// Draw cells instead of depending on font glyph width/line height.
class MatrixPattern extends StatelessWidget {
  const MatrixPattern(this.pattern, {super.key, this.cellSize = 34});
  final String pattern;
  final double cellSize;
  @override
  Widget build(BuildContext context) {
    final rows = pattern
        .trim()
        .split('\n')
        .map((r) => r.trim().split(RegExp(r'\s+')))
        .toList();
    return Semantics(
      label:
          '도형 ${rows.map((r) => r.map((c) => c == '■' ? '채움' : '비움').join(', ')).join('; ')}',
      image: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final row in rows)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final cell in row)
                  Container(
                    width: cellSize,
                    height: cellSize,
                    margin: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: cell == '■'
                          ? const Color(0xff235d4a)
                          : Colors.white,
                      border: Border.all(
                        color: const Color(0xff527565),
                        width: 2,
                      ),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
