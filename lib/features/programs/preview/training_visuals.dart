import 'package:flutter/material.dart';

import '../../../app/design.dart';

import 'quiz_preview_content.dart';
import 'quiz_preview_controller.dart';

/// [fill]: 정해진 높이(활동 화면의 그림 칸) 안에서 그림만 남는 높이에 맞춰 줄이고
/// 질문 글은 본문 크기 그대로 둔다(2026-11-30 UI 통일: 예전에는 질문까지 통째로
/// 0.67배로 줄어 작게 보였다). 높이가 정해지지 않은 곳(미리보기)은 [fill] 없이.
Widget? trainingVisual(QuizPreviewController c, {bool fill = false}) {
  final t = c.trial;
  final revision = c.revision;
  if (t.imageAsset != null) {
    final image = Image.asset(
      t.imageAsset!,
      // 채움 배치에서는 남는 칸을 다 쓰도록 키운다(2026-11-30: 생활 분류 그림 아래가
      // 비었다 — 그림 파일 크기대로만 그려졌다).
      width: fill ? double.infinity : null,
      height: fill ? double.infinity : 220,
      fit: BoxFit.contain,
      semanticLabel: '활동 그림',
      errorBuilder: (context, error, stack) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (c.revision == revision && c.active) {
            c.dismiss(PreviewResponseStatus.interrupted);
          }
        });
        return const Text('그림을 불러오지 못했어요.\n활동을 다시 시작해 주세요.');
      },
    );
    // 그림 이름 떠올리기는 위 안내 상자에 할 일이 있어 그림만 크게 보여 준다
    // (2026-11-30 사용자 요청: 칸 안의 같은 안내 글이 작게 줄고 그림도 작았다).
    if (c.spec.kind == PreviewKind.pictureNaming) {
      return fill ? image : Center(child: image);
    }
    return Column(
      mainAxisSize: fill ? MainAxisSize.max : MainAxisSize.min,
      children: [
        Builder(
          builder: (context) => Text(
            keepAll(t.text),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        const SizedBox(height: AppGap.m),
        // 그림 출처(MultiPic, CC BY 4.0)는 홈의 '출처·저작권' 창에(2026-11-30).
        if (fill) Expanded(child: image) else image,
      ],
    );
  }
  if (c.spec.kind == PreviewKind.gridCopy) {
    // 목표(위, 작게) → 따라 채우기(아래, 크게). 칸 크기는 남는 자리에 맞춰 계산한다
    // (2026-11-30: 예전 GridView 는 줄어드는 상자 안에서 칸이 겹쳐 그려졌다).
    Widget label(String text, {Color? color}) => Builder(
      builder: (context) => Text(
        text,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(color: color),
      ),
    );
    final target = CopyGrid(
      size: t.matrixSize,
      cells: t.referenceCells.toSet(),
    );
    final input = CopyGrid(
      size: t.matrixSize,
      cells: c.selectedCells,
      onTap: (i) => c.tapGrid(i, expectedRevision: revision),
    );
    if (!fill) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          label('목표 모양'),
          const SizedBox(height: AppGap.xs),
          SizedBox(height: 120, child: target),
          const SizedBox(height: AppGap.m),
          label('똑같이 채우기', color: AppColors.primaryDeep),
          const SizedBox(height: AppGap.xs),
          SizedBox(height: 200, child: input),
        ],
      );
    }
    // 그림 칸에서 두 격자가 가장 크게 보이는 배치를 고른다(2026-11-30 사용자 요청:
    // 목표·채우기 격자 모두 최대한 크게). 나란히(같은 크기) 또는 위아래(아래가 조금 큼).
    return LayoutBuilder(
      builder: (context, box) {
        // 이름 한 줄 높이(큰 글씨 설정이면 그만큼 높게).
        final labelH =
            MediaQuery.textScalerOf(context).scale(AppType.subtitle) * 1.4 + 6;
        final w = box.maxWidth, h = box.maxHeight;
        // 나란히 둘 때는 누르는 격자(오른쪽)를 목표(왼쪽)보다 크게 3:2 로(2026-11-30:
        // 4×4 모양이 생겨 같은 크기로는 누르는 칸이 33dp 남짓이었다).
        final side = ((w - AppGap.m) * 3 / 5).clamp(0.0, h - labelH);
        final stacked = ((h - 2 * labelH - AppGap.m) / 2).clamp(0.0, w);
        Widget part(String text, Widget grid, {Color? color}) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: labelH,
              child: label(text, color: color),
            ),
            Expanded(child: grid),
          ],
        );
        final targetPart = part('목표 모양', target);
        final inputPart = part('똑같이 채우기', input, color: AppColors.primaryDeep);
        if (side >= stacked) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 2, child: targetPart),
              const SizedBox(width: AppGap.m),
              Expanded(flex: 3, child: inputPart),
            ],
          );
        }
        return Column(
          children: [
            Expanded(child: targetPart),
            const SizedBox(height: AppGap.m),
            Expanded(child: inputPart),
          ],
        );
      },
    );
  }
  if (c.spec.kind == PreviewKind.ruleSwitch) {
    // 규칙(위 상자)과 모양(아래)을 나눠 보여 준다(2026-11-30 사용자 요청).
    final lines = t.text.split('\n');
    final rule = lines.first;
    final shapes = lines.skip(1).join(' ');
    return Builder(
      builder: (context) => Column(
        mainAxisSize: fill ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppGap.l,
              vertical: AppGap.m,
            ),
            decoration: BoxDecoration(
              color: AppColors.soft,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              rule,
              key: const ValueKey('rule_switch_rule'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(color: AppColors.primaryDeep),
            ),
          ),
          const SizedBox(height: AppGap.m),
          if (fill)
            Expanded(
              child: Center(
                child: FittedBox(
                  child: Text(
                    shapes,
                    key: const ValueKey('rule_switch_shapes'),
                    style: const TextStyle(fontSize: 64, height: 1.2),
                  ),
                ),
              ),
            )
          else
            Text(
              shapes,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 48),
            ),
        ],
      ),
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
    // 질문(위) + 모양 격자(남는 칸 전부). 예전에는 줄어드는 상자 안의 GridView 라
    // 질문과 겹치고 모양이 작았다(2026-11-30).
    final grid = ShapeGrid(size: t.matrixSize, tiles: t.tiles);
    return Builder(
      builder: (context) => Column(
        mainAxisSize: fill ? MainAxisSize.max : MainAxisSize.min,
        children: [
          Text(
            keepAll(t.text),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: AppGap.m),
          if (fill)
            Expanded(child: grid)
          else
            SizedBox(height: 240, child: grid),
        ],
      ),
    );
  }
  return null;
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

/// 보면서 모양 채우기 격자: 받은 자리(정사각형)에 맞춰 칸 크기를 계산한다.
/// 채운 칸은 앱 보라색, 모서리는 둥글게(2026-11-30 사용자 요청).
class CopyGrid extends StatelessWidget {
  const CopyGrid({
    super.key,
    required this.size,
    required this.cells,
    this.onTap,
  });
  final int size;
  final Set<int> cells;
  final ValueChanged<int>? onTap;
  static const _gap = 6.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final side = [
        box.maxWidth,
        box.maxHeight,
      ].where((v) => v.isFinite).fold(double.infinity, (a, b) => a < b ? a : b);
      final room = side.isFinite ? side : 240.0;
      // 아주 작은 화면에서는 칸 사이를 좁히고 칸 크기가 0 아래로 내려가지 않게.
      final gap = room < size * 24 ? 2.0 : _gap;
      final cell = ((room - (size - 1) * gap) / size).clamp(1.0, 400.0);
      final tappable = onTap != null;
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var r = 0; r < size; r++) ...[
              if (r > 0) SizedBox(height: gap),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var col = 0; col < size; col++) ...[
                    if (col > 0) SizedBox(width: gap),
                    _cell(r * size + col, cell, tappable),
                  ],
                ],
              ),
            ],
          ],
        ),
      );
    },
  );

  Widget _cell(int i, double cell, bool tappable) {
    final on = cells.contains(i);
    final radius = BorderRadius.circular(cell * 0.2);
    return Semantics(
      label: '${i + 1}번 칸',
      selected: on,
      button: tappable,
      child: Material(
        color: on
            ? AppColors.primary
            : tappable
            ? AppColors.softer
            : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: on
                ? AppColors.primary
                : tappable
                ? const Color(0xffcfc6f7)
                : AppColors.line,
            width: tappable ? 2 : 1.5,
          ),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: tappable ? () => onTap!(i) : null,
          child: SizedBox.square(
            dimension: cell,
            child: on && tappable
                ? Icon(
                    Icons.check_rounded,
                    color: Colors.white,
                    size: cell * 0.45,
                  )
                : null,
          ),
        ),
      ),
    );
  }
}

/// 목표 모양 찾기의 모양 격자: 0 원 · 1 네모 · 2 세모를 칸 크기에 맞춰 크게 그린다.
class ShapeGrid extends StatelessWidget {
  const ShapeGrid({super.key, required this.size, required this.tiles});
  final int size;
  final List<int> tiles;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final room = [
        box.maxWidth,
        box.maxHeight,
      ].where((v) => v.isFinite).fold(240.0, (a, b) => a < b ? a : b);
      const gap = 8.0;
      final cell = ((room - (size - 1) * gap) / size).clamp(1.0, 200.0);
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var r = 0; r < size; r++) ...[
              if (r > 0) const SizedBox(height: gap),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var col = 0; col < size; col++) ...[
                    if (col > 0) const SizedBox(width: gap),
                    SizedBox.square(
                      dimension: cell,
                      child: Semantics(
                        label: const [
                          '원',
                          '네모',
                          '세모',
                        ][tiles[r * size + col].clamp(0, 2)],
                        child: CustomPaint(
                          painter: _ShapeTilePainter(tiles[r * size + col]),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
      );
    },
  );
}

class _ShapeTilePainter extends CustomPainter {
  _ShapeTilePainter(this.shape);
  final int shape;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = AppColors.primaryDeep;
    final c = size.center(Offset.zero);
    final r = size.shortestSide * 0.36;
    switch (shape) {
      case 0:
        canvas.drawCircle(c, r, paint);
      case 1:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: c, width: r * 1.8, height: r * 1.8),
            Radius.circular(r * 0.25),
          ),
          paint,
        );
      default:
        canvas.drawPath(
          Path()
            ..moveTo(c.dx, c.dy - r)
            ..lineTo(c.dx + r * 1.05, c.dy + r * 0.8)
            ..lineTo(c.dx - r * 1.05, c.dy + r * 0.8)
            ..close(),
          paint,
        );
    }
  }

  @override
  bool shouldRepaint(_ShapeTilePainter old) => old.shape != shape;
}

/// 단순 반응의 원: 기다리는 동안은 연한 보라 테두리, 나타나면 말랑뇌 보라 그라데이션
/// (2026-11-30 사용자 요청: 앱 디자인에 맞춘 원).
class ReactionCircle extends StatelessWidget {
  const ReactionCircle({super.key, required this.lit});
  final bool lit;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final room = [
        box.maxWidth,
        box.maxHeight,
      ].where((v) => v.isFinite).fold(240.0, (a, b) => a < b ? a : b);
      final d = (room * 0.72).clamp(80.0, 260.0);
      return Center(
        child: Semantics(
          label: lit ? '보라 원' : '기다리는 중',
          // 한 번에 바뀐다(2026-11-30 사용자 요청: 애니메이션으로 바뀌는 동안 테두리 원과
          // 그라데이션이 섞인 다른 색 모양이 잠깐 보였다. 반응 시간 시작점도 흐려진다).
          child: Container(
            key: ValueKey(lit ? 'reaction_lit' : 'reaction_wait'),
            width: d,
            height: d,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: lit
                  ? const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xff7b5cff),
                        Color(0xff9a7bff),
                        Color(0xffc3a9ff),
                      ],
                    )
                  : null,
              color: lit ? null : AppColors.softer,
              border: lit
                  ? null
                  : Border.all(color: const Color(0xffddd4ff), width: 6),
              boxShadow: lit
                  ? const [
                      BoxShadow(
                        color: Color(0x556b4eff),
                        blurRadius: 32,
                        offset: Offset(0, 10),
                      ),
                    ]
                  : null,
            ),
          ),
        ),
      );
    },
  );
}
