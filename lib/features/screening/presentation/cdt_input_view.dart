import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../app/design.dart';

import '../data/cdt_png_exporter.dart';
import '../domain/cdt_input.dart';
import '../domain/motor_check.dart';
import 'cdt_drawing_controller.dart';

class CdtInputView extends StatelessWidget {
  const CdtInputView({
    super.key,
    required this.drawing,
    required this.exporting,
    required this.exportFailed,
    required this.onSubmit,
    required this.onRestart,
    this.showSkipPractice = true,
    this.bleed = 0,
  });
  final CdtDrawingController drawing;

  /// 그림판만 좌우로 더 넓게([FitPage.bleed] 와 같은 값). 안내·버튼은 들여 쓴다
  /// (2026-11-30 사용자 요청: 연습 2번·실제 그리기 모두 그림판을 화면 폭 최대로).
  final double bleed;

  /// 연습 화면 아래의 '연습 건너뛰기'. 검사 화면(app.dart)은 그림판을 넓히려고
  /// 제목 줄 오른쪽에 따로 두므로 false.
  final bool showSkipPractice;
  final bool exporting;
  final bool exportFailed;
  final VoidCallback onSubmit;
  final VoidCallback onRestart;

  void _pointer(PointerEvent event, CdtPointerEvent type) {
    final range = event.pressureMax - event.pressureMin;
    drawing.pointer(
      event: type,
      pointerId: event.pointer,
      x: event.localPosition.dx,
      y: event.localPosition.dy,
      pressure: range > 0 ? (event.pressure - event.pressureMin) / range : null,
    );
  }

  void _practice(PointerEvent event, CdtPointerEvent type) =>
      drawing.practicePointer(
        event: type,
        pointerId: event.pointer,
        x: event.localPosition.dx,
        y: event.localPosition.dy,
      );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: drawing,
    builder: (context, _) =>
        drawing.practicing ? _practiceView(context) : _drawingView(context),
  );

  Widget _practiceView(BuildContext context) {
    if (drawing.stage == CdtStage.practiceRetry) {
      // 연습 다시 하기 안내는 그림판이 없으니 다른 화면과 같은 폭으로.
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: bleed),
        child: TaskLayout(
          body: FitColumn(
            children: [
              const Center(
                child: MalangMascot(size: 140, mood: MascotMood.think),
              ),
              SectionCard(
                title: '한 번 더 해 볼까요?',
                icon: Icons.tune_rounded,
                tone: Tone.warning,
                children: [
                  Text(keepAll('조금 어려우셨나요? 괜찮아요.\n떨림 보정을 켜고 한 번 더 연습해요.')),
                ],
              ),
            ],
          ),
          actions: [
            FilledButton(
              onPressed: drawing.retryPractice,
              child: const ButtonLabel('다시 연습하기', icon: Icons.refresh_rounded),
            ),
            TextButton(
              onPressed: drawing.skipPractice,
              child: const Text('연습 건너뛰기'),
            ),
          ],
        ),
      );
    }
    final circle = drawing.stage == CdtStage.practiceCircle;
    // 연습 그림판도 실제 그림판처럼 화면 폭을 다 쓰는 정사각형(2026-11-30 사용자 요청).
    // 그래서 안내는 짧은 두 줄, 검사 화면에서는 '연습 건너뛰기'를 제목 줄 오른쪽에 둔다.
    return TaskLayout(
      fillWidthAspect: 1,
      bleed: bleed,
      prompt: PromptBox(
        title:
            '손가락 연습 ${circle ? 1 : 2} / 2'
            '${drawing.smoothing ? ' · 떨림 보정 켜짐' : ''}',
        text: circle ? '점선 원을 한 바퀴 따라 그려 주세요.' : '점선을 왼쪽부터 쭉 따라 그어 주세요.',
        dense: true,
      ),
      body: _Canvas(
        protocol: drawing.protocol,
        semanticsLabel: circle ? '동그라미 따라 그리기 연습 영역' : '직선 따라 긋기 연습 영역',
        listenerKey: const Key('cdt_practice_canvas'),
        onPointer: _practice,
        painter: PracticePainter(
          trace: drawing.practiceTrace,
          circle: circle,
          cx: drawing.guideCx,
          cy: drawing.guideCy,
          radius: drawing.guideRadius,
          line: drawing.guideLine,
        ),
        // 그리기 전에 손가락이 점선을 따라 그리는 시범(2026-11-30 사용자 요청).
        // 손대면(선이 생기면) 사라지고, '지우고 다시'를 누르면 다시 보여 준다.
        overlay: drawing.practiceTrace.isEmpty
            ? PracticeDemo(
                key: ValueKey(drawing.stage),
                circle: circle,
                cx: drawing.guideCx,
                cy: drawing.guideCy,
                radius: drawing.guideRadius,
                line: drawing.guideLine,
                canvasWidth: drawing.protocol.logicalWidth,
              )
            : null,
      ),
      actions: [
        ActionPair(
          secondary: OutlinedButton(
            onPressed: drawing.practiceTrace.isEmpty
                ? null
                : drawing.clearPracticeTrace,
            child: const Text('지우고 다시'),
          ),
          primary: FilledButton(
            onPressed: drawing.canConfirmPractice
                ? drawing.confirmPractice
                : null,
            child: const ButtonLabel('다 그렸어요', icon: Icons.check_rounded),
          ),
        ),
        if (showSkipPractice)
          TextButton(
            onPressed: drawing.skipPractice,
            child: const Text('연습 건너뛰기'),
          ),
      ],
    );
  }

  Widget _drawingView(BuildContext context) {
    final motor = drawing.motorOutcome;
    // 지시문을 제목 자리에 바로 둔다(제목 '시계를 그려주세요'는 지시문·화면
    // 제목과 겹쳐 한 줄을 차지했다). 그림판은 화면 폭을 다 쓰는 정사각형이고
    // (2026-11-25 사용자 요청) 지시문 상자가 남는 높이에 맞춰 줄어든다. 그래서
    // 떨림 보정·판정 보류 표시는 지시문 상자 대신 그림판 아래 한 줄에 둔다.
    return TaskLayout(
      bleed: bleed,
      fillWidthAspect:
          drawing.protocol.logicalWidth / drawing.protocol.logicalHeight,
      prompt: PromptBox(title: drawing.protocol.instruction, dense: true),
      body: _Canvas(
        protocol: drawing.protocol,
        semanticsLabel: '시계 그리기 영역',
        listenerKey: const Key('cdt_canvas'),
        onPointer: _pointer,
        painter: CdtPainter(drawing.strokes, drawing.protocol),
      ),
      actions: [
        // 항상 한 줄(높이 고정): 높이가 바뀌면 그리는 도중 그림판·지시문 크기가 변한다.
        _StatusLine(status: _status(motor?.status)),
        ActionPair(
          secondary: OutlinedButton(
            onPressed: exporting ? null : onRestart,
            child: const Text('다시 그리기'),
          ),
          primary: FilledButton(
            onPressed: drawing.canSubmit && !exporting ? onSubmit : null,
            child: const Text('그림 제출'),
          ),
        ),
      ],
    );
  }

  /// 그림판 아래 한 줄: 저장·그리기 진행이 먼저, 아직 안 그렸으면 연습 결과
  /// (떨림 보정·판정 보류)를 알린다.
  (String, IconData?, Color?) _status(MotorCheckStatus? motor) {
    if (exportFailed) {
      return ('저장하지 못했어요. 그림 제출을 다시 눌러 주세요.', null, AppColors.alert);
    }
    if (exporting) return ('그림을 저장하고 있어요…', null, null);
    if (drawing.hasActivePointer) return ('손가락을 떼면 제출할 수 있어요.', null, null);
    if (drawing.strokes.any((s) => s.status == CdtStrokeStatus.cancelled)) {
      return ('끊긴 선은 빠졌어요. 다시 그려도 돼요.', null, null);
    }
    if (drawing.hasDrawing) return ('다 그렸으면 그림 제출을 눌러 주세요.', null, null);
    return switch (motor) {
      MotorCheckStatus.failed => (
        '판정 보류 · 점수는 매기지 않아요',
        Icons.pause_circle_outline_rounded,
        Tone.warning.foreground,
      ),
      MotorCheckStatus.passedWithSmoothing => (
        '떨림 보정 켜짐 · 크게 그려 주세요.',
        Icons.auto_fix_high_rounded,
        Tone.success.foreground,
      ),
      _ => ('흰 영역에 손가락으로 크게 그려 주세요.', null, null),
    };
  }
}

/// 연습·시계 공용 그림판: 둥근 흰 카드 안의 논리 320×320 영역.
class _Canvas extends StatelessWidget {
  const _Canvas({
    required this.protocol,
    required this.semanticsLabel,
    required this.listenerKey,
    required this.onPointer,
    required this.painter,
    this.overlay,
  });
  final CdtProtocol protocol;
  final String semanticsLabel;
  final Key listenerKey;
  final void Function(PointerEvent, CdtPointerEvent) onPointer;
  final CustomPainter painter;

  /// 그림 위에 겹쳐 그리는 장식(손가락 시범). 터치는 받지 않는다.
  final Widget? overlay;
  @override
  Widget build(BuildContext context) => Center(
    child: AspectRatio(
      aspectRatio: protocol.logicalWidth / protocol.logicalHeight,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0xffcfc6f7), width: 2),
          boxShadow: const [
            BoxShadow(
              color: Color(0x146b4eff),
              blurRadius: 20,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: FittedBox(
            child: SizedBox(
              width: protocol.logicalWidth,
              height: protocol.logicalHeight,
              child: Semantics(
                label: semanticsLabel,
                child: RawGestureDetector(
                  // Claim drawing gestures so the page scroll cannot steal a stroke.
                  gestures: {
                    EagerGestureRecognizer:
                        GestureRecognizerFactoryWithHandlers<
                          EagerGestureRecognizer
                        >(EagerGestureRecognizer.new, (_) {}),
                  },
                  child: Listener(
                    key: listenerKey,
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: (e) => onPointer(e, CdtPointerEvent.down),
                    onPointerMove: (e) => onPointer(e, CdtPointerEvent.move),
                    onPointerUp: (e) => onPointer(e, CdtPointerEvent.up),
                    onPointerCancel: (e) =>
                        onPointer(e, CdtPointerEvent.cancel),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        CustomPaint(painter: painter),
                        if (overlay != null) IgnorePointer(child: overlay),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// 연습 안내선(점선)과 사용자가 따라 그린 선.
class PracticePainter extends CustomPainter {
  PracticePainter({
    required this.trace,
    required this.circle,
    required this.cx,
    required this.cy,
    required this.radius,
    required this.line,
  });
  final List<MotorPoint> trace;
  final bool circle;
  final double cx, cy, radius;
  final (double, double, double, double) line;

  @override
  void paint(Canvas canvas, Size size) {
    final guide = Paint()
      ..color = const Color(0xffb9a8ff)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    if (circle) {
      const dashes = 40;
      for (var i = 0; i < dashes; i++) {
        final a0 = i / dashes * 2 * math.pi;
        canvas.drawArc(
          Rect.fromCircle(center: Offset(cx, cy), radius: radius),
          a0,
          math.pi / dashes,
          false,
          guide,
        );
      }
      _startDot(canvas, Offset(cx + radius, cy));
    } else {
      final (ax, ay, bx, by) = line;
      const dashes = 14;
      for (var i = 0; i < dashes; i++) {
        final t0 = i / dashes, t1 = (i + 0.5) / dashes;
        canvas.drawLine(
          Offset(ax + (bx - ax) * t0, ay + (by - ay) * t0),
          Offset(ax + (bx - ax) * t1, ay + (by - ay) * t1),
          guide,
        );
      }
      _startDot(canvas, Offset(ax, ay));
    }
    if (trace.length > 1) {
      final ink = Paint()
        ..color = AppColors.primaryDeep
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round;
      final path = Path()..moveTo(trace.first.x, trace.first.y);
      for (final p in trace.skip(1)) {
        path.lineTo(p.x, p.y);
      }
      canvas.drawPath(path, ink);
    }
  }

  void _startDot(Canvas canvas, Offset at) {
    canvas.drawCircle(at, 11, Paint()..color = const Color(0xff2ec4a6));
    canvas.drawCircle(at, 4.5, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(PracticePainter old) =>
      old.trace != trace || old.circle != circle;
}

class CdtPainter extends CustomPainter {
  CdtPainter(this.strokes, this.protocol);
  final List<CdtStroke> strokes;
  final CdtProtocol protocol;
  @override
  void paint(Canvas canvas, Size size) =>
      paintCdt(canvas, size, strokes, protocol);
  @override
  bool shouldRepaint(CdtPainter oldDelegate) =>
      oldDelegate.strokes != strokes || oldDelegate.protocol != protocol;
}

class CdtPreviewScreen extends StatelessWidget {
  const CdtPreviewScreen({super.key, required this.capture});
  final CdtCapture capture;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: appPageBar(context, '수집한 그림 확인'),
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('그림 수집 완료 · 데모 분석'),
            const SizedBox(height: 16),
            Image.memory(
              capture.png,
              fit: BoxFit.contain,
              semanticLabel: '제출한 시계 그림 PNG',
            ),
            const SizedBox(height: 16),
            Text(
              'PNG · ${capture.drawing.protocol.exportWidth} × ${capture.drawing.protocol.exportHeight}',
            ),
            const Text('그림과 획 기록은 같은 시도로 묶여 메모리에만 보관됩니다. 앱 종료 후 복원되지 않습니다.'),
            const Text('데모 결과 · 실제 분석 아님'),
          ],
        ),
      ),
    ),
  );
}

/// 높이가 늘 글자 한 줄인 상태 문구: 길면 한 줄에 맞게 줄인다.
class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.status});
  final (String, IconData?, Color?) status;
  @override
  Widget build(BuildContext context) {
    final (text, icon, color) = status;
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(color: color);
    return Stack(
      alignment: Alignment.center,
      children: [
        // 높이 기준(보이지 않음): 문구·아이콘이 바뀌어도 줄 높이는 그대로.
        ExcludeSemantics(
          child: Opacity(opacity: 0, child: Text(' ', style: style)),
        ),
        Positioned.fill(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 18, color: color),
                  const SizedBox(width: 6),
                ],
                Text(
                  text,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  style: style,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// 손가락 연습 시범: 손가락이 시작점에서 점선을 따라 원을 한 바퀴(또는 선을 왼쪽에서
/// 오른쪽으로) 그리고, 지나간 자리에 연한 보라 선을 남긴다. 세 번 보여 준 뒤 멈춘다.
/// 기기에서 애니메이션 줄이기를 켜면 보여 주지 않는다. 좌표는 그림판 논리 좌표.
class PracticeDemo extends StatefulWidget {
  const PracticeDemo({
    super.key,
    required this.circle,
    required this.cx,
    required this.cy,
    required this.radius,
    required this.line,
    required this.canvasWidth,
  });
  final bool circle;
  final double cx, cy, radius, canvasWidth;
  final (double, double, double, double) line;

  static const loops = 3;

  @override
  State<PracticeDemo> createState() => _PracticeDemoState();
}

class _PracticeDemoState extends State<PracticeDemo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: Duration(
      milliseconds: (widget.circle ? 3200 : 2200) * PracticeDemo.loops,
    ),
  );
  bool _still = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.of(context).disableAnimations;
    if (_still) {
      _controller.stop();
    } else if (!_controller.isAnimating && _controller.value == 0) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// 한 번 안에서: 처음 15% 멈춤(손가락 나타남) → 70% 그리기 → 15% 멈춤.
  double _progress(double whole) {
    final local = (whole * PracticeDemo.loops) % 1;
    return Curves.easeInOut.transform(((local - 0.15) / 0.7).clamp(0.0, 1.0));
  }

  Offset _point(double t) {
    if (widget.circle) {
      final a = 2 * math.pi * t;
      return Offset(
        widget.cx + widget.radius * math.cos(a),
        widget.cy + widget.radius * math.sin(a),
      );
    }
    final (ax, ay, bx, by) = widget.line;
    return Offset(ax + (bx - ax) * t, ay + (by - ay) * t);
  }

  @override
  Widget build(BuildContext context) {
    if (_still) return const SizedBox.shrink();
    final icon = widget.canvasWidth * 0.15;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        if (_controller.isCompleted) return const SizedBox.shrink();
        final t = _progress(_controller.value);
        final tip = _point(t);
        return Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _DemoTracePainter(
                  circle: widget.circle,
                  t: t,
                  point: _point,
                  steps: widget.circle ? 72 : 24,
                ),
              ),
            ),
            // touch_app 아이콘은 손끝이 위쪽 가운데 조금 왼쪽에 있다.
            Positioned(
              left: tip.dx - icon * 0.42,
              top: tip.dy - icon * 0.1,
              child: Icon(
                Icons.touch_app_rounded,
                key: const ValueKey('practice_demo_finger'),
                size: icon,
                color: AppColors.primaryDeep,
                shadows: const [
                  Shadow(color: Color(0x33000000), blurRadius: 6),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _DemoTracePainter extends CustomPainter {
  _DemoTracePainter({
    required this.circle,
    required this.t,
    required this.point,
    required this.steps,
  });
  final bool circle;
  final double t;
  final Offset Function(double) point;
  final int steps;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0) return;
    final paint = Paint()
      ..color = AppColors.primary.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final path = Path()..moveTo(point(0).dx, point(0).dy);
    final n = math.max(1, (steps * t).ceil());
    for (var i = 1; i <= n; i++) {
      final p = point(math.min(t, i / steps));
      path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_DemoTracePainter old) =>
      old.t != t || old.circle != circle;
}
