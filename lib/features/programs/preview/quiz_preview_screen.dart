import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../../app/design.dart';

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
    appBar: appPageBar(
      context,
      '${const QuizPreviewRepository().load().length}유형 퀴즈 테스트',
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
        appBar: appPageBar(context, '${specs.length}유형 테스트 결과'),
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

/// 활동 수준(0부터) → 난이도 하·중·상(2026-11-30 사용자 요청: '수준 1' 대신).
/// 활동마다 수준은 0~2(일부는 0~1, 0만)라 0=하, 1=중, 2 이상=상.
String difficultyName(int level) => const ['하', '중', '상'][level.clamp(0, 2)];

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
    this.quickFinishLabel,
    this.progress,
  });
  final QuizPreviewSpec spec;

  /// 오늘 활동 중 몇 번째인지(0부터) · 모두 몇 개인지. 있으면 '활동 2 / 8' 글 대신
  /// 길 지도처럼 이어진 점 선(RoadmapLine)으로 보여 준다(2026-11-30 사용자 요청).
  final ({int index, int total})? progress;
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

  /// 값이 있으면 마지막 문제 결과에서 '활동 완료' 쪽을 건너뛰고 이 문구의 버튼으로
  /// 바로 [onFinished] 를 부른다(시연용 회차: 한 문제씩 빠르게 넘김).
  final String? quickFinishLabel;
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
          title: const Text('진행을 멈췄어요'),
          content: const Text('화면을 가린 동안은 기록하지 않아요.\n지금 문제는 완료되지 않아요.\n나갈까요?'),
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

  bool get quickFinish =>
      widget.quickFinishLabel != null &&
      widget.onFinished != null &&
      c.index + 1 == c.trials.length;

  String get runningRule => switch (widget.spec.kind) {
    PreviewKind.tower => '목표 그림과 같게 공을 옮기세요.\n기둥 용량은 3·2·1개예요.',
    PreviewKind.corsi => c.trial.condition,
    PreviewKind.goNoGo => c.trial.condition,
    PreviewKind.heartsFlowers => '하트: 같은 쪽 · 꽃: 반대쪽',
    PreviewKind.continuousAttention => 'X에는 멈춤 · 그 외 글자에는 반응',
    PreviewKind.vigilance => '원: 휴식 · 십자: 준비 · X에만 반응',
    PreviewKind.spatialCue => 'X가 나온 쪽을 누르세요.',
    PreviewKind.digitSymbol => '대응표에서 숫자의 기호를 고르세요.',
    PreviewKind.mentalRotation => '회전만 같으면 같은 모양 · 거울상은 다른 모양',
    PreviewKind.stroop => '뜻은 무시하고 글씨 색을 고르세요.',
    PreviewKind.flanker => '가운데 화살표 방향을 고르세요.',
    PreviewKind.lexical => '단어인지 비단어인지 고르세요.',
    PreviewKind.simpleReaction => '보라 원이 나타나면 바로 누르세요.\n미리 누르면 틀려요.',
    PreviewKind.choiceReaction => '표적과 같은 버튼을 누르세요.',
    PreviewKind.recognition => '실제로 본 단어인지 고르세요.\n비슷해도 안 본 단어가 있어요.',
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
        appBar: appPageBar(
          context,
          widget.spec.title,
          leading: IconButton(
            onPressed: leave,
            tooltip: widget.training ? '활동 나가기' : '테스트 나가기',
            icon: const Icon(Icons.arrow_back),
          ),
        ),
        // 두뇌 활동: '다음 문제'·'다음 활동'은 화면 맨 아래, 문제를 풀 때 보기 버튼이
        // 있던 자리에(2026-11-30 사용자 요청: 손가락을 옮기지 않고 이어 누르게).
        bottomNavigationBar:
            widget.training &&
                (c.stage == PreviewStage.feedback ||
                    (c.stage == PreviewStage.completed &&
                        widget.onFinished != null))
            ? bottomPanel(
                c.stage == PreviewStage.feedback
                    ? feedbackNext()
                    : completedNext(),
              )
            : null,
        body: SafeArea(
          child: Padding(
            padding: appPagePadding,
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: FitBox(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (widget.progress != null)
                        roadmap()
                      else if (widget.position != null)
                        StatusBadge(
                          widget.position!,
                          icon: Icons.route_outlined,
                        ),

                      if (!widget.training)
                        Text(
                          '짧은 데모 · 임상 검사/치료 아님 · 기록은 메모리만 사용',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      const SizedBox(height: AppGap.m),
                      SectionCard(
                        title: c.active ? '활동 안내' : '이렇게 해보세요',
                        tinted: true,
                        children: [
                          Text(
                            keepAll(
                              c.active ? runningRule : widget.spec.instruction,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppGap.m),
                      StepProgress(
                        position: c.index + 1,
                        total: c.trials.length,
                        label: '시행',
                      ),
                      Text(
                        style: Theme.of(context).textTheme.bodySmall,
                        switch (c.stage) {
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
                        },
                        key: ValueKey('preview_phase_${c.stage.name}'),
                      ),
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
                                : '화면이 저절로 넘어가요.\n보고 기억하세요.',
                          ),
                        if (c.notice.isNotEmpty) Text(c.notice),
                      ],
                      if (c.stage == PreviewStage.feedback) ...[
                        Text(
                          '이번 시행 결과',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        PreviewResultCard(
                          c.observations.last,
                          friendly: widget.training,
                          detail: widget.training ? feedbackDetail() : null,
                        ),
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
                        // 두뇌 활동은 정답을 말랑이 결과 상자 안에(2026-11-30 사용자 요청).
                        if (!widget.training &&
                            c.trial.answer != null &&
                            c.trial.go)
                          Text('정답: ${c.trial.choices[c.trial.answer!]}'),
                        if (!widget.training && c.trial.answerText != null)
                          Text('정답 단어: ${c.trial.answerText}'),
                        if (!widget.training) feedbackNext(),
                      ],
                      if (c.stage == PreviewStage.completed) ...[
                        Text(
                          widget.training ? '활동 완료' : '유형 테스트 완료',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        if (!widget.training)
                          const Text(
                            '임상 총점·영역 정상/저하 판정을 계산하지 않습니다. 반응시간은 화면·기기 지연의 영향을 받습니다.',
                          ),
                        if (widget.training)
                          StatusBadge(
                            '${c.observations.length}문제 · 맞힘 ${c.observations.where((o) => o.correct == true).length} · 틀림 ${c.observations.where((o) => o.correct == false).length}',
                            icon: Icons.task_alt_rounded,
                            tone: Tone.success,
                          )
                        else
                          for (final record in c.observations)
                            PreviewResultCard(record),
                        if (widget.onFinished != null && !widget.training)
                          completedNext(),
                      ],
                      if (c.stage == PreviewStage.interrupted)
                        const Text('테스트 중단 · 진행 중이던 시행은 완료로 처리하지 않았습니다.'),
                      if (widget.training &&
                          widget.spec.kind == PreviewKind.recognition)
                        const Text('학습한 단어는 끝까지 그대로예요.\n난이도 조절은 다음 학습부터예요.'),
                      const SizedBox(height: 16),
                      OutlinedButton(
                        onPressed: reset,
                        child: Text(
                          widget.training ? '이 활동 다시 시작' : '처음부터 새 회차',
                        ),
                      ),
                      // 활동 출처는 홈의 '출처·저작권' 창에(2026-11-30 사용자 요청).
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
                            Text(
                              '원본 참조: ${widget.spec.sourcePaths.join(', ')}',
                            ),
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
      ),
    );
  }

  /// The response panel is anchored to the viewport, independent of stimulus
  /// height, phase labels, or loading. Touch targets never move on appearance.
  Widget trainingActiveView() {
    final fixedPanel = c.timed;
    // 그림 칸 아래 안내 자리는 위 상자와 다른 안내가 나올 수 있는 활동에만 잡아 둔다
    // ('표적이 나온 뒤 반응하세요.'·'기둥이 가득 찼어요.'·규칙 요약과 다른 전체 안내).
    // 나머지는 '안내 보기'가 위 상자의 글과 같아서, 위 상자를 보라 테두리로 강조만 한다
    // (2026-11-30 사용자 요청: 그림 이름 떠올리기·모양 채우기 아래가 비어 그림이 작았다).
    final noticeBelow =
        fixedPanel ||
        widget.spec.kind == PreviewKind.tower ||
        runningRule != widget.spec.instruction;
    final helpShown = !noticeBelow && c.notice.isNotEmpty;
    final revision = c.revision;
    // 모르겠어요 · 건너뛰기 · 안내 보기를 한 줄에(2026-11-30: 두 줄이던 것을 합쳐
    // 그림 칸을 넓힘).
    Widget exits() {
      final enabled = c.stage == PreviewStage.response;
      Widget item(String label, VoidCallback onPressed) => Expanded(
        child: TextButton(
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: AppGap.xs),
          ),
          onPressed: enabled ? onPressed : null,
          child: Text(label, maxLines: 1),
        ),
      );
      return Row(
        children: [
          item('모르겠어요', () => c.dismiss(PreviewResponseStatus.unknown)),
          item('건너뛰기', () => c.dismiss(PreviewResponseStatus.skipped)),
          item('안내 보기', c.help),
        ],
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (p, _) {
        if (!p) leave();
      },
      child: Scaffold(
        appBar: appPageBar(
          context,
          widget.spec.title,
          leading: IconButton(
            onPressed: leave,
            tooltip: '활동 나가기',
            icon: const Icon(Icons.arrow_back),
          ),
        ),
        // 보기 버튼은 맨 아래(결과의 '다음 문제'와 같은 자리), 모르겠어요·건너뛰기는 그 위.
        bottomNavigationBar: fixedPanel
            ? bottomPanel(
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    exits(),
                    ...choiceButtons(expectedRevision: revision),
                  ],
                ),
              )
            : null,
        body: SafeArea(
          child: Padding(
            padding: appPagePadding,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                // 스크롤 없음: 그림(자극)만 남는 공간에 맞춰 줄이고 안내·버튼은 큰 글씨 그대로.
                child: LayoutBuilder(
                  builder: (context, box) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (widget.progress != null)
                        roadmap()
                      else
                        BannerLine(
                          widget.position ?? '인지 활동',
                          icon: Icons.route_outlined,
                        ),
                      const SizedBox(height: 8),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: box.maxHeight * 0.24,
                        ),
                        child: FitBox(
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                            decoration: BoxDecoration(
                              color: AppColors.softer,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: helpShown
                                    ? AppColors.primary
                                    : const Color(0xffe3dbff),
                                width: helpShown ? 2.5 : 1,
                                // 테두리를 바깥에 그려 굵기가 바뀌어도 배치가 그대로.
                                strokeAlign: BorderSide.strokeAlignOutside,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        keepAll(switch (c.stage) {
                                          PreviewStage.learning => '보고 기억하세요',
                                          PreviewStage.gap ||
                                          PreviewStage.delay => '기억해 두세요',
                                          PreviewStage.rest => '잠시 쉬세요',
                                          PreviewStage.fixation => '준비',
                                          PreviewStage.cue => '단서를 보세요',
                                          _ => '생각한 뒤 응답하세요',
                                        }),
                                        key: ValueKey(
                                          'preview_phase_${c.stage.name}',
                                        ),
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleLarge,
                                      ),
                                    ),
                                    ToneChip(
                                      '난이도 ${difficultyName(c.trial.level)}',
                                      tone: Tone.neutral,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  keepAll(runningRule),
                                  style: Theme.of(context).textTheme.bodyLarge,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppGap.m),
                      Expanded(
                        child: Card(
                          semanticContainer: false,
                          child: Padding(
                            padding: const EdgeInsets.all(AppGap.m),
                            child: stimulus(),
                          ),
                        ),
                      ),
                      // 안내('표적이 나온 뒤 반응하세요.' 등) 자리는 늘 잡아 둔다: 안내가
                      // 나타나도 그림 칸이 줄어들지 않는다(2026-11-30 UI 통일).
                      if (noticeBelow) ...[
                        const SizedBox(height: AppGap.s),
                        StableText(
                          c.notice.isEmpty ? null : keepAll(c.notice),
                          maxLines: 2,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: AppColors.ink),
                        ),
                      ],
                      if (!fixedPanel) ...[
                        const SizedBox(height: AppGap.s),
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxHeight: box.maxHeight * 0.42,
                          ),
                          child: FitBox(
                            alignment: Alignment.bottomCenter,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                exits(),
                                if (c.stage == PreviewStage.learning &&
                                    widget.spec.kind ==
                                        PreviewKind.matrixRotation)
                                  FilledButton(
                                    onPressed: c.completePatternLearning,
                                    child: const Text('패턴 기억 완료'),
                                  ),
                                if (c.stage == PreviewStage.response)
                                  ...responses(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 화면 맨 아래 버튼 자리(활동 중 보기 버튼·결과의 다음 버튼이 같은 높이에).
  Widget bottomPanel(Widget child) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(
        AppGap.xl,
        AppGap.s,
        AppGap.xl,
        AppGap.m,
      ),
      child: child,
    ),
  );

  Widget roadmap() => Padding(
    padding: const EdgeInsets.only(bottom: AppGap.xs),
    child: RoadmapLine(
      index: widget.progress!.index,
      total: widget.progress!.total,
    ),
  );

  /// 말랑이 결과 상자 안의 한 줄: 정답, 단순 반응은 반응 속도(2026-11-30 사용자 요청).
  String? feedbackDetail() {
    final o = c.observations.last;
    final t = c.trial;
    if (widget.spec.kind == PreviewKind.simpleReaction) {
      if (o.correct == false && o.responseMs == null && o.earlyResponses > 0) {
        return '원이 나오기 전에 눌렀어요';
      }
      final ms = o.responseMs;
      // ms 단위로(2026-11-30 사용자 요청).
      return ms == null ? null : '반응 속도 ${ms}ms';
    }
    // 단어 자유 회상: 몇 개 중 몇 개를 기억했는지(2026-11-30: 단어 수를 늘려 함께 보여 줌).
    if (o.recalled != null && o.expectedRecall != null) {
      return '${o.expectedRecall}개 중 ${o.recalled}개 기억했어요';
    }
    if (t.answerText != null) return '정답: ${t.answerText}';
    if (t.answer != null && t.go && t.answer! < t.choices.length) {
      return '정답: ${t.choices[t.answer!]}';
    }
    return null;
  }

  Widget feedbackNext() => FilledButton(
    onPressed: () {
      recall.clear();
      if (quickFinish) {
        if (finishing) return;
        finishing = true;
        widget.onFinished!(c.observations);
        return;
      }
      runFromTop(c.next);
    },
    child: Text(
      quickFinish
          ? widget.quickFinishLabel!
          : c.index + 1 == c.trials.length
          ? '활동 결과 보기'
          : '다음 문제',
    ),
  );

  Widget completedNext() => FilledButton(
    onPressed: () {
      if (finishing) return;
      finishing = true;
      widget.onFinished!(c.observations);
    },
    child: Text(widget.training ? '다음 활동' : '다음 유형'),
  );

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
                    padding: const EdgeInsets.all(AppGap.s),
                  ),
                  // 다른 버튼과 같은 글자 크기(테마 버튼 19).
                  child: Text(
                    keepAll(c.trial.choices[i]),
                    textAlign: TextAlign.center,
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
    if (c.trial.selfCheck && widget.training) {
      // 그림 이름 떠올리기: 소리 내어 말한 이름을 적고 확인하면 채점(키보드의
      // 마이크로 말해서 적어도 된다).
      return [
        TextField(
          controller: recall,
          textInputAction: TextInputAction.done,
          onSubmitted: (v) {
            if (v.trim().isNotEmpty) {
              c.answerName(v, expectedRevision: revision);
            }
          },
          decoration: const InputDecoration(
            labelText: '말한 이름',
            hintText: '키보드 마이크로 말해도 돼요',
          ),
        ),
        const SizedBox(height: AppGap.s),
        // 아무것도 적지 않았으면 확인 버튼을 끈다(2026-11-30 사용자 요청: 입력 전에도
        // 버튼이 채워져 있어 눌러야 하는지 헷갈렸다).
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: recall,
          builder: (context, value, _) => FilledButton(
            key: const ValueKey('name_confirm'),
            onPressed: value.text.trim().isEmpty
                ? null
                : () => c.answerName(recall.text, expectedRevision: revision),
            child: const Text('확인'),
          ),
        ),
      ];
    }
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
          // 적은 단어가 없으면 끈다(기억이 안 나면 '모르겠어요').
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: recall,
            builder: (context, value, _) => FilledButton(
              key: const ValueKey('recall_submit'),
              onPressed: value.text.trim().isEmpty
                  ? null
                  : () {
                      c.recall(recall.text);
                      recall.clear();
                    },
              child: const Text('회상 제출'),
            ),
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

  /// 활동 화면 그림 칸: 그림 문제는 그림만 줄이고 질문 글은 본문 크기 그대로.
  /// 나머지 자극(도형·기호·격자)은 칸에 맞춰 통째로 줄인다(글이 아닌 그림이라).
  Widget stimulus() {
    final plain =
        !const {
          PreviewStage.rest,
          PreviewStage.fixation,
          PreviewStage.cue,
          PreviewStage.gap,
          PreviewStage.delay,
        }.contains(c.stage) &&
        !c.isLearning &&
        !c.targetHidden;
    // 그림 문제·모양 채우기·규칙 바꾸기는 칸 높이에 맞춰 배치(글 크기는 그대로).
    final flexible =
        plain &&
        (c.trial.imageAsset != null ||
            const {
              PreviewKind.gridCopy,
              PreviewKind.ruleSwitch,
              PreviewKind.visualSearch,
            }.contains(widget.spec.kind));
    Widget shrunk() => FitBox(
      key: const ValueKey('stimulus_fit'),
      alignment: Alignment.center,
      child: visual(),
    );
    if (!flexible) return shrunk();
    // 칸이 아주 낮으면(작은 폰·큰 글씨) 질문 글이 들어가지 않으니 예전처럼 통째로 줄인다.
    return LayoutBuilder(
      builder: (context, box) {
        final scale = MediaQuery.textScalerOf(context).scale(1);
        // 그림만 있는 칸(그림 이름 떠올리기)은 낮아도 그림을 칸에 맞춰 그린다.
        if (box.maxHeight < 140 * scale &&
            widget.spec.kind != PreviewKind.pictureNaming) {
          return shrunk();
        }
        return trainingVisual(c, fill: true) ?? shrunk();
      },
    );
  }

  Widget visual() {
    final k = widget.spec.kind;
    final t = c.trial;
    if (k == PreviewKind.simpleReaction &&
        const {
          PreviewStage.rest,
          PreviewStage.fixation,
          PreviewStage.response,
        }.contains(c.stage)) {
      return ReactionCircle(lit: c.stage == PreviewStage.response);
    }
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
  const PreviewResultCard(
    this.record, {
    super.key,
    this.friendly = false,
    this.detail,
  });
  final PreviewObservation record;

  /// 두뇌 활동 결과 상자 안 '맞았어요!' 아래 한 줄(정답·반응 속도).
  final String? detail;

  /// 두뇌 활동(어르신용): '맞았어요/아쉬워요'만 크게, 개발용 수치는 숨긴다.
  final bool friendly;

  String get statusText => record.status != PreviewResponseStatus.answered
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
      : '오답 / 누락';

  @override
  Widget build(BuildContext context) =>
      friendly ? _friendly(context) : _detailed(context);

  Widget _friendly(BuildContext context) {
    final right = record.correct == true;
    final (headline, tone) = switch (record.status) {
      PreviewResponseStatus.answered when record.correct == true => (
        '맞았어요!',
        Tone.success,
      ),
      PreviewResponseStatus.answered when record.correct == false => (
        '아쉬워요',
        Tone.warning,
      ),
      PreviewResponseStatus.answered => ('잘하셨어요', Tone.info),
      PreviewResponseStatus.skipped => ('건너뛰었어요', Tone.neutral),
      PreviewResponseStatus.timedOut => ('시간이 지났어요', Tone.neutral),
      _ => ('괜찮아요', Tone.neutral),
    };
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: tone.background,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          MalangMascot(
            size: 72,
            mood: right ? MascotMood.cheer : MascotMood.think,
          ),
          const SizedBox(width: AppGap.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  headline,
                  style: TextStyle(
                    fontSize: AppType.headline,
                    height: AppType.headlineHeight,
                    fontWeight: FontWeight.w800,
                    color: tone.foreground,
                  ),
                ),
                Text(
                  detail ?? statusText,
                  style: Theme.of(context).textTheme.bodyLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                if (record.recalled != null && detail == null)
                  Text('기억한 단어 ${record.recalled}개'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailed(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '시행 ${record.trial} · ${record.condition}',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          Text(statusText),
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
