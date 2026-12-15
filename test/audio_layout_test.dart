// 그림 설명: 녹음 시작을 누르면 마이크를 켜는 동안('마이크 확인 중…', '녹음 시작 중…')
// 상태 글이 길어져 두 줄이 되며 그림이 작아졌다(2026-11-30 사용자 보고). 녹음 준비부터
// 녹음 중까지 모든 상태에서 그림 크기·위치가 같아야 한다.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/app/design.dart';
import 'package:mallang_brain/features/screening/domain/audio_input.dart';
import 'package:mallang_brain/features/screening/domain/audio_ports.dart';
import 'package:mallang_brain/features/screening/presentation/audio_capture_controller.dart';
import 'package:mallang_brain/features/screening/presentation/audio_input_view.dart';

import 'audio_test_support.dart';
import 'screen_walk_support.dart';

void main() {
  setUpAll(loadAppFonts);

  for (final size in [const Size(360, 780), const Size(390, 664)]) {
    testWidgets('$size: picture keeps its size while the mic turns on', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final recorder = FakeRecorder()
        ..permissionWait = Completer<MicrophonePermission>()
        ..startWait = Completer<void>();
      final controller = AudioCaptureController(
        context: AudioContext(
          sessionId: 'layout_session',
          attemptId: 'layout_attempt',
          stepId: 'picture_description',
          phase: 'single',
          protocol: pictureAudioProtocol,
          clock: FakeAudioClock(advanceOnRead: true),
        ),
        recorder: recorder,
        player: FakeAudioPlayer(),
        files: FakeAudioFiles(),
        automaticTicks: false,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: FitPage(
            title: '그림 설명',
            header: const StepProgress(position: 3, total: 6),
            body: AudioInputView(
              controller: controller,
              onSubmit: () {},
              onRestart: () {},
            ),
            bottom: OutlinedButton(onPressed: () {}, child: const Text('중단')),
          ),
        ),
      );
      await tester.pump();
      Rect picture() => tester.getRect(find.byType(DemoParkScene));
      final ready = picture();
      final seen = <String>[];

      await tester.tap(find.text('녹음 시작'));
      await tester.pump();
      seen.add(controller.stage.name);
      expect(picture(), ready, reason: '마이크 확인 중');

      recorder.permissionWait!.complete(MicrophonePermission.granted);
      await tester.pump();
      await tester.pump();
      seen.add(controller.stage.name);
      expect(picture(), ready, reason: '녹음 시작 중');

      recorder.startWait!.complete();
      await tester.pump();
      await tester.pump();
      seen.add(controller.stage.name);
      expect(picture(), ready, reason: '녹음 중');
      expect(seen.last, AudioStage.recording.name);
      expect(seen, contains(AudioStage.requestingPermission.name));
      expect(tester.takeException(), isNull);
    });
  }
}
