# 말랑뇌 만들기 — Q&A

## Q1. 앱 실행 중 실시간으로 CDT과정에서 수집된 이미지와 stroke 데이터는 어디서 확인할 수 있어?

현재는 **그리는 동안의 canvas**, **제출 후 PNG 미리보기**, **debugger에서 보는 stroke 원본**으로 나누어 확인할 수 있어요. 실시간 stroke JSON을 보여주는 별도 앱 화면은 아직 없습니다.

### 앱 화면에서 이미지 확인

1. 홈 → 검사 시작 → 데모 검사 시작으로 CDT 화면에 들어갑니다.
2. 그리는 동안 흰 canvas에 표시되는 선이 현재 stroke 목록을 렌더링한 그림입니다. 이때 PNG 파일이 계속 생성되는 것은 아닙니다.
3. **그림 제출**을 누르면 그 시점의 stroke snapshot으로 **640×640 PNG**를 생성합니다.
4. 다음 화면이나 결과 화면의 **수집한 그림 확인**을 누르면 제출된 PNG를 볼 수 있습니다.

PNG와 stroke snapshot은 같은 `attemptId`로 묶입니다. 데이터는 세션 메모리에 보관하며 자동으로 PC나 Android 저장소에 PNG/JSON 파일을 저장하거나 서버에 전송하지 않습니다. 새 검사 시작이나 앱 프로세스 종료 후에는 이전 입력을 복원하지 않습니다.

관련 코드: [canvas와 PNG 미리보기](lib/features/screening/presentation/cdt_input_view.dart), [PNG 생성·제출](lib/features/screening/presentation/screening_controller.dart).

### 그리는 중 stroke를 debugger로 확인

VS Code에서 Flutter 앱을 **Debug 모드**로 실행합니다. [cdt_drawing_controller.dart](lib/features/screening/presentation/cdt_drawing_controller.dart)의 `pointer()` 마지막 `notifyListeners()` 줄에 breakpoint를 걸고 한 획을 그리면, Variables 또는 Watch에서 아래 값을 확인할 수 있습니다. 표현식은 `CdtDrawingController.pointer()`에서 멈춘 stack frame 기준입니다.

| Watch 표현식 | 확인하는 내용 |
|---|---|
| `attemptId` | 현재 그리기 시도의 ID |
| `strokes` | 현재까지 수집한 획 목록 |
| `strokes.last.status` | 마지막 획의 collecting/completed/cancelled 상태 |
| `strokes.last.points` | 마지막 획의 좌표·시각·pointer event 목록 |
| `hasActivePointer` | 손가락이 아직 내려가 있는지 |

각 point에는 0~1로 정규화한 `x`, `y`, 해당 그리기 attempt 시작 기준 `elapsedMs`, `down/move/up/cancel`, 제공되는 경우 정규화한 `pressure`가 있습니다. pointer cancel 획은 기록에 남지만 제출 PNG에는 포함하지 않습니다.

Breakpoint는 매 pointer event마다 멈출 수 있고 수행 시간에도 영향을 줍니다. 데이터 구조를 확인한 뒤 breakpoint를 해제하고, 실제 시간·그리기 감각은 중단 없이 별도로 확인하세요. `freezeForExport()`나 완료 메서드는 데이터 조회용으로 호출하지 않습니다.

### 제출 후 완성 stroke JSON 확인

[screening_controller.dart](lib/features/screening/presentation/screening_controller.dart)의 `submitCdt()`에서 `attempt.cdtInput = capture;` 다음 줄에 breakpoint를 걸면 다음 값을 볼 수 있습니다.

| Watch 표현식 | 확인하는 내용 |
|---|---|
| `capture.attemptId` | PNG와 JSON이 공유하는 시도 ID |
| `capture.png` | PNG bytes — 실제 그림은 앱 미리보기에서 확인 |
| `capture.strokesJson` | metadata와 전체 stroke를 포함하는 JSON 문자열 |
| `capture.drawing.metadata` | 수행 시간, protocol, canvas/export 크기 등 |
| `capture.drawing.strokes` | 완료·취소 상태를 포함한 원본 획 목록 |

제출이 끝나면 진행 중 collector인 `controller.cdt`는 해제되므로, 이후에는 `controller.cdtCapture` 또는 해당 `TaskAttempt.cdtInput`을 확인합니다. `SessionInput.toMetadataJson()`은 CDT metadata만 포함하므로 전체 stroke를 보려면 `CdtCapture.strokesJson`을 사용해야 합니다. 원본 그림·stroke를 `print`/로그나 저장소에 남기는 방식은 사용하지 않습니다.

### PC에서 파일로 열어볼 수 있는 합성 테스트 데이터

```powershell
flutter test test/cdt_test.dart
```

실행 후 [synthetic.png](build/cdt_preview/synthetic.png)와 [synthetic.strokes.json](build/cdt_preview/synthetic.strokes.json)을 열 수 있습니다. 두 파일은 **테스트가 만든 합성 입력**이며 emulator에서 사용자가 그린 그림은 아닙니다. 이번 Q&A 작성에서는 이 명령을 다시 실행하지 않았습니다.
