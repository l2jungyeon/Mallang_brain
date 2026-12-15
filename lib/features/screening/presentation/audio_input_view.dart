import 'package:flutter/material.dart';

import '../../../app/app_config.dart' show showDevInfo;
import '../../../app/design.dart';

import '../domain/audio_input.dart' show AudioProtocol;
import 'audio_capture_controller.dart';

class AudioInputView extends StatelessWidget {
  const AudioInputView({
    super.key,
    required this.controller,
    required this.onSubmit,
    required this.onRestart,
  });
  final AudioCaptureController controller;
  final VoidCallback onSubmit, onRestart;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final protocol = controller.context.protocol;
      final picture = protocol.taskType == 'picture_description';
      final recording = controller.stage == AudioStage.recording;
      final seconds = (controller.remainingMs / 1000).ceil();
      // 남은 시간은 녹음 전·중에만(녹음 뒤에는 상태 칩 하나만 한 줄로).
      final showTime =
          picture &&
          const {
            AudioStage.ready,
            AudioStage.starting,
            AudioStage.recording,
          }.contains(controller.stage);
      final canRestart =
          controller.canRestart &&
          const {
            AudioStage.captured,
            AudioStage.invalid,
            AudioStage.error,
            AudioStage.interrupted,
          }.contains(controller.stage);
      return TaskLayout(
        // 동물 이름 말하기는 가운데가 숫자 하나라 안내문에 자리를 더 준다(글씨가 줄지 않게).
        promptShare: picture ? 0.3 : 0.42,
        prompt: picture
            ? const PromptBox(
                title: '그림을 보고 이야기해요',
                icon: Icons.image_outlined,
                text: '보이는 장면을 자유롭게 말해 주세요.\n다 말하면 녹음 정지를 눌러요.',
              )
            : PromptBox(
                title: '${protocol.categoryLabel ?? '단어'} 이름을 말해 주세요',
                icon: Icons.record_voice_over_outlined,
                text: '60초 동안 최대한 많이 말해 주세요.\n15초가 넘으면 일찍 끝내도 돼요.',
              ),
        body: picture
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: protocol.stimulusImage == null
                        ? const FittedBox(child: DemoParkScene())
                        : Semantics(
                            label: 'Cookie Theft 그림: 부엌 장면',
                            child: Image.memory(
                              protocol.stimulusImage!,
                              fit: BoxFit.contain,
                              gaplessPlayback: true,
                              errorBuilder: (_, _, _) =>
                                  const FittedBox(child: DemoParkScene()),
                            ),
                          ),
                  ),
                  // 그림 밑 출처·설명 글은 쓰지 않는다(2026-11-30 사용자 요청). 저작권
                  // 표시는 홈 제목 줄의 '출처·저작권' 창에 모아 둔다.
                ],
              )
            : Center(
                child: FittedBox(
                  child: Column(
                    children: [
                      Text(
                        '$seconds',
                        style: TextStyle(
                          fontSize: 96,
                          height: 1.1,
                          fontWeight: FontWeight.w800,
                          color: recording
                              ? AppColors.primary
                              : AppColors.muted,
                        ),
                      ),
                      const Text(
                        '초 남음',
                        style: TextStyle(fontSize: AppType.title),
                      ),
                    ],
                  ),
                ),
              ),
        actions: [
          // 상태 줄은 늘 한 줄·같은 높이(2026-11-30 사용자 보고: 녹음 시작을 누르면
          // '마이크 확인'·'녹음 시작' 글이 길어 두 줄이 되며 그림이 작아졌다). 아주
          // 좁은 화면에서만 줄 전체를 같은 비율로 줄인다(줄 높이는 그대로).
          SizedBox(
            height:
                MediaQuery.textScalerOf(context).scale(AppType.small) *
                    AppType.labelHeight +
                14,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ToneChip(
                    controller.playbackFailed &&
                            controller.stage == AudioStage.captured
                        ? '재생하지 못했어요 · 음량을 확인해요'
                        : audioStageText(controller.stage),
                    icon: recording
                        ? Icons.fiber_manual_record
                        : Icons.mic_none,
                    tone: recording || controller.playbackFailed
                        ? Tone.alert
                        : Tone.info,
                  ),
                  if (showTime) ...[
                    const SizedBox(width: AppGap.s),
                    ToneChip(
                      '$seconds초 남음',
                      icon: Icons.timer_outlined,
                      tone: Tone.neutral,
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (showDevInfo && controller.cleanupFailed)
            const Text('[개발] 일부 임시 파일 정리를 마치지 못했습니다. 다음 앱 실행 시 다시 정리합니다.'),
          // 버튼은 늘 한 줄(높이 64): '재녹음'도 같은 줄 왼쪽에 둔다. 녹음을 멈춰
          // 버튼이 바뀌어도 그림 칸 크기가 그대로이고, 따로 줄을 잡지 않아 그림이
          // 화면 폭까지 커진다(2026-11-30 사용자 요청).
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Row(
              children: [
                if (canRestart) ...[
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: AppGap.s),
                    ),
                    onPressed: onRestart,
                    child: const Text('재녹음'),
                  ),
                  const SizedBox(width: AppGap.s),
                ],
                Expanded(child: _mainAction(protocol, recording)),
              ],
            ),
          ),
        ],
      );
    },
  );

  Widget _mainAction(AudioProtocol protocol, bool recording) {
    // 버튼 안쪽 여백을 줄여 '재녹음'과 한 줄에 두어도 글씨가 줄지 않게.
    const tight = EdgeInsets.symmetric(
      horizontal: AppGap.m,
      vertical: AppGap.l,
    );
    if (controller.stage == AudioStage.permanentlyDenied) {
      return OutlinedButton(
        onPressed: controller.openPermissionSettings,
        child: const Text('앱 설정 열기'),
      );
    }
    if (controller.stage == AudioStage.captured) {
      return ActionPair(
        secondary: OutlinedButton(
          style: OutlinedButton.styleFrom(padding: tight),
          onPressed: controller.canSubmit ? controller.togglePlayback : null,
          child: Text(controller.playing ? '듣기 멈춤' : '다시 듣기'),
        ),
        primary: FilledButton(
          style: FilledButton.styleFrom(padding: tight),
          onPressed: controller.canSubmit ? onSubmit : null,
          child: const Text('녹음 제출'),
        ),
      );
    }
    return FilledButton.icon(
      style: recording
          ? FilledButton.styleFrom(backgroundColor: AppColors.alert)
          : null,
      onPressed: recording
          // Fixed-length tasks may still be stopped early (demo
          // flow check); the server marks them insufficient_data.
          ? controller.stop
          : controller.canStart
          ? controller.start
          : null,
      icon: Icon(
        recording ? Icons.stop_circle_outlined : Icons.mic_none,
        size: 28,
      ),
      // 버튼 높이 고정: 긴 글('… 평가 불가')도 한 줄로(넘치면 글만 조금 줄임).
      label: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          !recording
              ? '녹음 시작'
              : protocol.fixedDuration
              ? '녹음 정지 (${protocol.maximumMs ~/ 1000}초 전이면 평가 불가)'
              : '녹음 정지',
          maxLines: 1,
        ),
      ),
    );
  }
}

String audioStageText(AudioStage stage) => switch (stage) {
  AudioStage.ready => '녹음 준비',
  // 한 줄에 들어가게 짧게(상태 줄 높이 고정, 2026-11-30).
  AudioStage.requestingPermission => '마이크 확인 중…',
  AudioStage.denied => '마이크를 허용해 주세요',
  AudioStage.permanentlyDenied => '설정에서 마이크를 켜 주세요',
  AudioStage.unsupported => '녹음할 수 없는 기기예요',
  AudioStage.starting => '녹음 시작 중…',
  AudioStage.recording => '녹음 중',
  AudioStage.stopping => '녹음 멈추는 중…',
  AudioStage.validating => '녹음 확인 중…',
  AudioStage.captured => '녹음 완료 · 들어 보고 제출해요',
  AudioStage.submitting => '녹음 보내는 중…',
  AudioStage.submitted => '제출 완료',
  AudioStage.invalid => '녹음이 잘 안 됐어요',
  AudioStage.error => '녹음에 문제가 생겼어요',
  AudioStage.interrupted => '녹음이 중간에 멈췄어요',
};

/// Original code-rendered stimulus: park, house, two people, tree and sun.
class DemoParkScene extends StatelessWidget {
  const DemoParkScene({super.key});
  @override
  Widget build(BuildContext context) => Semantics(
    label: '자체 데모 그림: 집 옆 공원에서 두 사람이 나무와 해 아래 산책하는 장면',
    // 폭도 정해 둬야 FittedBox 안에서 0폭으로 사라지지 않는다(그림 좌표 400×220).
    child: const SizedBox(
      width: 400,
      height: 220,
      child: CustomPaint(painter: _ParkPainter()),
    ),
  );
}

class _ParkPainter extends CustomPainter {
  const _ParkPainter();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 400, size.height / 220);
    final paint = Paint();
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 400, 220),
      paint..color = const Color(0xffdceffa),
    );
    canvas.drawRect(
      const Rect.fromLTWH(0, 160, 400, 60),
      paint..color = const Color(0xff9ec88c),
    );
    canvas.drawCircle(
      const Offset(345, 38),
      22,
      paint..color = const Color(0xffffd568),
    );
    canvas.drawRect(
      const Rect.fromLTWH(25, 100, 85, 70),
      paint..color = const Color(0xffe6b59e),
    );
    canvas.drawPath(
      Path()
        ..moveTo(16, 100)
        ..lineTo(67, 53)
        ..lineTo(118, 100)
        ..close(),
      paint..color = const Color(0xffac6a51),
    );
    canvas.drawRect(
      const Rect.fromLTWH(58, 135, 20, 35),
      paint..color = const Color(0xff59717d),
    );
    canvas.drawRect(
      const Rect.fromLTWH(295, 102, 12, 70),
      paint..color = const Color(0xff8f6950),
    );
    canvas.drawCircle(
      const Offset(300, 84),
      39,
      paint..color = const Color(0xff438363),
    );
    for (final x in [170.0, 230.0]) {
      canvas.drawCircle(
        Offset(x, 100),
        13,
        paint..color = const Color(0xffc48965),
      );
      canvas.drawLine(
        Offset(x, 114),
        Offset(x, 151),
        paint
          ..color = const Color(0xff526fa2)
          ..strokeWidth = 12,
      );
      canvas.drawLine(
        Offset(x, 125),
        Offset(x - 19, 141),
        paint..strokeWidth = 7,
      );
      canvas.drawLine(Offset(x, 125), Offset(x + 19, 137), paint);
      canvas.drawLine(
        Offset(x, 150),
        Offset(x - 12, 178),
        paint..color = const Color(0xff354d5b),
      );
      canvas.drawLine(Offset(x, 150), Offset(x + 12, 178), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ParkPainter oldDelegate) => false;
}
