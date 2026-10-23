import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'quiz_preview_trials.dart';

class PreviewMatrix extends StatelessWidget {
  const PreviewMatrix(this.cells, {super.key, this.size = 5});
  final List<int> cells;
  final int size;
  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: '$size행 $size열 패턴',
    child: Center(
      child: SizedBox(
        width: 220,
        height: 220,
        child: GridView.count(
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: size,
          children: [
            for (var i = 0; i < size * size; i++)
              Container(
                margin: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: cells.contains(i)
                      ? Colors.teal.shade800
                      : Colors.white,
                  border: Border.all(color: Colors.teal.shade800),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

class PreviewCorsi extends StatelessWidget {
  const PreviewCorsi({
    super.key,
    this.highlight,
    required this.enabled,
    required this.onTap,
  });
  final int? highlight;
  final bool enabled;
  final ValueChanged<int> onTap;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final width = math.min(box.maxWidth, 420.0);
      return Center(
        child: SizedBox(
          width: width,
          height: width * .9 + 56,
          child: Stack(
            children: [
              for (var i = 0; i < corsiPositions.length; i++)
                Positioned(
                  left: corsiPositions[i].$1 * (width - 56),
                  top: corsiPositions[i].$2 * width * .9,
                  child: Semantics(
                    label: '공간 위치 ${i + 1}',
                    button: true,
                    child: SizedBox(
                      width: 52,
                      height: 52,
                      child: FilledButton(
                        key: ValueKey('corsi_$i'),
                        style: FilledButton.styleFrom(
                          padding: EdgeInsets.zero,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4),
                          ),
                          backgroundColor: Colors.teal.shade800,
                          disabledBackgroundColor: highlight == i
                              ? Colors.orange.shade800
                              : Colors.teal.shade800,
                        ),
                        onPressed: enabled ? () => onTap(i) : null,
                        child: const SizedBox(),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}

class PreviewTower extends StatelessWidget {
  const PreviewTower({
    super.key,
    required this.pegs,
    this.selected,
    this.onTap,
  });
  final List<List<int>> pegs;
  final int? selected;
  final ValueChanged<int>? onTap;
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      for (var p = 0; p < 3; p++)
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(3),
            child: Semantics(
              label:
                  '기둥 ${p + 1}, 용량 ${towerCapacities[p]}, '
                  '아래부터 ${pegs[p].map((b) => ['빨강', '초록', '파랑'][b]).join(', ')}',
              button: onTap != null,
              child: InkWell(
                key: ValueKey('peg_$p'),
                onTap: onTap == null ? null : () => onTap!(p),
                child: Container(
                  height: 180,
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    border: Border.all(
                      width: 2,
                      color: selected == p
                          ? Colors.orange.shade800
                          : Colors.grey.shade400,
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    children: [
                      Text(
                        '용량 ${towerCapacities[p]}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 14),
                      ),
                      Expanded(
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: Stack(
                            alignment: Alignment.bottomCenter,
                            children: [
                              Container(
                                width: 6,
                                height: towerCapacities[p] * 32 + 5,
                                color: Colors.brown.shade400,
                              ),
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (final ball in pegs[p].reversed)
                                    Container(
                                      height: 28,
                                      margin: const EdgeInsets.symmetric(
                                        vertical: 2,
                                      ),
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: [
                                          Colors.red.shade800,
                                          Colors.green.shade800,
                                          Colors.blue.shade800,
                                        ][ball],
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: FittedBox(
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                          ),
                                          child: Text(
                                            ['빨강', '초록', '파랑'][ball],
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 14,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

class PreviewSpatial extends StatelessWidget {
  const PreviewSpatial({
    super.key,
    this.targetSide,
    this.cueSide,
    this.symbol = const Text('X', style: TextStyle(fontSize: 40)),
  });
  final int? targetSide, cueSide;
  final Widget symbol;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (var side = 0; side < 2; side++) ...[
        Expanded(
          child: Container(
            height: 100,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                width: cueSide == side || cueSide == 2 ? 6 : 2,
                color: cueSide == side || cueSide == 2
                    ? Colors.orange.shade800
                    : Colors.teal.shade800,
              ),
            ),
            child: targetSide == side ? symbol : const SizedBox(),
          ),
        ),
        if (side == 0)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 10),
            child: Text('+', style: TextStyle(fontSize: 30)),
          ),
      ],
    ],
  );
}

class PreviewPolygon extends StatelessWidget {
  const PreviewPolygon({
    super.key,
    this.angle = 0,
    this.mirror = false,
    this.variant = 0,
  });
  final int angle;
  final bool mirror;
  final int variant;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 120,
    height: 120,
    child: CustomPaint(painter: _PolygonPainter(angle, mirror, variant)),
  );
}

class _PolygonPainter extends CustomPainter {
  _PolygonPainter(this.angle, this.mirror, this.variant);
  final int angle;
  final bool mirror;
  final int variant;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(angle * math.pi / 180);
    canvas.scale(mirror ? -1.0 : 1.0, 1.0);
    final armX = -5.0 + (variant % 4) * 3;
    final armY = 10.0 - (variant ~/ 4 % 4) * 3;
    final path = Path()
      ..moveTo(-25, -35)
      ..lineTo(armX, -35)
      ..lineTo(armX, armY)
      ..lineTo(30, armY)
      ..lineTo(30, 30)
      ..lineTo(-25, 30)
      ..close();
    canvas.drawPath(path, Paint()..color = const Color(0xff23695c));
  }

  @override
  bool shouldRepaint(_PolygonPainter oldDelegate) =>
      angle != oldDelegate.angle ||
      mirror != oldDelegate.mirror ||
      variant != oldDelegate.variant;
}

class PreviewShape extends StatelessWidget {
  const PreviewShape(this.name, {super.key});
  final String name;
  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: name == 'stop' ? '팔각형' : '원',
    child: SizedBox(
      width: 72,
      height: 72,
      child: CustomPaint(painter: _ShapePainter(name)),
    ),
  );
}

class _ShapePainter extends CustomPainter {
  _ShapePainter(this.name);
  final String name;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = const Color(0xff23695c);
    if (name == 'circle') {
      canvas.drawCircle(size.center(Offset.zero), size.width / 2 - 2, p);
    } else {
      final path = Path();
      for (var i = 0; i < 8; i++) {
        final a = (i + .5) * math.pi / 4;
        final point = Offset(
          size.width / 2 + math.cos(a) * 33,
          size.height / 2 + math.sin(a) * 33,
        );
        if (i == 0) {
          path.moveTo(point.dx, point.dy);
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }
      canvas.drawPath(path..close(), p);
    }
  }

  @override
  bool shouldRepaint(_ShapePainter oldDelegate) => name != oldDelegate.name;
}
