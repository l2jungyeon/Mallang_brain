import 'package:flutter/material.dart';

import '../../../app/design.dart';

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
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (picture) ...[
            StatusBadge(
              protocol.stimulusImage == null
                  ? '자체 데모 자극 · 원본 임상 검사 아님'
                  : 'Cookie Theft 그림 · 음성 모델 학습과 같은 자극',
              icon: Icons.image_outlined,
            ),
            const SizedBox(height: 16),
            if (protocol.stimulusImage == null)
              const DemoParkScene()
            else ...[
              Semantics(
                label: 'Cookie Theft 그림: 부엌 장면',
                child: Image.memory(
                  protocol.stimulusImage!,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => const DemoParkScene(),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                protocol.stimulusCredit ?? '',
                style: const TextStyle(fontSize: 12),
              ),
            ],
            const SizedBox(height: 16),
            const SectionCard(
              tinted: true,
              title: '그림을 보고 이야기해요',
              children: [Text('그림에 보이는 장면을 자유롭게 설명해주세요. 끝나면 녹음 정지를 누르세요.')],
            ),
            Text('개발용 최대 녹음 ${protocol.maximumMs ~/ 1000}초 · 임상 기준 아님'),
          ] else ...[
            SectionCard(
              tinted: true,
              icon: Icons.chat_outlined,
              title: '데모 범주: ${protocol.categoryLabel}',
              children: const [
                Text('60초 동안 범주에 속하는 단어를 최대한 많이 떠올려 말해주세요. 시간이 끝나면 자동으로 멈춥니다.'),
              ],
            ),
            Text(
              'Demo protocol · 제한 ${protocol.maximumMs ~/ 1000}초 · 임상 규준 아님',
            ),
          ],
          const SizedBox(height: 16),
          SectionCard(
            icon: controller.stage == AudioStage.recording
                ? Icons.mic
                : Icons.mic_none,
            children: [
              const Text(
                '실제 음성 녹음 · 서버 음성 모델이 연결되면 말하기·쉬기 패턴을 분석합니다(내용 전사 없음).',
              ),
              StatusBadge(
                audioStageText(controller.stage),
                icon: controller.stage == AudioStage.recording
                    ? Icons.fiber_manual_record
                    : Icons.info_outline,
              ),
              Text('남은 시간: ${(controller.remainingMs / 1000).ceil()}초'),
              FilledButton.icon(
                onPressed: controller.stage == AudioStage.recording
                    // Fixed-length tasks may still be stopped early (demo
                    // flow check); the server marks them insufficient_data.
                    ? controller.stop
                    : controller.canStart
                    ? controller.start
                    : null,
                icon: Icon(
                  controller.stage == AudioStage.recording
                      ? Icons.stop_circle_outlined
                      : Icons.mic_none,
                ),
                label: Text(
                  controller.stage != AudioStage.recording
                      ? '녹음 시작'
                      : protocol.fixedDuration
                      ? '녹음 정지 (${protocol.maximumMs ~/ 1000}초 전이면 평가 불가)'
                      : '녹음 정지',
                ),
              ),
              if (controller.stage == AudioStage.permanentlyDenied)
                OutlinedButton(
                  onPressed: controller.openPermissionSettings,
                  child: const Text('앱 설정 열기'),
                ),
              if (controller.stage == AudioStage.captured) ...[
                OutlinedButton(
                  onPressed: controller.canSubmit
                      ? controller.togglePlayback
                      : null,
                  child: Text(controller.playing ? '재생 정지' : '녹음 확인'),
                ),
                FilledButton(
                  onPressed: controller.canSubmit ? onSubmit : null,
                  child: const Text('녹음 제출'),
                ),
              ],
              if (controller.playbackFailed)
                const Text('재생에 실패했습니다. 기기 음량을 확인하거나 재녹음해주세요.'),
              if (controller.canRestart)
                OutlinedButton(onPressed: onRestart, child: const Text('재녹음')),
              if (controller.cleanupFailed)
                const Text('일부 임시 파일 정리를 마치지 못했습니다. 다음 앱 실행 시 다시 정리합니다.'),
            ],
          ),
          ExpansionTile(
            title: const Text('입력 정보와 데모 설정'),
            children: [
              if (picture) Text('자극: ${protocol.stimulusId} · 버전 1 · ko-KR'),
              if (controller.capture != null)
                Text(
                  '파일 확인: WAV · ${controller.capture!.file.facts.sampleRateHz} Hz · ${controller.capture!.file.facts.channels}채널 · ${controller.capture!.file.facts.durationMs} ms · ${controller.capture!.file.byteLength} bytes',
                ),
              Text('Protocol: ${protocol.id} · 제출 전 재생으로 입력을 확인할 수 있습니다.'),
            ],
          ),
        ],
      );
    },
  );
}

String audioStageText(AudioStage stage) => switch (stage) {
  AudioStage.ready => '녹음 준비',
  AudioStage.requestingPermission => '마이크 권한 확인 중…',
  AudioStage.denied => '마이크 권한이 거부되었습니다. 녹음 시작을 눌러 다시 요청할 수 있습니다.',
  AudioStage.permanentlyDenied => '마이크 권한 요청이 제한되었습니다. 앱 설정에서 권한을 확인해주세요.',
  AudioStage.unsupported => '이 환경의 권한 또는 WAV 녹음을 지원하지 않습니다.',
  AudioStage.starting => '녹음 시작 중…',
  AudioStage.recording => '녹음 중',
  AudioStage.stopping => '녹음 정지 중…',
  AudioStage.validating => '녹음 파일 검증 중…',
  AudioStage.captured => '녹음 수집 완료 · 제출 대기',
  AudioStage.submitting => '녹음 제출 중…',
  AudioStage.submitted => '녹음 제출 완료',
  AudioStage.invalid => '녹음 파일이 비어 있거나 데모 형식에 맞지 않습니다. 재녹음해주세요.',
  AudioStage.error => '녹음 처리에 실패했습니다. 재녹음해주세요.',
  AudioStage.interrupted => '녹음이 중단되었습니다. 완료 입력으로 사용하지 않습니다.',
};

/// Original code-rendered stimulus: park, house, two people, tree and sun.
class DemoParkScene extends StatelessWidget {
  const DemoParkScene({super.key});
  @override
  Widget build(BuildContext context) => Semantics(
    label: '자체 데모 그림: 집 옆 공원에서 두 사람이 나무와 해 아래 산책하는 장면',
    child: const SizedBox(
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
