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
import 'training_catalog.dart';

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
      return QuizPreviewScreen(
        key: ValueKey(key),
        spec: b.activity.spec,
        training: true,
        clock: s.clock,
        suppliedTrials: s.trials,
        position:
            '활동 ${s.index + 1} / ${s.plan.blocks.length} · ${widget.result == null ? '다양한 영역 연습' : '데모 결과 기반 구성'}',
        protocol: const PreviewProtocol(
          learningMs: 3500,
          gapMs: 750,
          delayMs: 1500,
          responseMs: 12000,
          attentionDisplayMs: 2000,
          limitGeneralResponses: false,
        ),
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
    return PageLayout(
      title: '인지 건강 프로그램',
      children: [
        if (s != null)
          ...summary(s)
        else
          FutureBuilder<AdaptiveProgramPlan>(
            future: _plan,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return SectionCard(
                  icon: Icons.error_outline,
                  children: [
                    const Text('프로그램을 준비하지 못했습니다. 연결 상태와 지원 활동을 확인해주세요.'),
                    OutlinedButton(
                      onPressed: () => setState(() {
                        _plan = load();
                      }),
                      child: const Text('다시 불러오기'),
                    ),
                  ],
                );
              }
              if (!snapshot.hasData) {
                return const SectionCard(
                  title: '활동을 준비하고 있어요',
                  children: [Center(child: CircularProgressIndicator())],
                );
              }
              final p = snapshot.data!;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionCard(
                    title: '오늘의 인지 활동',
                    icon: Icons.spa_outlined,
                    tinted: true,
                    children: [
                      Text(
                        '예상 약 ${(p.expectedSeconds / 60).round()}분 · 실제 진행 시간에 맞춰 편하게 풀어보세요.',
                      ),
                      const Text('쉬운 문제부터 시작합니다. 활동별 오답률에 따라 난이도가 자동으로 조절됩니다.'),
                      if (widget.result != null) const Text('데모 결과 · 실제 분석 아님'),
                      Text(
                        p.focusDomains.isEmpty
                            ? '여러 영역을 골고루 연습하도록 구성했습니다.'
                            : '${p.focusDomains.map(domainName).join('·')} 활동을 더 포함하고 다른 영역도 함께 연습합니다.',
                      ),
                      StatusBadge(
                        '${p.blocks.length}개 활동 · 하나의 연속 회차',
                        icon: Icons.route_outlined,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => start(p),
                    child: const Text('시작!'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('돌아가기'),
                  ),
                  ExpansionTile(
                    title: const Text('오늘의 활동 구성'),
                    children: [
                      for (final b in p.blocks)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            '${b.activity.spec.title}${b.phase == ProgramBlockPhase.learning
                                ? ' · 학습'
                                : b.phase == ProgramBlockPhase.recall
                                ? ' · 회상'
                                : ''}',
                          ),
                          subtitle: Text(
                            '${domainName(b.activity.domain)} · ${b.activity.skills.map(skillName).join('·')}',
                          ),
                        ),
                    ],
                  ),
                  ExpansionTile(
                    title: const Text('콘텐츠 출처와 이용 조건'),
                    children: [SelectableText(TrainingCatalog.notice)],
                  ),
                  if (kDebugMode) ...[
                    const Divider(),
                    TextButton(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => const QuizPreviewGallery(),
                        ),
                      ),
                      child: const Text('유형별 화면 테스트'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => const QuizPreviewTour(),
                        ),
                      ),
                      child: Text('전체 ${programActivities.length}유형 연속 테스트'),
                    ),
                  ],
                ],
              );
            },
          ),
      ],
    );
  }

  List<Widget> summary(AdaptiveProgramSession s) => [
    const SectionCard(
      title: '오늘 활동 완료',
      icon: Icons.task_alt,
      tinted: true,
      children: [
        Text('오늘 수행한 활동과 다음 시작 수준을 확인하세요.'),
        Text('활동 수행 기록이며 선별검사 점수와 별개입니다.'),
      ],
    ),
    if (widget.result != null) const StatusBadge('데모 결과 · 실제 분석 아님'),
    for (final kind in s.initialLevels.keys)
      Builder(
        builder: (context) {
          final activity = programActivities.firstWhere((a) => a.kind == kind);
          final records = s.records
              .where((r) => r.kind == kind && !r.observation.practice)
              .toList();
          int count(PreviewResponseStatus status) =>
              records.where((r) => r.observation.status == status).length;
          final answered = records
              .where(
                (r) => r.observation.status == PreviewResponseStatus.answered,
              )
              .toList();
          return ExpansionTile(
            title: Text(activity.spec.title),
            subtitle: Text(
              '시작 수준 ${s.initialLevels[kind]! + 1} → 다음 수준 ${history.level(kind) + 1}',
            ),
            children: [
              Text(
                '응답 ${answered.length} · 정답 ${answered.where((r) => r.success == true).length} · 오답 ${answered.where((r) => r.success == false).length}',
              ),
              Text(
                '모름 ${count(PreviewResponseStatus.unknown)} · 건너뜀 ${count(PreviewResponseStatus.skipped)} · 시간 경과 ${count(PreviewResponseStatus.timedOut)} · 중단 ${count(PreviewResponseStatus.interrupted)}',
              ),
              for (final r in records) PreviewResultCard(r.observation),
            ],
          );
        },
      ),
    for (final m in s.memories.values)
      if (m.actualDelayMs != null)
        Text('학습 후 회상까지 실제 간격: ${(m.actualDelayMs! / 1000).round()}초'),
    const Text('다음 회차에도 여러 활동을 섞고 유형별 자동 난이도를 이어갑니다.'),
    FilledButton(onPressed: newRound, child: const Text('새 회차 시작')),
    TextButton(
      onPressed: () => Navigator.pop(context),
      child: const Text('돌아가기'),
    ),
  ];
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
