import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../app/design.dart';

import '../screening/domain/models.dart';
import '../screening/domain/screening_plan.dart';
import 'adaptive_content.dart';
import 'adaptive_program.dart';
import 'adaptive_session.dart';
import 'preview/quiz_preview_controller.dart';
import 'preview/quiz_preview_screen.dart';
import 'preview/quiz_preview_trials.dart';
import 'program_repository.dart';

class ProgramJourneyScreen extends StatefulWidget {
  const ProgramJourneyScreen({
    super.key,
    this.repository,
    this.result,
    this.clock,
    this.history,
    this.content = const LocalProgramContentRepository(),
    this.policy = const ProgramPolicy(),
  });
  final ProgramRepository? repository;
  final ScreeningResult? result;
  final MonotonicClock? clock;
  final ProgramHistoryRepository? history;
  final ProgramContentRepository content;
  final ProgramPolicy policy;
  @override
  State<ProgramJourneyScreen> createState() => _ProgramJourneyScreenState();
}

class _ProgramJourneyScreenState extends State<ProgramJourneyScreen> {
  Future<AdaptiveProgramPlan>? _plan;
  late ProgramRepository repository;
  late final ProgramHistoryRepository history;
  AdaptiveProgramSession? session;

  /// 회차를 마친 뒤 '오늘 활동 완료' 쪽의 말랑이 설명(서버 LLM, 실패·체험이면 정해진 문장).
  Future<String>? _roundSummary;
  String? _roundSummaryFor;
  @override
  void initState() {
    super.initState();
    history = widget.history ?? MemoryProgramHistoryRepository.shared;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    repository =
        widget.repository ??
        MockProgramRepository(DefaultAssetBundle.of(context));
    _plan ??= load();
  }

  Future<AdaptiveProgramPlan> load() async => AdaptiveProgramPlan.compose(
    await repository.load(),
    widget.result,
    history,
    policy: widget.policy,
    activities: widget.content.supported,
  );
  void changed() {
    if (mounted) setState(() {});
  }

  void start(AdaptiveProgramPlan plan) {
    if (session != null) return;
    session = AdaptiveProgramSession(
      plan,
      history,
      content: widget.content,
      clock: widget.clock,
      policy: widget.policy,
    )..addListener(changed);
    setState(() {});
  }

  /// 시연용: 고른 6유형([showcaseKinds])을 한 문제씩 빠르게. 기록은 새 메모리에만 남겨 평소 회차의
  /// 난이도·유형 순환에 섞지 않는다(매번 가장 쉬운 수준에서 시작).
  void startShowcase() {
    if (session != null) return;
    session = AdaptiveProgramSession(
      AdaptiveProgramPlan.showcasePlan(activities: widget.content.supported),
      MemoryProgramHistoryRepository(),
      content: widget.content,
      clock: widget.clock,
      policy: widget.policy,
    )..addListener(changed);
    setState(() {});
  }

  void newRound() {
    session?.removeListener(changed);
    session?.dispose();
    setState(() {
      session = null;
      _plan = load();
    });
  }

  bool valid(AdaptiveProgramSession s, String key) =>
      mounted &&
      identical(session, s) &&
      !s.completed &&
      key == '${s.id}:${s.index}:${s.attempt}';
  @override
  void dispose() {
    session?.removeListener(changed);
    session?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = session;
    if (s != null && !s.completed) {
      final b = s.block;
      final key = '${s.id}:${s.index}:${s.attempt}';
      final showcase = s.plan.showcase;
      return QuizPreviewScreen(
        key: ValueKey(key),
        spec: b.activity.spec,
        training: true,
        clock: s.clock,
        suppliedTrials: s.trials,
        position: showcase
            ? '시연 ${s.index + 1} / ${s.plan.blocks.length}'
            : '활동 ${s.index + 1} / ${s.plan.blocks.length}${widget.result != null && !widget.result!.hasModelResults ? ' · 데모 결과 기반' : ''}',
        // 몇 번째 활동인지는 글 대신 길 지도로(2026-11-30 사용자 요청).
        progress: (index: s.index, total: s.plan.blocks.length),
        // 시연용은 단어 제시·기다림을 짧게(제품 데모 값, 임상 기준 아님).
        protocol: showcase
            ? const PreviewProtocol(
                learningMs: 2000,
                gapMs: 400,
                delayMs: 800,
                responseMs: 5000,
                attentionDisplayMs: 2000,
                limitGeneralResponses: false,
              )
            : const PreviewProtocol(
                learningMs: 3500,
                gapMs: 750,
                delayMs: 1500,
                responseMs: 12000,
                attentionDisplayMs: 2000,
                limitGeneralResponses: false,
              ),
        quickFinishLabel: showcase
            ? (s.index + 1 == s.plan.blocks.length ? '시연 결과 보기' : '다음 활동')
            : null,
        nextTrial: (i) => s.makeTrial(i),
        onObservation: (r) {
          if (valid(s, key)) s.observe(r);
        },
        onLearningTrialCompleted: (trial) {
          if (valid(s, key)) s.learnedTrial(trial);
        },
        onResponsePresented: () {
          if (valid(s, key)) s.responsePresented();
        },
        onFinished: (_) {
          if (valid(s, key)) s.finishBlock();
        },
        onRestart: () {
          if (valid(s, key)) s.restartBlock();
        },
      );
    }
    return FitPage(
      title: '인지 건강 프로그램',
      body: s != null
          ? FitColumn(
              children: s.plan.showcase ? showcaseSummary(s) : summary(s),
            )
          : FutureBuilder<AdaptiveProgramPlan>(
              future: _plan,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return FitColumn(
                    children: [
                      SectionCard(
                        icon: Icons.error_outline,
                        tone: Tone.alert,
                        children: [
                          Text(keepAll('활동을 불러오지 못했어요.\n인터넷 연결을 확인해 주세요.')),
                          OutlinedButton(
                            onPressed: () => setState(() {
                              _plan = load();
                            }),
                            child: const Text('다시 불러오기'),
                          ),
                        ],
                      ),
                    ],
                  );
                }
                if (!snapshot.hasData) {
                  return const FitColumn(
                    children: [
                      SectionCard(
                        title: '활동을 준비하고 있어요',
                        children: [Center(child: CircularProgressIndicator())],
                      ),
                    ],
                  );
                }
                final p = snapshot.data!;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: FitColumn(
                        children: [
                          HeroPanel(
                            title: '오늘의 두뇌 활동',
                            subtitle:
                                '${p.blocks.length}가지 활동 · 약 ${(p.expectedSeconds / 60).round()}분',
                            mood: MascotMood.cheer,
                          ),
                          SectionCard(
                            title: '오늘의 인지 활동',
                            icon: Icons.spa_outlined,
                            tinted: true,
                            children: [
                              Text(
                                keepAll(
                                  p.focusDomains.isEmpty
                                      ? '여러 영역을 골고루 연습해요.'
                                      : '${p.focusDomains.map(domainName).join('·')} 활동을 더 넣었어요.\n다른 영역도 함께 연습해요.',
                                ),
                              ),
                              Text(
                                keepAll(
                                  '쉬운 문제부터 시작해요.\n잘 풀면 어렵게, 못 풀면 쉽게 바뀌어요.',
                                ),
                              ),
                              // 활동 수·예상 시간은 위 소개 카드에 있다(중복 줄 정리).
                              // 프로그램에서는 '데모' 같은 확신을 주지 않는 말을 쓰지
                              // 않는다(2026-11-30 사용자 요청).
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => start(p),
                      child: const ButtonLabel(
                        '시작!',
                        icon: Icons.play_arrow_rounded,
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: startShowcase,
                      child: const ButtonLabel(
                        '시연용',
                        icon: Icons.slideshow_rounded,
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: TextButton(
                            onPressed: () => _showBlocks(context, p),
                            child: const Text('오늘의 활동 구성'),
                          ),
                        ),
                        Expanded(
                          child: TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('돌아가기'),
                          ),
                        ),
                      ],
                    ),
                    if (kDebugMode)
                      Row(
                        children: [
                          Expanded(
                            child: TextButton(
                              onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) => const QuizPreviewGallery(),
                                ),
                              ),
                              child: const Text('유형별 화면 테스트'),
                            ),
                          ),
                          Expanded(
                            child: TextButton(
                              onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) => const QuizPreviewTour(),
                                ),
                              ),
                              child: Text(
                                '전체 ${programActivities.length}유형 연속 테스트',
                              ),
                            ),
                          ),
                        ],
                      ),
                  ],
                );
              },
            ),
      bottom: s == null
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                FilledButton(
                  onPressed: newRound,
                  child: Text(s.plan.showcase ? '처음으로' : '새 회차 시작'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('돌아가기'),
                ),
              ],
            ),
    );
  }

  /// 오늘의 활동 구성과 콘텐츠 출처: 접는 목록 대신 창으로(본 화면은 스크롤 없음).
  void _showBlocks(
    BuildContext context,
    AdaptiveProgramPlan p,
  ) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('오늘의 활동 구성'),
      content: SizedBox(
        width: 420,
        child: FitColumn(
          spacing: 8,
          children: [
            for (final b in p.blocks)
              Text(
                '· ${b.activity.spec.title}${b.phase == ProgramBlockPhase.learning
                    ? ' · 학습'
                    : b.phase == ProgramBlockPhase.recall
                    ? ' · 회상'
                    : ''} (${domainName(b.activity.domain)})',
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('닫기'),
        ),
      ],
    ),
  );

  /// 오늘 회차 기록(활동마다 이름·영역·푼 수·맞힌 수·난이도). 세션·사용자 ID 는 없다.
  List<Map<String, Object>> roundStats(AdaptiveProgramSession s) => [
    for (final kind in s.initialLevels.keys)
      () {
        final activity = programActivities.firstWhere((a) => a.kind == kind);
        final done = s.records.where(
          (r) =>
              r.kind == kind &&
              !r.observation.practice &&
              r.observation.status == PreviewResponseStatus.answered,
        );
        return <String, Object>{
          'title': activity.spec.title,
          'domain': domainName(activity.domain),
          'answered': done.length,
          'correct': done.where((r) => r.success == true).length,
          'level_from': difficultyName(s.initialLevels[kind]!),
          'level_to': difficultyName(history.level(kind)),
        };
      }(),
  ];

  /// 서버에 보낼 수 없을 때(체험 모드·실패) 쓰는 정해진 두 문장(서버 template 과 같은 꼴).
  static String localSummary(List<Map<String, Object>> stats) {
    final answered = stats.fold<int>(0, (a, m) => a + (m['answered'] as int));
    final correct = stats.fold<int>(0, (a, m) => a + (m['correct'] as int));
    const order = {'하': 0, '중': 1, '상': 2};
    final up = [
      for (final m in stats)
        if (order[m['level_to']]! > order[m['level_from']]!) m['title'],
    ];
    final first = answered > 0
        ? '오늘 ${stats.length}가지 활동에서 $answered문제 중 $correct문제를 맞혔어요.'
        : '오늘 ${stats.length}가지 활동을 끝까지 해 보셨어요.';
    final second = up.isNotEmpty
        ? '${up.first}의 난이도가 한 단계 올랐어요.'
        : '다음에도 오늘처럼 꾸준히 이어가요.';
    return '$first\n$second';
  }

  Future<String> _summaryFor(AdaptiveProgramSession s) async {
    final stats = roundStats(s);
    final writer = repository is ProgramSummaryWriter
        ? repository as ProgramSummaryWriter
        : null;
    if (writer == null || stats.isEmpty) return localSummary(stats);
    return await writer.summarizeRound(stats) ?? localSummary(stats);
  }

  // '수준 1 → 1' 같은 화살표 목록 대신 말랑이가 오늘 결과를 짧게 설명한다
  // (2026-11-30 사용자 요청: 이 쪽에서만 LLM 사용).
  List<Widget> summary(AdaptiveProgramSession s) {
    if (_roundSummaryFor != s.id) {
      _roundSummaryFor = s.id;
      _roundSummary = _summaryFor(s);
    }
    return [
      const HeroPanel(
        title: '오늘 활동 완료!',
        subtitle: '잘하셨어요.\n다음엔 오늘 난이도에 맞춰 이어가요.',
        mood: MascotMood.cheer,
      ),
      SectionCard(
        title: '말랑이의 한마디',
        icon: Icons.chat_bubble_outline_rounded,
        children: [
          FutureBuilder<String>(
            future: _roundSummary,
            builder: (context, snapshot) => StableText(
              snapshot.data ??
                  (snapshot.hasError
                      ? localSummary(roundStats(s))
                      : '말랑이가 오늘 활동을 정리하고 있어요…'),
              key: const ValueKey('round_summary'),
              // 설명이 도착해도 상자 높이가 바뀌지 않게 일곱 줄 자리를 잡아 둔다
              // (서버가 두 문장 100자 이하로 맞춘다: 360dp 폭에서 6줄).
              maxLines: 7,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ),
          const InfoNote(
            '활동 기록이에요.\n선별검사 점수와는 별개예요.',
            icon: Icons.info_outline_rounded,
          ),
        ],
      ),
    ];
  }

  List<Widget> showcaseSummary(AdaptiveProgramSession s) {
    final kinds = s.plan.blocks.map((b) => b.activity.kind).toSet();
    final domains = s.plan.blocks.map((b) => b.activity.domain).toSet();
    final answered = s.records.where(
      (r) =>
          !r.observation.practice &&
          r.observation.status == PreviewResponseStatus.answered,
    );
    return [
      HeroPanel(
        title: '시연 완료!',
        subtitle: '${kinds.length}가지 활동을 한 문제씩 해 봤어요.',
        mood: MascotMood.cheer,
      ),
      SectionCard(
        title: '시연 기록',
        icon: Icons.task_alt,
        children: [
          Text(
            keepAll(
              '${domains.length}개 영역: ${domains.map(domainName).join(', ')}',
            ),
          ),
          StatusBadge(
            '맞힘 ${answered.where((r) => r.success == true).length} · 틀림 ${answered.where((r) => r.success == false).length}',
            icon: Icons.task_alt_rounded,
            tone: Tone.success,
          ),
          Text(keepAll('시연 기록은 난이도에 반영하지 않아요.\n선별검사 점수와도 별개예요.')),
        ],
      ),
    ];
  }
}

String domainName(String id) =>
    const {
      'visuospatial': '시공간',
      'executive_function': '계획·집행',
      'language': '언어',
      'semantic_memory': '의미기억',
      'episodic_memory': '일화기억',
      'processing_speed': '처리속도',
      'attention': '주의',
    }[id] ??
    id;

String skillName(String id) =>
    const {
      'rotation': '도형 회전',
      'spatial_memory': '공간 기억',
      'sequence_memory': '순서 기억',
      'planning': '계획',
      'inhibition': '반응 조절',
      'rule_switching': '규칙 전환',
      'interference_control': '집중',
      'semantic_relation': '의미 관계',
      'word_recognition': '단어 찾기',
      'semantic_retrieval': '지식 찾기',
      'delayed_recall': '기억 떠올리기',
      'associative_memory': '짝 기억',
      'recognition': '단어 기억',
      'semantic_association': '연관 단어',
      'response_initiation': '반응',
      'response_selection': '반응 선택',
      'symbol_matching': '기호 대응',
      'sustained_attention': '주의 유지',
      'target_detection': '표적 찾기',
      'spatial_attention': '공간 주의',
      'lexical_retrieval': '이름 떠올리기',
      'word_picture_matching': '그림과 말 연결',
      'sentence_comprehension': '문장 이해',
      'categorization': '분류',
      'story_memory': '이야기 기억',
      'construction': '모양 구성',
      'spatial_planning': '공간 계획',
      'visual_search': '모양 찾기',
    }[id] ??
    id;
