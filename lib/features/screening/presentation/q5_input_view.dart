import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import '../../../app/design.dart';
import '../domain/q5_input.dart';
import '../domain/screening_plan.dart';

class RecallInputView extends StatefulWidget {
  const RecallInputView({
    super.key,
    required this.learning,
    required this.onSubmit,
  });

  final bool learning;
  final ValueChanged<String> onSubmit;

  @override
  State<RecallInputView> createState() => _RecallInputViewState();
}

class _RecallInputViewState extends State<RecallInputView> {
  final _answer = TextEditingController();
  bool _reading = false;
  bool _submitted = false;

  @override
  void initState() {
    super.initState();
    _reading = widget.learning;
  }

  void _submit(String answer) {
    if (_submitted) return;
    _submitted = true;
    _answer.clear();
    widget.onSubmit(answer);
  }

  @override
  void dispose() {
    _answer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_reading) {
      return TaskLayout(
        prompt: const PromptBox(
          title: '단어 학습',
          icon: Icons.menu_book_rounded,
          text: '단어를 한 번씩 읽고 기억해 주세요.',
        ),
        body: LayoutBuilder(
          builder: (context, box) {
            const columns = 2;
            final rows = (demoRecallWords.length / columns).ceil();
            final cellH = ((box.maxHeight - (rows - 1) * AppGap.m) / rows)
                .clamp(24.0, 72.0);
            return Column(
              children: [
                for (var r = 0; r < rows; r++) ...[
                  if (r > 0) const SizedBox(height: AppGap.m),
                  SizedBox(
                    height: cellH,
                    child: Row(
                      children: [
                        for (var c = 0; c < columns; c++) ...[
                          if (c > 0) const SizedBox(width: AppGap.m),
                          Expanded(
                            child: r * columns + c < demoRecallWords.length
                                ? _WordTile(demoRecallWords[r * columns + c])
                                : const SizedBox.shrink(),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            );
          },
        ),
        actions: [
          FilledButton(
            onPressed: () => setState(() => _reading = false),
            child: const Text('다 외웠어요'),
          ),
        ],
      );
    }
    return TaskLayout(
      promptShare: 0.35,
      prompt: PromptBox(
        title: widget.learning ? '방금 본 단어 떠올리기' : '아까 본 단어 떠올리기',
        icon: Icons.psychology_alt_outlined,
        text: '기억나는 단어를 띄어쓰기나 쉼표로 구분하여 적어주세요.\n순서는 상관없어요.',
      ),
      // 키보드가 떠 있으면 설명을 접어 입력칸과 제출 버튼이 보이게 한다.
      compactPrompt: PromptBox(
        title: widget.learning ? '방금 본 단어 떠올리기' : '아까 본 단어 떠올리기',
        icon: Icons.psychology_alt_outlined,
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: TextField(
          controller: _answer,
          style: const TextStyle(fontSize: AppType.title),
          decoration: const InputDecoration(labelText: '기억나는 단어'),
          minLines: 1,
          maxLines: 2,
          maxLength: 250,
          autocorrect: false,
          enableSuggestions: false,
          enableIMEPersonalizedLearning: false,
          onChanged: (_) => setState(() {}),
        ),
      ),
      actions: [
        FilledButton(
          onPressed: _answer.text.trim().isEmpty
              ? null
              : () => _submit(_answer.text),
          child: const Text('다 적었어요'),
        ),
        TextButton(
          onPressed: _answer.text.trim().isEmpty ? () => _submit('') : null,
          child: const Text('기억나는 단어 없음'),
        ),
      ],
    );
  }
}

class _WordTile extends StatelessWidget {
  const _WordTile(this.word);
  final String word;
  @override
  Widget build(BuildContext context) => Container(
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: AppColors.softer,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xffddd4ff), width: 1.5),
    ),
    child: FittedBox(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Text(
          word,
          style: const TextStyle(
            fontSize: AppType.headline,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
      ),
    ),
  );
}

class TmtBInputView extends StatefulWidget {
  const TmtBInputView({super.key, required this.onSubmit, this.clock});

  final ValueChanged<TmtBInput> onSubmit;
  final MonotonicClock? clock;

  @override
  State<TmtBInputView> createState() => _TmtBInputViewState();
}

class _TmtBInputViewState extends State<TmtBInputView> {
  // Indices into demoTmtLabels, in board order.
  static const _boardOrder = [
    17,
    5,
    21,
    12,
    2,
    7,
    14,
    0,
    23,
    9,
    20,
    3,
    11,
    18,
    15,
    1,
    24,
    8,
    6,
    22,
    13,
    16,
    4,
    19,
    10,
  ];
  late final _clock = widget.clock ?? StopwatchMonotonicClock();
  Timer? _timer;
  int? _startedMs;
  bool _finished = false;
  int _selected = 0, _errors = 0;
  bool _wrongOrder = false;
  DialogRoute<int>? _confirmation;

  int get _elapsedMs => _startedMs == null ? 0 : _clock.elapsedMs - _startedMs!;

  void _start() {
    if (_startedMs != null) return;
    setState(() => _startedMs = _clock.elapsedMs);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_elapsedMs >= demoTmtTimeLimit.inMilliseconds) {
        _finish(demoTmtTimeLimit.inMilliseconds, timedOut: true);
      } else {
        setState(() {});
      }
    });
  }

  void _select(int index) {
    if (_finished || _confirmation != null || index < _selected) return;
    final elapsedMs = _elapsedMs;
    if (elapsedMs >= demoTmtTimeLimit.inMilliseconds) {
      _finish(demoTmtTimeLimit.inMilliseconds, timedOut: true);
      return;
    }
    setState(() {
      _wrongOrder = index != _selected;
      if (_wrongOrder) {
        _errors++;
      } else {
        _selected++;
      }
    });
    if (_selected == demoTmtLabels.length) {
      _finish(math.max(1, elapsedMs), timedOut: false);
    }
  }

  Future<void> _confirmEarlyTermination() async {
    if (_finished ||
        _confirmation != null ||
        _errors < tmtEarlyTerminationMinimumErrors) {
      return;
    }
    final navigator = Navigator.of(context, rootNavigator: true);
    final confirmation = DialogRoute<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('검사를 여기서 마칠까요?'),
        content: const Text('지금까지 진행한 내용은 기록되며, 검사 결과는 참고용으로 제공돼요.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('계속 진행하기'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(_elapsedMs),
            child: const Text('검사 종료하기'),
          ),
        ],
      ),
    );
    _confirmation = confirmation;
    final confirmedAtMs = await navigator.push(confirmation);
    if (!mounted || _finished) return;
    _confirmation = null;
    final elapsedMs = confirmedAtMs ?? _elapsedMs;
    if (elapsedMs >= demoTmtTimeLimit.inMilliseconds) {
      _finish(demoTmtTimeLimit.inMilliseconds, timedOut: true);
    } else if (confirmedAtMs != null) {
      _finish(math.max(1, elapsedMs), timedOut: false, earlyTerminated: true);
    }
  }

  void _finish(
    int elapsedMs, {
    required bool timedOut,
    bool earlyTerminated = false,
  }) {
    if (_finished) return;
    _finished = true;
    _timer?.cancel();
    final confirmation = _confirmation;
    _confirmation = null;
    if (confirmation != null && confirmation.isActive) {
      confirmation.navigator?.removeRoute(confirmation);
    }

    final omissions = demoTmtLabels.length - _selected;
    final input = earlyTerminated
        ? TmtBInput.earlyTerminated(
            elapsedMs: elapsedMs,
            commissionErrors: _errors,
            omissionErrors: omissions,
          )
        : TmtBInput(
            elapsedMs: elapsedMs,
            commissionErrors: _errors,
            omissionErrors: omissions,
            timedOut: timedOut,
          );
    widget.onSubmit(input);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final remainingSeconds = math.max(
      0,
      demoTmtTimeLimit.inSeconds - _elapsedMs ~/ 1000,
    );
    final timeLabel =
        '${remainingSeconds ~/ 60}:${(remainingSeconds % 60).toString().padLeft(2, '0')}';
    final colors = Theme.of(context).colorScheme;
    final offer = _errors >= tmtEarlyTerminationMinimumErrors;
    if (_startedMs == null) {
      // 시작 전 안내: 2×2 예시 타일을 손가락이 순서대로 누르는 애니메이션
      // (2026-11-25 사용자 요청. 예전 한 줄 예시는 화면 폭에 따라 3+1로 깨졌다).
      return TaskLayout(
        promptShare: 0.32,
        prompt: const PromptBox(
          title: '숫자와 글자 잇기',
          icon: Icons.timeline_rounded,
          // 순서 표시는 한 덩어리로(줄 끝에서 '1 / → 가'처럼 갈라지지 않게 줄바꿈 없는 공백).
          text: '숫자와 글자를 번갈아 눌러 이어요.\n1\u00a0→\u00a0가\u00a0→\u00a02\u00a0→\u00a0나 순서로 시작해요.',
        ),
        body: const TmtOrderDemo(),
        actions: [
          FilledButton(onPressed: _start, child: const Text('선 잇기 시작')),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: AppGap.s,
          runSpacing: AppGap.s,
          children: [
            ToneChip(
              '남은 시간 $timeLabel',
              icon: Icons.timer_outlined,
              tone: remainingSeconds <= 30 ? Tone.warning : Tone.info,
            ),
            ToneChip(
              '연결 $_selected / ${demoTmtLabels.length}',
              icon: Icons.link_rounded,
              tone: Tone.neutral,
            ),
          ],
        ),
        const SizedBox(height: AppGap.s),
        // 두 안내 중 긴 쪽의 자리를 늘 잡아 둔다: 잘못 눌러 안내가 두 줄이 되어도
        // 판 크기·위치가 바뀌지 않는다(2026-11-30 UI 통일).
        StableText(
          keepAll(_wrongOrder ? _wrongOrderText : _nextText),
          candidates: [keepAll(_nextText), keepAll(_wrongOrderText)],
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(color: _wrongOrder ? AppColors.alert : null),
        ),
        const SizedBox(height: AppGap.s),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final side = math.min(
                math.min(constraints.maxWidth, constraints.maxHeight),
                520.0,
              );
              final cell = side / 5;
              Offset center(int position) => Offset(
                (position % 5 + .5) * cell,
                (position ~/ 5 + .5) * cell,
              );
              return Center(
                child: SizedBox.square(
                  dimension: side,
                  child: CustomPaint(
                    painter: _TrailPainter([
                      for (var i = 0; i < _selected; i++)
                        center(_boardOrder.indexOf(i)),
                    ], colors.primary),
                    child: Stack(
                      children: [
                        for (
                          var position = 0;
                          position < _boardOrder.length;
                          position++
                        )
                          Positioned(
                            left: position % 5 * cell,
                            top: position ~/ 5 * cell,
                            width: cell,
                            height: cell,
                            child: Padding(
                              padding: const EdgeInsets.all(3),
                              child: OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  shape: const CircleBorder(),
                                  padding: EdgeInsets.zero,
                                  minimumSize: Size.zero,
                                  backgroundColor: colors.surface,
                                  side: const BorderSide(
                                    color: AppColors.primary,
                                    width: 2,
                                  ),
                                ),
                                onPressed: _boardOrder[position] < _selected
                                    ? null
                                    : () => _select(_boardOrder[position]),
                                child: FittedBox(
                                  child: Text(
                                    demoTmtLabels[_boardOrder[position]],
                                    style: const TextStyle(
                                      fontSize: AppType.title,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        // 조기 종료 제안 칸: 처음부터 자리를 잡아 두어, 실수 5번째에 안내·버튼이
        // 나타나도 판이 줄어들지 않는다(2026-11-30 사용자 보고: 안내가 뜨면 판이
        // 작아짐). 자세한 설명과 '계속 진행하기'는 확인 창에서.
        const SizedBox(height: AppGap.s),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: _offerHeight),
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: StableText(
                  offer ? keepAll(_offerText) : null,
                  candidates: [keepAll(_offerText)],
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: AppColors.ink),
                ),
              ),
              const SizedBox(width: AppGap.m),
              Expanded(
                flex: 2,
                child: offer
                    ? OutlinedButton(
                        onPressed: _confirmEarlyTermination,
                        child: const ButtonLabel('조기 종료'),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static const _nextText = '다음 항목을 눌러 주세요.';
  static const _wrongOrderText = '순서를 확인하고 다음 항목을 눌러 주세요.';
  static const _offerText = '어려우면 여기서 마쳐도 돼요.';

  /// 조기 종료 칸 높이 = 테마의 테두리 버튼 최소 높이.
  static const _offerHeight = 58.0;
}

class _TrailPainter extends CustomPainter {
  const _TrailPainter(this.points, this.color);

  final List<Offset> points;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 3;
    for (var i = 1; i < points.length; i++) {
      canvas.drawLine(points[i - 1], points[i], paint);
    }
  }

  @override
  bool shouldRepaint(_TrailPainter oldDelegate) =>
      !listEquals(oldDelegate.points, points) || oldDelegate.color != color;
}

/// 선 잇기 시작 전 예시: 2×2 타일(1 · 가 / 2 · 나)을 손가락이 순서대로 누르고
/// 선으로 잇는다. 3번 보여 준 뒤 완성된 모습으로 멈추고, 누르면 다시 보여 준다.
/// 기기에서 애니메이션 줄이기를 켜면 완성된 모습만 보인다.
class TmtOrderDemo extends StatefulWidget {
  const TmtOrderDemo({super.key});

  /// 한 번 보여 주는 길이: 타일마다 이동 0.7초 + 누름 0.4초, 끝나고 1.4초 쉼.
  static const loop = Duration(milliseconds: 5800);
  static const loops = 3;

  @override
  State<TmtOrderDemo> createState() => _TmtOrderDemoState();
}

class _TmtOrderDemoState extends State<TmtOrderDemo>
    with SingleTickerProviderStateMixin {
  static const _labels = ['1', '가', '2', '나'];
  static const _move = 0.7, _press = 0.4;
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: TmtOrderDemo.loop,
  );
  bool _still = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    if (_still) {
      _controller.value = 1;
    } else if (!_controller.isAnimating && _controller.value == 0) {
      _play();
    }
  }

  void _play() {
    if (_still) return;
    _controller
      ..value = 0
      ..repeat(count: TmtOrderDemo.loops).whenCompleteOrCancel(() {
        if (mounted) _controller.value = 1;
      });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: '예시: 1, 가, 2, 나 순서로 번갈아 누릅니다',
    button: true,
    onTap: _play,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _play,
      child: LayoutBuilder(
        builder: (context, box) {
          final side = math.min(math.min(box.maxWidth, box.maxHeight), 340.0);
          final tile = side * 0.36;
          Offset at(int i) => Offset(
            side * (i.isEven ? 0.27 : 0.73),
            side * (i < 2 ? 0.27 : 0.73),
          );
          return Center(
            child: SizedBox.square(
              dimension: side,
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  final seconds =
                      _controller.value *
                      TmtOrderDemo.loop.inMilliseconds /
                      1000;
                  // 몇 번째 타일까지 눌렀는지, 지금 그리는 선이 어디까지 왔는지.
                  // 손가락은 예시 가운데서 출발한다(아래 버튼과 겹치지 않게).
                  final rest = Offset(side * 0.5, side * 0.5);
                  var pressed = 0;
                  var reach = 0.0;
                  var finger = rest;
                  var down = false;
                  for (var i = 0; i < _labels.length; i++) {
                    final start = i * (_move + _press);
                    final from = i == 0 ? rest : at(i - 1);
                    if (seconds < start) break;
                    final moving = ((seconds - start) / _move).clamp(0.0, 1.0);
                    final t = Curves.easeInOut.transform(moving);
                    finger = Offset.lerp(from, at(i), t)!;
                    if (i > 0) reach = (i - 1) + t;
                    if (seconds >= start + _move) {
                      pressed = i + 1;
                      down = seconds < start + _move + _press;
                    }
                  }
                  final done = _controller.value >= 1 || _still;
                  if (done) {
                    pressed = _labels.length;
                    reach = _labels.length - 1.0;
                  }
                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _DemoTrailPainter([
                            for (var i = 0; i < _labels.length; i++) at(i),
                          ], reach),
                        ),
                      ),
                      for (var i = 0; i < _labels.length; i++)
                        Positioned(
                          left: at(i).dx - tile / 2,
                          top: at(i).dy - tile / 2,
                          width: tile,
                          height: tile,
                          child: _DemoTile(_labels[i], on: i < pressed),
                        ),
                      if (!done)
                        Positioned(
                          // 손가락 끝(아이콘 위쪽)이 타일의 오른쪽 아래를 눌러
                          // 숫자·글자가 가려지지 않게.
                          left: finger.dx + tile * 0.16 - tile * 0.34,
                          top: finger.dy + tile * 0.2 - tile * 0.08,
                          child: AnimatedScale(
                            scale: down ? 0.86 : 1,
                            duration: const Duration(milliseconds: 120),
                            child: Icon(
                              Icons.touch_app_rounded,
                              size: tile * 0.8,
                              color: AppColors.ink,
                              shadows: const [
                                Shadow(color: Colors.white, blurRadius: 6),
                              ],
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          );
        },
      ),
    ),
  );
}

class _DemoTile extends StatelessWidget {
  const _DemoTile(this.label, {required this.on});
  final String label;
  final bool on;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: on ? AppColors.primary : Colors.white,
      border: Border.all(color: AppColors.primary, width: 3),
    ),
    child: Center(
      child: FractionallySizedBox(
        widthFactor: 0.6,
        heightFactor: 0.6,
        child: FittedBox(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 40,
              fontWeight: FontWeight.w800,
              color: on ? Colors.white : AppColors.primaryDeep,
            ),
          ),
        ),
      ),
    ),
  );
}

/// 예시 타일 사이 선. [reach] 2.5 = 세 번째 선의 절반까지.
class _DemoTrailPainter extends CustomPainter {
  const _DemoTrailPainter(this.points, this.reach);
  final List<Offset> points;
  final double reach;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.primary
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i + 1 < points.length; i++) {
      final part = (reach - i).clamp(0.0, 1.0);
      if (part <= 0) break;
      canvas.drawLine(
        points[i],
        Offset.lerp(points[i], points[i + 1], part)!,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_DemoTrailPainter old) => old.reach != reach;
}
