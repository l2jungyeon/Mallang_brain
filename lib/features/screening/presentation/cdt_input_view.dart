import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../app/design.dart';

import '../data/cdt_png_exporter.dart';
import '../domain/cdt_input.dart';
import 'cdt_drawing_controller.dart';

class CdtInputView extends StatelessWidget {
  const CdtInputView({
    super.key,
    required this.drawing,
    required this.exporting,
    required this.exportFailed,
    required this.onSubmit,
    required this.onRestart,
  });
  final CdtDrawingController drawing;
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

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: drawing,
    builder: (context, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionCard(
          title: '시계를 그려주세요',
          tinted: true,
          icon: Icons.draw_outlined,
          children: [
            Text(drawing.protocol.instruction),
            const Text('실제 그림 입력 · 분석은 데모입니다. 흰 영역에 손가락으로 그려주세요.'),
          ],
        ),
        const SizedBox(height: 16),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: AspectRatio(
              aspectRatio:
                  drawing.protocol.logicalWidth /
                  drawing.protocol.logicalHeight,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: AppColors.muted),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(1),
                  child: FittedBox(
                    child: SizedBox(
                      width: drawing.protocol.logicalWidth,
                      height: drawing.protocol.logicalHeight,
                      child: Semantics(
                        label: '시계 그리기 영역',
                        child: ClipRect(
                          child: RawGestureDetector(
                            // Claim drawing gestures so the page scroll cannot steal a stroke.
                            gestures: {
                              EagerGestureRecognizer:
                                  GestureRecognizerFactoryWithHandlers<
                                    EagerGestureRecognizer
                                  >(EagerGestureRecognizer.new, (_) {}),
                            },
                            child: Listener(
                              key: const Key('cdt_canvas'),
                              behavior: HitTestBehavior.opaque,
                              onPointerDown: (e) =>
                                  _pointer(e, CdtPointerEvent.down),
                              onPointerMove: (e) =>
                                  _pointer(e, CdtPointerEvent.move),
                              onPointerUp: (e) =>
                                  _pointer(e, CdtPointerEvent.up),
                              onPointerCancel: (e) =>
                                  _pointer(e, CdtPointerEvent.cancel),
                              child: CustomPaint(
                                painter: CdtPainter(
                                  drawing.strokes,
                                  drawing.protocol,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          exporting
              ? '그림을 PNG로 준비하고 있습니다…'
              : drawing.hasActivePointer
              ? '손가락을 떼면 그림을 제출할 수 있습니다.'
              : drawing.hasDrawing
              ? '그림 입력됨 · 제출하면 이 그림과 획 기록을 함께 보관합니다.'
              : '그림을 그린 뒤 제출해주세요. 빈 그림은 제출할 수 없습니다.',
        ),
        if (drawing.strokes.any((s) => s.status == CdtStrokeStatus.cancelled))
          const Text('취소된 획은 완성 그림에 포함되지 않습니다. 필요하면 다시 그려주세요.'),
        if (exportFailed)
          const StatusBadge(
            'PNG 생성에 실패했습니다. 그림은 유지됩니다. 다시 제출해주세요.',
            icon: Icons.error_outline,
          ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: drawing.canSubmit && !exporting ? onSubmit : null,
          child: const Text('그림 제출'),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: exporting ? null : onRestart,
          child: const Text('다시 그리기'),
        ),
        const SizedBox(height: 12),
        const Text('Demo protocol · 지정 시각과 임상 채점 기준 없음. 다시 그리면 새로운 시도로 시작합니다.'),
      ],
    ),
  );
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
