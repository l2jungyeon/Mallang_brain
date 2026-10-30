import 'package:flutter/material.dart';

import 'quiz_preview_content.dart';
import 'quiz_preview_controller.dart';

Widget? trainingVisual(QuizPreviewController c) {
  final t = c.trial;
  final revision = c.revision;
  if (t.imageAsset != null) {
    return Column(
      children: [
        Text(
          t.text,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 22),
        ),
        const SizedBox(height: 12),
        Image.asset(
          t.imageAsset!,
          height: 220,
          fit: BoxFit.contain,
          semanticLabel: '활동 그림',
          errorBuilder: (context, error, stack) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (c.revision == revision && c.active) {
                c.dismiss(PreviewResponseStatus.interrupted);
              }
            });
            return const Text('그림을 불러오지 못했습니다. 활동을 다시 시작해 주세요.');
          },
        ),
        const Text('MultiPic v9 · CC BY 4.0', style: TextStyle(fontSize: 14)),
      ],
    );
  }
  if (c.spec.kind == PreviewKind.gridCopy) {
    return Column(
      children: [
        Text(t.text),
        const Text('목표 모양'),
        TrainingGrid(size: t.matrixSize, cells: t.referenceCells.toSet()),
        const SizedBox(height: 12),
        const Text('아래 칸을 눌러 같은 모양으로 채우세요'),
        TrainingGrid(
          size: t.matrixSize,
          cells: c.selectedCells,
          onTap: (i) => c.tapGrid(i, expectedRevision: revision),
        ),
      ],
    );
  }
  if (c.spec.kind == PreviewKind.netPuzzle) {
    return Column(
      children: [
        Text(t.text),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: c.netTiles.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: t.matrixSize,
          ),
          itemBuilder: (context, i) => Semantics(
            label:
                '${i + 1}번 연결 타일${t.fixedTiles.contains(i) ? ' 고정됨' : ' 회전 가능'}',
            button: !t.fixedTiles.contains(i),
            child: InkWell(
              onTap: t.fixedTiles.contains(i)
                  ? null
                  : () => c.turnTile(i, expectedRevision: revision),
              child: Container(
                decoration: BoxDecoration(
                  color: t.fixedTiles.contains(i)
                      ? Colors.grey.shade200
                      : Colors.white,
                  border: Border.all(color: Colors.black38),
                ),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: NetTilePainter(c.netTiles[i]),
                      ),
                    ),
                    if (t.fixedTiles.contains(i))
                      const Positioned(
                        right: 4,
                        top: 4,
                        child: Icon(Icons.lock_outline, size: 18),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const Text('잠금 표시가 없는 칸을 누르면 90도씩 돌아갑니다.'),
      ],
    );
  }
  if (c.spec.kind == PreviewKind.visualSearch) {
    return Column(
      children: [
        Text(t.text, style: const TextStyle(fontSize: 24)),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: t.tiles.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: t.matrixSize,
          ),
          itemBuilder: (_, i) => Center(
            child: Text(
              ['●', '■', '▲'][t.tiles[i]],
              style: const TextStyle(fontSize: 38),
            ),
          ),
        ),
      ],
    );
  }
  return null;
}

class TrainingGrid extends StatelessWidget {
  const TrainingGrid({
    super.key,
    required this.size,
    required this.cells,
    this.onTap,
  });
  final int size;
  final Set<int> cells;
  final ValueChanged<int>? onTap;
  @override
  Widget build(BuildContext context) => GridView.builder(
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    itemCount: size * size,
    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: size,
      crossAxisSpacing: 4,
      mainAxisSpacing: 4,
    ),
    itemBuilder: (_, i) => Semantics(
      label: '${i + 1}번 칸',
      selected: cells.contains(i),
      button: onTap != null,
      child: InkWell(
        onTap: onTap == null ? null : () => onTap!(i),
        child: Container(
          height: 56,
          decoration: BoxDecoration(
            color: cells.contains(i) ? const Color(0xff426b57) : Colors.white,
            border: Border.all(color: Colors.black54),
          ),
          child: cells.contains(i)
              ? const Icon(Icons.check, color: Colors.white)
              : null,
        ),
      ),
    ),
  );
}

class NetTilePainter extends CustomPainter {
  NetTilePainter(this.mask);
  final int mask;
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final paint = Paint()
      ..color = const Color(0xff426b57)
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round;
    for (final (bit, end) in [
      (1, Offset(size.width / 2, 0)),
      (2, Offset(size.width, size.height / 2)),
      (4, Offset(size.width / 2, size.height)),
      (8, Offset(0, size.height / 2)),
    ]) {
      if (mask & bit != 0) canvas.drawLine(center, end, paint);
    }
    canvas.drawCircle(center, 6, paint);
  }

  @override
  bool shouldRepaint(covariant NetTilePainter old) => old.mask != mask;
}
