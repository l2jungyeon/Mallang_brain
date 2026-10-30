import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../screening/domain/screening_plan.dart';
import 'quiz_preview_content.dart';
import 'quiz_preview_controller.dart';
import 'quiz_preview_trials.dart';
import 'training_visuals.dart';
import 'quiz_preview_visuals.dart';
import '../training_catalog.dart';

class QuizPreviewGallery extends StatelessWidget {
  const QuizPreviewGallery({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text('${const QuizPreviewRepository().load().length}유형 퀴즈 테스트'),
    ),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('선별 한국어 콘텐츠·자체 생성 과제 · 규준 검사 아님'),
          const Text(
            '정답/수행 기록을 볼 수 있지만 인지 상태를 평가하지 않습니다. '
            '다양한 인지 활동을 한국어로 체험해 보세요. 유형별 안내에 따라 진행합니다.',
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const QuizPreviewTour()),
            ),
            child: Text(
              '전체 ${const QuizPreviewRepository().load().length}유형 연속 테스트',
            ),
          ),
          for (final spec in const QuizPreviewRepository().load())
            Card(
              child: ListTile(
                title: Text(spec.title),
                subtitle: Text(spec.domain),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => QuizPreviewScreen(spec: spec),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class QuizPreviewTour extends StatefulWidget {
  const QuizPreviewTour({super.key});
  @override
  State<QuizPreviewTour> createState() => _QuizPreviewTourState();
}

class _QuizPreviewTourState extends State<QuizPreviewTour> {
  final specs = const QuizPreviewRepository().load();
  int index = 0;
  final List<(String, List<PreviewObservation>)> results = [];
  @override
  Widget build(BuildContext context) {
    if (index == specs.length) {
      return Scaffold(
        appBar: AppBar(title: Text('${specs.length}유형 테스트 결과')),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Text('연습 수행 기록 · 선별검사 결과/인지 점수와 별개입니다.'),
              for (final result in results)
                ExpansionTile(
                  title: Text(result.$1),
                  subtitle: Text('${result.$2.length}개 시행 완료'),
                  children: [
                    for (final observation in result.$2)
                      PreviewResultCard(observation),
                  ],
                ),
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('유형 목록으로'),
              ),
            ],
          ),
        ),
      );
    }
    return QuizPreviewScreen(
      key: ValueKey(index),
      spec: specs[index],
      position: '유형 ${index + 1} / ${specs.length}',
      onFinished: (records) => setState(() {
        results.add((specs[index].title, List.unmodifiable(records)));
        index++;
      }),
    );
  }
}

class QuizPreviewScreen extends StatefulWidget {
  const QuizPreviewScreen({
    super.key,
    required this.spec,
    this.clock,
    this.random,
    this.protocol = const PreviewProtocol(),
    this.position,
    this.onFinished,
    this.training = false,
    this.suppliedTrials,
    this.onObservation,
    this.nextTrial,
    this.onLearningCompleted,
    this.onResponsePresented,
    this.onLearningTrialCompleted,
    this.onRestart,
  });
  final QuizPreviewSpec spec;
  final MonotonicClock? clock;
  final Random? random;
  final PreviewProtocol protocol;
  final String? position;
  final ValueChanged<List<PreviewObservation>>? onFinished;
  final bool training;
  final List<PreviewTrial>? suppliedTrials;
  final ValueChanged<PreviewObservation>? onObservation;
  final PreviewTrial Function(int)? nextTrial;
  final ValueChanged<List<String>>? onLearningCompleted;
  final VoidCallback? onResponsePresented;
  final ValueChanged<PreviewTrial>? onLearningTrialCompleted;
  final VoidCallback? onRestart;
  @override
  State<QuizPreviewScreen> createState() => _QuizPreviewScreenState();
}

class _QuizPreviewScreenState extends State<QuizPreviewScreen>
    with WidgetsBindingObserver {
  late final QuizPreviewController c;
  final recall = TextEditingController();
  final scroll = ScrollController();
  Timer? timer;
  bool asking = false;
  bool finishing = false;
  int scheduledRevision = -1;
  @override
  void initState() {
    super.initState();
    c = QuizPreviewController(
      widget.spec,
      clock: widget.clock,
      random: widget.random,
      protocol: widget.protocol,
      suppliedTrials: widget.suppliedTrials,
      onObservation: widget.onObservation,
      nextTrial: widget.nextTrial,
      onLearningCompleted: widget.onLearningCompleted,
      onResponsePresented: widget.onResponsePresented,
      onLearningTrialCompleted: widget.onLearningTrialCompleted,
    )..addListener(changed);
    WidgetsBinding.instance.addObserver(this);
  }

  void changed() {
    if (!mounted) return;
    if (c.active) {
      timer ??= Timer.periodic(
        const Duration(milliseconds: 25),
        (_) => c.tick(),
      );
    } else {
      timer?.cancel();
      timer = null;
    }
    setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      c.interrupt();
      recall.clear();
    }
  }

  Future<void> leave() async {
    if (asking) return;
    if (c.active || c.stage == PreviewStage.feedback) {
      asking = true;
      c.interrupt();
      recall.clear();
      final exit = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('진행을 멈췄습니다'),
          content: const Text(
            '화면을 가린 동안 반응을 측정하지 않습니다. 진행 중인 시행은 미완료입니다. 나갈까요?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('화면으로 돌아가기'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('중단하기'),
            ),
          ],
        ),
      );
      asking = false;
      if (!mounted || exit != true) return;
    }
    c.interrupt();
    recall.clear();
    if (mounted) Navigator.pop(context);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    timer?.cancel();
    c.removeListener(changed);
    c.dispose();
    recall.dispose();
    scroll.dispose();
    super.dispose();
  }

  void reset() {
    recall.clear();
    if (widget.onRestart != null) {
      widget.onRestart!();
      return;
    }
    runFromTop(() => c.reset(next: true));
  }

  void runFromTop(VoidCallback action) {
    action();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && scroll.hasClients) scroll.jumpTo(0);
    });
  }

  String get runningRule => switch (widget.spec.kind) {
    PreviewKind.tower => '목표 그림과 같게 공을 하나씩 옮기세요. 용량은 3·2·1개입니다.',
    PreviewKind.corsi => c.trial.condition,
    PreviewKind.goNoGo => c.trial.condition,
    PreviewKind.heartsFlowers => '하트: 같은 쪽 · 꽃: 반대쪽',
    PreviewKind.continuousAttention => 'X에는 멈춤 · 그 외 글자에는 반응',
    PreviewKind.vigilance => '원: 휴식 · 십자: 준비 · X에만 반응',
    PreviewKind.spatialCue => '중앙을 보다가 실제 X 위치에 반응하세요.',
    PreviewKind.digitSymbol => '대응표에서 숫자의 기호를 선택하세요.',
    PreviewKind.mentalRotation => '회전만 같으면 같은 모양 · 거울상은 다른 모양',
    PreviewKind.stroop => '뜻은 무시하고 글씨 색을 고르세요.',
    PreviewKind.flanker => '가운데 화살표 방향을 고르세요.',
    PreviewKind.lexical => '단어인지 비단어인지 고르세요.',
    PreviewKind.simpleReaction => '원이 나타날 때만 누르세요.',
    PreviewKind.choiceReaction => '표적과 같은 버튼을 누르세요.',
    PreviewKind.recognition => '실제 본 단어인지 선택하세요. 연관돼도 제시하지 않은 단어가 있습니다.',
    _ => widget.spec.instruction,
  };

  @override
  Widget build(BuildContext context) {
    if (c.active && scheduledRevision != c.revision) {
      scheduledRevision = c.revision;
      final revision = c.revision;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) c.acknowledgeFrame(revision);
      });
    }
    if (widget.training && c.active) return trainingActiveView();
    return PopScope(
      canPop: !c.active && c.stage != PreviewStage.feedback,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) leave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.spec.title),
          leading: IconButton(
            onPressed: leave,
            tooltip: widget.training ? '활동 나가기' : '테스트 나가기',
            icon: const Icon(Icons.arrow_back),
          ),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            controller: scroll,
            padding: const EdgeInsets.all(20),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.position != null) Text(widget.position!),
                    if (!widget.training)
                      const Text(
                        '짧은 데모 · 임상 검사/치료 아님 · 기록은 메모리만 사용',
                        style: TextStyle(fontSize: 13),
                      ),
                    const SizedBox(height: 12),
                    Text(
                      c.active ? runningRule : widget.spec.instruction,
                      style: TextStyle(fontSize: c.active ? 16 : 21),
                    ),
                    const SizedBox(height: 12),
                    Text('시행 ${c.index + 1} / ${c.trials.length}'),
                    Text(switch (c.stage) {
                      PreviewStage.ready => '안내',
                      PreviewStage.learning => '학습 중',
                      PreviewStage.gap => '자극 사이 간격',
                      PreviewStage.delay => '기억 유지 구간',
                      PreviewStage.rest => '휴식',
                      PreviewStage.fixation => '준비',
                      PreviewStage.cue => '단서 제시',
                      PreviewStage.response => '응답 구간',
                      PreviewStage.feedback => '시행 결과',
                      PreviewStage.completed => '완료',
                      PreviewStage.interrupted => '중단',
                    }, key: ValueKey('preview_phase_${c.stage.name}')),
                    if (c.stage == PreviewStage.ready) ...[
                      if (!widget.training) Text(widget.spec.limitation),
                      if (!widget.training &&
                          widget.spec.kind == PreviewKind.goNoGo &&
                          c.index == 0)
                        Wrap(
                          spacing: 8,
                          children: [
                            ChoiceChip(
                              label: const Text('jsPsych 도형'),
                              selected: !c.peblGoNoGo,
                              onSelected: (_) => c.setGoNoGoProtocol(false),
                            ),
                            ChoiceChip(
                              label: const Text('PEBL 글자·규칙 역전'),
                              selected: c.peblGoNoGo,
                              onSelected: (_) => c.setGoNoGoProtocol(true),
                            ),
                          ],
                        ),
                      const SizedBox(height: 12),
                      if (widget.spec.kind == PreviewKind.goNoGo)
                        Text(c.trial.condition),
                      FilledButton(
                        onPressed: () => runFromTop(() {
                          c.refreshReadyTrial();
                          c.start();
                        }),
                        child: Text(widget.training ? '활동 시작' : '테스트 시작'),
                      ),
                    ],
                    if (c.active) ...[
                      if (widget.spec.kind == PreviewKind.goNoGo ||
                          widget.spec.kind == PreviewKind.corsi)
                        Text(
                          c.trial.condition,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      const SizedBox(height: 12),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: visual(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (c.stage == PreviewStage.learning &&
                          widget.spec.kind == PreviewKind.matrixRotation)
                        FilledButton(
                          onPressed: c.completePatternLearning,
                          child: const Text('패턴 기억 완료'),
                        )
                      else if (c.stage == PreviewStage.response)
                        ...responses()
                      else if (c.timed)
                        ...choiceButtons()
                      else
                        Text(
                          c.trial.manualLearning
                              ? '읽기를 마치면 이야기 가리기를 눌러 주세요.'
                              : '자극이 자동으로 진행됩니다. 보고 기억하세요.',
                        ),
                      if (c.notice.isNotEmpty) Text(c.notice),
                    ],
                    if (c.stage == PreviewStage.feedback) ...[
                      const Text(
                        '이번 시행 결과',
                        style: TextStyle(
                          fontSize: 25,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      PreviewResultCard(c.observations.last),
                      if (widget.spec.kind == PreviewKind.matrixRotation)
                        Wrap(
                          spacing: 16,
                          runSpacing: 12,
                          alignment: WrapAlignment.center,
                          children: [
                            Column(
                              children: [
                                const Text('학습한 패턴'),
                                PreviewMatrix(
                                  c.trial.referenceCells,
                                  size: c.trial.matrixSize,
                                ),
                              ],
                            ),
                            Column(
                              children: [
                                const Text('비교한 패턴'),
                                PreviewMatrix(
                                  c.trial.cells,
                                  size: c.trial.matrixSize,
                                ),
                              ],
                            ),
                          ],
                        ),
                      if (widget.spec.kind == PreviewKind.tower)
                        PreviewTower(pegs: c.pegs),
                      if (c.trial.answer != null && c.trial.go)
                        Text('정답: ${c.trial.choices[c.trial.answer!]}'),
                      if (c.trial.answerText != null)
                        Text('정답 단어: ${c.trial.answerText}'),
                      FilledButton(
                        onPressed: () {
                          recall.clear();
                          runFromTop(c.next);
                        },
                        child: Text(
                          c.index + 1 == c.trials.length ? '활동 결과 보기' : '다음 문제',
                        ),
                      ),
                    ],
                    if (c.stage == PreviewStage.completed) ...[
                      Text(
                        widget.training ? '활동 완료' : '유형 테스트 완료',
                        style: TextStyle(
                          fontSize: 25,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (!widget.training)
                        const Text(
                          '임상 총점·영역 정상/저하 판정을 계산하지 않습니다. 반응시간은 화면·기기 지연의 영향을 받습니다.',
                        ),
                      for (final record in c.observations)
                        PreviewResultCard(record),
                      if (widget.onFinished != null)
                        FilledButton(
                          onPressed: () {
                            if (finishing) return;
                            finishing = true;
                            widget.onFinished!(c.observations);
                          },
                          child: Text(widget.training ? '다음 활동' : '다음 유형'),
                        ),
                    ],
                    if (c.stage == PreviewStage.interrupted)
                      const Text('테스트 중단 · 진행 중이던 시행은 완료로 처리하지 않았습니다.'),
                    if (widget.training &&
                        widget.spec.kind == PreviewKind.recognition)
                      const Text(
                        '학습한 단어 묶음은 끝까지 유지합니다. 자동 난이도 조절은 다음 새 학습부터 적용합니다.',
                      ),
                    const SizedBox(height: 16),
                    OutlinedButton(
                      onPressed: reset,
                      child: Text(widget.training ? '이 활동 다시 시작' : '처음부터 새 회차'),
                    ),
                    if (widget.training && c.stage == PreviewStage.ready)
                      ExpansionTile(
                        title: const Text('활동 출처'),
                        children: [
                          Text(widget.spec.sourcePaths.join('\n')),
                          if (widget.spec.kind == PreviewKind.recognition)
                            Text(TrainingCatalog.notice),
                        ],
                      ),
                    if (!widget.training)
                      ExpansionTile(
                        title: const Text('데모 설정·출처·제약'),
                        children: [
                          Text(widget.spec.limitation),
                          Text(
                            'protocol: ${c.protocol.id} · 단어 제시 ${c.protocol.learningMs}ms · 간격 ${c.protocol.gapMs}ms · 지연 ${c.protocol.delayMs}ms · 응답창 ${c.protocol.responseMs}ms',
                          ),
                          const Text(
                            '시간은 화면 프레임 확인 뒤 monotonic clock으로 기록합니다. 실제 디스플레이 광학 측정은 아닙니다. '
                            '전체 원본 runtime/한국어/터치 타당성은 미검증입니다. 추천·적응형 난이도·선별검사에는 기록을 합산하지 않습니다.',
                          ),
                          Text('원본 참조: ${widget.spec.sourcePaths.join(', ')}'),
                          if (widget.spec.kind == PreviewKind.recognition)
                            Text(TrainingCatalog.notice),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The response panel is anchored to the viewport, independent of stimulus
  /// height, phase labels, or loading. Touch targets never move on appearance.
  Widget trainingActiveView() {
    final fixedPanel = c.timed;
    final revision = c.revision;
    Widget exits() => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: TextButton(
                onPressed: c.stage == PreviewStage.response
                    ? () => c.dismiss(PreviewResponseStatus.unknown)
                    : null,
                child: const Text('모르겠어요'),
              ),
            ),
            Expanded(
              child: TextButton(
                onPressed: c.stage == PreviewStage.response
                    ? () => c.dismiss(PreviewResponseStatus.skipped)
                    : null,
                child: const Text('건너뛰기'),
              ),
            ),
          ],
        ),
        TextButton(
          onPressed: c.stage == PreviewStage.response ? c.help : null,
          child: const Text('안내 다시 보기'),
        ),
      ],
    );
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (p, _) {
        if (!p) leave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.spec.title),
          leading: IconButton(
            onPressed: leave,
            tooltip: '활동 나가기',
            icon: const Icon(Icons.arrow_back),
          ),
        ),
        bottomNavigationBar: fixedPanel
            ? SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ...choiceButtons(expectedRevision: revision),
                      exits(),
                    ],
                  ),
                ),
              )
            : null,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      widget.position ?? '인지 활동',
                      style: const TextStyle(fontSize: 14),
                    ),
                    Text(
                      '활동 · 자동 수준 ${c.trial.level + 1}',
                      style: const TextStyle(fontSize: 14),
                    ),
                    Text(
                      runningRule,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 16),
                    ),
                    SizedBox(
                      height: 48,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          switch (c.stage) {
                            PreviewStage.learning => '보고 기억하세요',
                            PreviewStage.gap || PreviewStage.delay => '기억해 두세요',
                            PreviewStage.rest => '잠시 쉬세요',
                            PreviewStage.fixation => '준비',
                            PreviewStage.cue => '단서를 보세요',
                            _ => '생각한 뒤 응답하세요',
                          },
                          key: ValueKey('preview_phase_${c.stage.name}'),
                          style: const TextStyle(fontSize: 16),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  controller: scroll,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: visual(),
                        ),
                      ),
                      if (!fixedPanel) ...[
                        if (c.stage == PreviewStage.learning &&
                            widget.spec.kind == PreviewKind.matrixRotation)
                          FilledButton(
                            onPressed: c.completePatternLearning,
                            child: const Text('패턴 기억 완료'),
                          ),
                        if (c.stage == PreviewStage.response) ...responses(),
                        exits(),
                      ],
                      if (c.notice.isNotEmpty) Text(c.notice),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> choiceButtons({int? expectedRevision}) => [
    LayoutBuilder(
      builder: (context, box) {
        final columns = c.trial.choices.length > 4
            ? 3
            : c.trial.choices.length == 1
            ? 1
            : 2;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < c.trial.choices.length; i++)
              SizedBox(
                width: (box.maxWidth - (columns - 1) * 8) / columns,
                child: OutlinedButton(
                  key: ValueKey('preview_choice_$i'),
                  onPressed: () => c.choose(
                    i,
                    expectedRevision: expectedRevision ?? c.revision,
                  ),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 56),
                    padding: const EdgeInsets.all(8),
                  ),
                  child: Text(
                    c.trial.choices[i],
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
              ),
          ],
        );
      },
    ),
  ];
  List<Widget> responses() {
    final revision = c.revision;
    if (c.trial.selfCheck) {
      return [
        FilledButton(
          onPressed: () => c.revealName(expectedRevision: revision),
          child: const Text('정답 보기'),
        ),
      ];
    }
    if (widget.spec.kind == PreviewKind.gridCopy) {
      return [
        FilledButton(
          onPressed: () => c.submitGrid(expectedRevision: revision),
          child: const Text('모양 확인'),
        ),
      ];
    }
    if (widget.spec.kind == PreviewKind.netPuzzle) {
      return [Text('타일 회전 ${c.moves}회 · 모두 연결하면 자동 완료')];
    }
    switch (widget.spec.kind) {
      case PreviewKind.corsi:
        return [Text('입력 ${c.taps.length} / ${c.expectedSequence.length}')];
      case PreviewKind.tower:
        return [
          Text('이동 ${c.moves}회 · 용량 위반 ${c.illegalMoves}회'),
          const Text('목표 배치와 같아지면 자동으로 완료됩니다.'),
        ];
      case PreviewKind.freeRecall:
      case PreviewKind.pairedRecall:
        return [
          TextField(
            controller: recall,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: '기억한 단어',
              border: OutlineInputBorder(),
            ),
          ),
          FilledButton(
            onPressed: () {
              c.recall(recall.text);
              recall.clear();
            },
            child: const Text('회상 제출'),
          ),
        ];
      default:
        return choiceButtons();
    }
  }

  Widget bigText(String value, {Color? color}) => Center(
    child: Text(
      value,
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: color),
    ),
  );
  Widget visual() {
    final k = widget.spec.kind;
    final t = c.trial;
    if (c.stage == PreviewStage.rest) {
      return const Column(
        children: [
          Icon(Icons.circle_outlined, size: 90),
          Text('휴식 · 원이 표시되는 동안 기다리세요.'),
        ],
      );
    }
    if (c.stage == PreviewStage.fixation) {
      return const Column(
        children: [
          Text('+', style: TextStyle(fontSize: 50)),
          Text('준비 · 중앙을 보세요.'),
        ],
      );
    }
    if (c.stage == PreviewStage.cue) return PreviewSpatial(cueSide: t.cueSide);
    if (c.stage == PreviewStage.gap || c.stage == PreviewStage.delay) {
      if (k == PreviewKind.corsi) {
        return PreviewCorsi(enabled: false, onTap: c.tapPosition);
      }
      return bigText('+');
    }
    if (c.isLearning) {
      if (t.manualLearning) {
        final revision = c.revision;
        return Column(
          children: [
            Text(
              t.learning[c.learningIndex],
              style: const TextStyle(fontSize: 22),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () => c.completeStudy(expectedRevision: revision),
              child: const Text('읽었어요 · 이야기 가리기'),
            ),
          ],
        );
      }
      if (k == PreviewKind.corsi) {
        return PreviewCorsi(
          highlight: t.sequence[c.learningIndex],
          enabled: false,
          onTap: c.tapPosition,
        );
      }
      if (k == PreviewKind.matrixRotation) {
        return PreviewMatrix(t.referenceCells, size: t.matrixSize);
      }
      return bigText(t.learning[c.learningIndex]);
    }
    if (c.targetHidden) return bigText('+');
    final curatedVisual = trainingVisual(c);
    if (curatedVisual != null) return curatedVisual;
    switch (k) {
      case PreviewKind.mentalRotation:
        return Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          children: [
            PreviewPolygon(variant: t.variant),
            PreviewPolygon(
              angle: t.angle,
              mirror: t.mirror,
              variant: t.variant,
            ),
          ],
        );
      case PreviewKind.matrixRotation:
        return PreviewMatrix(t.cells, size: t.matrixSize);
      case PreviewKind.corsi:
        return PreviewCorsi(enabled: true, onTap: c.tapPosition);
      case PreviewKind.tower:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              '목표 배치',
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            PreviewTower(pegs: t.goal),
            const SizedBox(height: 16),
            const Text('현재 배치 · 기둥을 눌러 옮기세요', textAlign: TextAlign.center),
            PreviewTower(
              pegs: c.pegs,
              selected: c.selectedPeg,
              onTap: c.tapPeg,
            ),
          ],
        );
      case PreviewKind.stroop:
        return bigText(t.text, color: Color(t.color));
      case PreviewKind.goNoGo:
        if (!c.peblGoNoGo) {
          return widget.training
              ? PreviewSpatial(
                  targetSide: t.side % 2,
                  symbol: PreviewShape(t.text),
                )
              : Center(child: PreviewShape(t.text));
        }
        return Column(
          children: [
            for (var row = 0; row < 2; row++)
              Row(
                children: [
                  for (var col = 0; col < 2; col++)
                    Expanded(
                      child: SizedBox(
                        height: 70,
                        child: bigText(t.side == row * 2 + col ? t.text : '·'),
                      ),
                    ),
                ],
              ),
          ],
        );
      case PreviewKind.heartsFlowers:
        return PreviewSpatial(
          targetSide: t.side,
          symbol: Icon(
            t.text == 'heart' ? Icons.favorite : Icons.local_florist,
            size: 52,
            color: Colors.teal.shade800,
          ),
        );
      case PreviewKind.flanker:
        final left = t.text.startsWith('left');
        final conflict = t.text.endsWith('conflict');
        return Row(
          children: [
            for (var i = 0; i < 5; i++)
              Expanded(
                child: Icon(
                  (i == 2
                          ? left
                          : conflict
                          ? !left
                          : left)
                      ? Icons.arrow_back
                      : Icons.arrow_forward,
                  size: 36,
                ),
              ),
          ],
        );
      case PreviewKind.freeRecall:
        return bigText('이제 기억한 단어를 입력하세요.');
      case PreviewKind.pairedRecall:
        return bigText(t.text);
      case PreviewKind.simpleReaction:
        return const Center(child: PreviewShape('circle'));
      case PreviewKind.digitSymbol:
        return Column(
          children: [
            Wrap(
              spacing: 14,
              runSpacing: 8,
              children: [
                for (var i = 0; i < t.choices.length; i++)
                  Text(
                    '${i + 1} = ${t.choices[i]}',
                    style: const TextStyle(fontSize: 22),
                  ),
              ],
            ),
            const Divider(),
            bigText('${t.text} = ?'),
          ],
        );
      case PreviewKind.spatialCue:
        return PreviewSpatial(targetSide: t.side);
      default:
        return bigText(t.text);
    }
  }
}

class PreviewResultCard extends StatelessWidget {
  const PreviewResultCard(this.record, {super.key});
  final PreviewObservation record;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '시행 ${record.trial} · ${record.condition}',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          Text(
            record.status != PreviewResponseStatus.answered
                ? switch (record.status) {
                    PreviewResponseStatus.unknown => '모르겠어요',
                    PreviewResponseStatus.skipped => '건너뜀',
                    PreviewResponseStatus.timedOut => '응답 시간 경과',
                    PreviewResponseStatus.interrupted => '중단 · 미완료',
                    _ => '',
                  }
                : record.correct == null
                ? record.selfChecked
                      ? '자기 확인 · 자동 채점 안 함'
                      : '회상 개수 기록'
                : record.correct!
                ? '정답 / 규칙 충족'
                : '오답 / 누락',
          ),
          if (record.omission) const Text('표적에 반응하지 않음 (누락)'),
          if (record.commission) const Text('비표적에 반응함 (오반응)'),
          if (record.responseMs != null)
            Text('표시 프레임 확인 후 반응: ${record.responseMs} ms'),
          if (record.usedHelp) const Text('안내를 보며 풀었어요'),
          if (record.recalled != null)
            Text(
              '일치 단어 ${record.recalled}개 · 목록 밖 ${record.intrusions}개 · 중복 ${record.duplicates}개',
            ),
          if (record.lureFalseAlarm)
            const Text('미제시 연관 유인어를 보았다고 응답함 · 개인 기억 상태 판정 아님'),
          if (record.retentionIntervalMs != null)
            Text('학습 종료 후 응답 시작까지 ${record.retentionIntervalMs} ms'),
          if (record.moves > 0)
            Text('이동 ${record.moves}회 · 용량 위반 ${record.illegalMoves}회'),
          Text(
            '조기 누름 ${record.earlyResponses}회 · 시행 경과 ${(record.elapsedMs / 1000).toStringAsFixed(1)}초',
          ),
        ],
      ),
    ),
  );
}
