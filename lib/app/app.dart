import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../features/programs/program_repository.dart';
import '../features/programs/program_journey_screen.dart';
import '../features/programs/preview/quiz_preview_screen.dart';

import '../features/screening/data/mock_screening_module.dart';
import '../features/screening/data/placeholder_screening_module.dart';
import '../features/screening/domain/models.dart';
import '../features/screening/domain/analysis_failure.dart';
import '../features/screening/domain/screening_module.dart';
import '../features/screening/presentation/screening_controller.dart';
import '../features/screening/domain/screening_plan.dart';
import '../features/screening/data/cdt_png_exporter.dart';
import '../features/screening/presentation/cdt_input_view.dart';
import '../features/screening/presentation/audio_capture_controller.dart';
import '../features/screening/presentation/audio_input_view.dart';
import '../features/screening/presentation/model_result_view.dart';
import '../features/screening/data/platform_audio.dart';
import 'copy.dart';
import 'app_session.dart';
import 'design.dart';
export 'design.dart' show PageLayout;
import 'app_config.dart';
import '../core/api_client.dart';
import '../features/screening/data/api_screening_module.dart';

class MallangApp extends StatefulWidget {
  const MallangApp({
    super.key,
    this.moduleFactory,
    this.assets,
    this.cdtExporter = const PngCdtExporter(),
    this.audioFactory = createPlatformAudioController,
    this.config = const AppConfig(),
    this.apiClient,
    this.programRepository,
  });
  final CdtExporter cdtExporter;
  final AudioControllerFactory audioFactory;
  final ScreeningModule Function(MockScenario)? moduleFactory;
  final AssetBundle? assets;
  final AppConfig config;
  final ApiClient? apiClient;
  final ProgramRepository? programRepository;
  @override
  State<MallangApp> createState() => _MallangAppState();
}

class _MallangAppState extends State<MallangApp> {
  final _session = AppSession();
  late final ApiClient? _client;
  late final ProgramRepository _programs;
  @override
  void initState() {
    super.initState();
    _client = widget.config.usesHttp
        ? widget.apiClient ?? ApiClient(widget.config.apiBaseUrl)
        : null;
    _programs =
        widget.programRepository ??
        (_client == null
            ? MockProgramRepository(widget.assets ?? rootBundle)
            : ApiProgramRepository(_client));
  }

  @override
  void dispose() {
    _session.dispose();
    if (widget.apiClient == null) _client?.dio.close(force: true);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: '말랑뇌 만들기',
    builder: (context, child) => AppSessionScope(
      session: _session,
      child: DefaultAssetBundle(
        bundle: widget.assets ?? rootBundle,
        child: child!,
      ),
    ),
    theme: buildAppTheme(),
    home: HomeScreen(
      moduleFactory: widget.moduleFactory,
      cdtExporter: widget.cdtExporter,
      audioFactory: widget.audioFactory,
      config: widget.config,
      apiClient: _client,
      programRepository: _programs,
    ),
  );
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.moduleFactory,
    required this.cdtExporter,
    this.audioFactory = createPlatformAudioController,
    this.config = const AppConfig(),
    this.apiClient,
    this.programRepository,
  });
  final AudioControllerFactory audioFactory;
  final CdtExporter cdtExporter;
  final ScreeningModule Function(MockScenario)? moduleFactory;
  final AppConfig config;
  final ApiClient? apiClient;
  final ProgramRepository? programRepository;
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _opening = false;
  Future<void> _open(Widget page) async {
    if (_opening) return;
    setState(() => _opening = true);
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) setState(() => _opening = false);
  }

  InstructionScreen _instructions() => InstructionScreen(
    moduleFactory: widget.moduleFactory,
    cdtExporter: widget.cdtExporter,
    audioFactory: widget.audioFactory,
    config: widget.config,
    apiClient: widget.apiClient,
    programRepository: widget.programRepository,
  );

  @override
  Widget build(BuildContext context) {
    final session = AppSessionScope.maybeOf(context);
    final result = session?.latestResult;
    return PageLayout(
      title: '말랑뇌 만들기',
      children: [
        SectionCard(
          icon: Icons.spa_outlined,
          tinted: true,
          children: [
            Text(
              '차근차근, 마음 편하게',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const Text('오늘의 검사부터 다양한 인지 활동까지, 안내에 따라 함께해요.'),
            const Text('실제 시계 그림·음성 입력 · 분석은 데모 Mock'),
          ],
        ),
        SectionCard(
          title: '오늘의 검사 안내',
          children: [
            const Text('검사 → 결과와 설명 → 인지 건강 프로그램'),
            const Text(serviceNotice),
            Text(
              widget.config.usesHttp
                  ? 'HTTP 연결 · 서버에 연결된 실제 모델이 있으면 그 검사는 실제 분석'
                  : '로컬 Mock · 서버 전송 없음',
            ),
          ],
        ),
        FilledButton(
          onPressed: _opening ? null : () => _open(_instructions()),
          child: const Text('검사 시작'),
        ),
        OutlinedButton(
          onPressed: _opening
              ? null
              : () => _open(
                  result == null
                      ? _instructions()
                      : ProgramJourneyScreen(
                          repository: widget.programRepository,
                          result: result,
                          history: session!.history,
                        ),
                ),
          child: const Text('인지 건강 프로그램'),
        ),
        StatusBadge(
          result == null
              ? '프로그램은 검사를 마친 뒤 시작할 수 있습니다.'
              : '최근 완료한 데모 결과와 활동 수준을 이어갑니다.',
          icon: result == null ? Icons.lock_outline : Icons.history,
        ),
        if (result != null) const StatusBadge(demoBanner),
        Text(
          '최근 결과와 활동 수준은 앱 실행 중에만 유지됩니다. 앱을 종료하면 초기화됩니다.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (kDebugMode)
          TextButton.icon(
            onPressed: _opening
                ? null
                : () => _open(const QuizPreviewGallery()),
            icon: const Icon(Icons.science_outlined),
            label: const Text('퀴즈 GUI 미리보기 (개발용)'),
          ),
      ],
    );
  }
}

class InstructionScreen extends StatefulWidget {
  const InstructionScreen({
    super.key,
    this.moduleFactory,
    required this.cdtExporter,
    this.audioFactory = createPlatformAudioController,
    this.config = const AppConfig(),
    this.apiClient,
    this.programRepository,
  });
  final CdtExporter cdtExporter;
  final AudioControllerFactory audioFactory;
  final ScreeningModule Function(MockScenario)? moduleFactory;
  final AppConfig config;
  final ApiClient? apiClient;
  final ProgramRepository? programRepository;
  @override
  State<InstructionScreen> createState() => _InstructionScreenState();
}

class _InstructionScreenState extends State<InstructionScreen> {
  ScreeningPlan get plan =>
      widget.moduleFactory == null ? fiveTaskRuntimePlan : defaultScreeningPlan;
  bool _opening = false;
  bool _uploadAllowed = false;
  Future<void> _start() async {
    if (_opening || (widget.config.usesHttp && !_uploadAllowed)) return;
    setState(() => _opening = true);
    final module =
        widget.moduleFactory?.call(MockScenario.completed) ??
        (widget.config.usesHttp
            ? ApiScreeningModule(
                widget.apiClient!,
                uploadAllowed: _uploadAllowed,
                scenario: MockScenario.completed.name,
              )
            : MockScreeningModule(scenario: MockScenario.completed));
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ScreeningFlow(
          module: widget.moduleFactory == null
              ? PlaceholderScreeningModule(module)
              : module,
          plan: plan,
          cdtExporter: widget.cdtExporter,
          audioFactory: widget.audioFactory,
          programRepository: widget.programRepository,
        ),
      ),
    );
    if (mounted) setState(() => _opening = false);
  }

  @override
  Widget build(BuildContext context) => PageLayout(
    title: '선별검사 안내',
    children: [
      SectionCard(
        title: '이 순서로 진행해요',
        icon: Icons.route_outlined,
        children: [
          Text('${plan.taskCount}개 검사 · ${plan.steps.length}개 진행 단계'),
          for (var i = 0; i < plan.steps.length; i++)
            StatusBadge(
              '${i + 1}. ${plan.steps[i].phase == ScreeningPhase.learning ? '단어 학습' : taskNames[plan.steps[i].taskType]} · ${screeningCapabilities.firstWhere((c) => c.taskType == plan.steps[i].taskType).inputReady ? '실제 입력' : '준비 단계 · 미평가'}',
              icon: Icons.circle_outlined,
            ),
        ],
      ),
      SectionCard(
        title: '시작하기 전에',
        tinted: true,
        children: [
          const Text(
            '조용하고 편안한 곳에서 안내를 읽어주세요. 시계 그림과 음성을 직접 수집합니다. 녹음 정지 후 확인·제출해주세요. 마이크 권한이 필요합니다.',
          ),
          const Text(serviceNotice),
        ],
      ),
      Text(
        widget.config.usesHttp
            ? '그림·획 데이터와 두 음성 파일을 개발 서버로 전송합니다. 서버에 실제 모델이 연결된 검사는 그 입력을 분석합니다(음성 내용 전사 없음). 본인의 개발용 입력으로 확인해주세요.'
            : '서버 전송 없이 고정된 예시로 분석합니다.',
      ),
      if (widget.config.usesHttp)
        CheckboxListTile(
          value: _uploadAllowed,
          onChanged: _opening
              ? null
              : (value) => setState(() => _uploadAllowed = value ?? false),
          title: const Text('그림·음성의 개발 서버 전송에 동의합니다.'),
          subtitle: const Text(
            '현재 검사 화면에서 진행하는 세션에 적용합니다. 실제 분석이 켜진 검사의 원본만 분석을 위해 세션 메모리에 두고, 세션 종료·만료 시 지웁니다.',
          ),
        ),
      const Text('Demo protocol · 녹음 시간은 개발용 설정이며 임상 검사 시간·채점 기준은 미확정입니다.'),
      if (widget.config.usesHttp)
        const Text(
          '서버가 LLM 가이드라인(OpenAI 또는 AWS Bedrock의 Claude)을 사용하면 검사별 상태와 시계 그리기 참고 점수 같은 요약 결과만 전달합니다. 그림·음성·이름은 LLM으로 보내지 않습니다.',
        ),
      if (plan.allowPlaceholderSteps)
        const StatusBadge(
          '단어 학습·선 잇기·회상은 준비 화면이며 실제 입력을 수집하지 않습니다. 해당 결과는 미평가입니다.',
        ),
      FilledButton(
        onPressed: _opening || (widget.config.usesHttp && !_uploadAllowed)
            ? null
            : _start,
        child: const Text('데모 검사 시작'),
      ),
    ],
  );
}

class ScreeningFlow extends StatefulWidget {
  const ScreeningFlow({
    super.key,
    required this.module,
    this.plan = defaultScreeningPlan,
    this.cdtExporter = const PngCdtExporter(),
    this.audioFactory = createPlatformAudioController,
    this.programRepository,
  });
  final CdtExporter cdtExporter;
  final AudioControllerFactory audioFactory;
  final ScreeningModule module;
  final ScreeningPlan plan;
  final ProgramRepository? programRepository;
  @override
  State<ScreeningFlow> createState() => _ScreeningFlowState();
}

class _ScreeningFlowState extends State<ScreeningFlow>
    with WidgetsBindingObserver {
  late final ScreeningController controller;
  AppSession? _session;
  bool _asking = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    controller = ScreeningController(
      widget.module,
      plan: widget.plan,
      cdtExporter: widget.cdtExporter,
      audioFactory: widget.audioFactory,
    )..addListener(_rememberResult);
    controller.start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _session = AppSessionScope.maybeOf(context);
  }

  void _rememberResult() {
    final result = controller.result;
    if (controller.stage == SessionStage.result && result != null) {
      _session?.rememberResult(result);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    controller.handleLifecycle(state);
  }

  Future<void> _leave() async {
    if (_asking) return;
    _asking = true;
    final active =
        controller.stage == SessionStage.collecting ||
        controller.stage == SessionStage.processing;
    final leave =
        !active ||
        await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('검사를 중단할까요?'),
                content: const Text('현재 세션을 종료합니다. 다시 시작하면 새 세션으로 진행합니다.'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('계속 검사'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('검사 중단'),
                  ),
                ],
              ),
            ) ==
            true;
    _asking = false;
    if (leave && mounted) {
      controller.interrupt();
      Navigator.of(context).pop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    controller.removeListener(_rememberResult);
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _leave();
    },
    child: ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final task = controller.currentTask;
        final stepId = controller.currentStep?.stepId;
        final attemptId = controller.currentAttempt?.id;
        final result = controller.result;
        return PageLayout(
          title: controller.stage == SessionStage.result
              ? '검사 결과'
              : task == null
              ? '검사 세션'
              : taskNames[task]!,
          leading: IconButton(
            onPressed: _leave,
            icon: const Icon(Icons.arrow_back),
            tooltip: '검사 나가기',
          ),
          children: [
            StatusBadge(
              controller.stage == SessionStage.result &&
                      (result?.hasModelResults ?? false)
                  ? modelBanner
                  : demoBanner,
            ),
            if (task != null) ...[
              StepProgress(
                position: controller.taskPosition,
                total: controller.stepCount,
              ),
              if (task == ScreeningTaskType.clockDrawing)
                CdtInputView(
                  key: ValueKey(controller.currentAttempt!.id),
                  drawing: controller.cdt!,
                  exporting: controller.isExportingCdt,
                  exportFailed: controller.cdtExportFailed,
                  onSubmit: () => controller.submitCdt(attemptId!),
                  onRestart: () => controller.restartCdt(attemptId!),
                )
              else if (task == ScreeningTaskType.pictureDescription ||
                  task == ScreeningTaskType.semanticFluency)
                AudioInputView(
                  key: ValueKey(attemptId),
                  controller: controller.audio!,
                  onSubmit: () => controller.submitAudio(attemptId!),
                  onRestart: () => controller.restartAudio(attemptId!),
                )
              else
                PlaceholderScreeningInput(
                  task: task,
                  phase: controller.currentStep?.phase,
                  onComplete: () =>
                      controller.completeDemo(task, expectedStepId: stepId),
                ),
              TextButton.icon(
                onPressed: controller.canSkipCurrent && stepId != null
                    ? () => controller.skipCurrent(stepId)
                    : null,
                icon: const Icon(Icons.skip_next),
                label: Text(
                  controller.currentStep?.phase == ScreeningPhase.learning
                      ? '이 검사 건너뛰기 (학습·회상 모두)'
                      : '이 검사 건너뛰기',
                ),
              ),
              OutlinedButton(onPressed: _leave, child: const Text('검사 중단')),
            ],
            if (controller.stage == SessionStage.processing) ...[
              SectionCard(
                title: widget.module is ApiScreeningModule
                    ? '분석 중…'
                    : '데모 분석 대기 중…',
                icon: Icons.hourglass_top,
                children: [
                  const Center(child: CircularProgressIndicator()),
                  Text(
                    widget.module is ApiScreeningModule
                        ? '서버에서 결과를 받고 있습니다. 실제 모델이 연결된 검사는 수집한 그림·음성을 분석합니다(음성 내용은 전사하지 않음).'
                        : '고정된 예시 결과를 불러옵니다. 실제 수집한 그림·음성을 모델로 분석하거나 전사하지 않습니다.',
                  ),
                ],
              ),
              OutlinedButton(onPressed: _leave, child: const Text('분석 취소')),
            ],
            if (controller.cdtCapture != null &&
                controller.stage != SessionStage.result) ...[
              const Text('그림 수집 완료 · 데모 분석'),
              NavigationButton(
                label: '수집한 그림 확인',
                page: CdtPreviewScreen(capture: controller.cdtCapture!),
                secondary: true,
              ),
            ],
            if (controller.stage == SessionStage.error) ...[
              SectionCard(
                title:
                    analysisFailureTitles[controller.analysisFailure ??
                        AnalysisFailure.unknown]!,
                icon: Icons.error_outline,
                children: [
                  Text(
                    analysisFailureMessages[controller.analysisFailure ??
                        AnalysisFailure.unknown]!,
                  ),
                ],
              ),
              if (controller.canRetryAnalysis) ...[
                FilledButton(
                  onPressed: controller.retry,
                  child: const Text('분석 재시도'),
                ),
                TextButton(
                  onPressed: controller.start,
                  child: const Text('새 검사 시작'),
                ),
              ] else
                FilledButton(
                  onPressed: controller.canStartPlan ? controller.start : null,
                  child: const Text('새 검사 시작'),
                ),
            ],
            if (controller.stage == SessionStage.cancelled) ...[
              const StatusBadge(
                '검사가 중단되었습니다. 배경 전환 시 진행 중인 데모 세션을 종료합니다.',
                icon: Icons.pause_circle_outline,
              ),
              FilledButton(
                onPressed: controller.start,
                child: const Text('새 검사 시작'),
              ),
            ],
            if (result != null && controller.stage == SessionStage.result) ...[
              SectionCard(
                title: result.status == JobStatus.partial
                    ? '일부 결과만 제공됩니다'
                    : result.hasModelResults
                    ? '검사 결과 안내'
                    : '데모 결과 안내',
                icon: Icons.assignment_outlined,
                tinted: true,
                children: [
                  Text(
                    result.hasModelResults
                        ? '“모델 분석 완료” 검사는 서버의 연구용 모델이 실제 입력을 분석한 선별 참고 점수입니다. 진단이 아니며, 나머지 항목은 데모 결과입니다.'
                        : '점수·신뢰도 정보 없음. 개인의 인지 상태를 평가한 결과가 아닙니다.',
                  ),
                ],
              ),
              SectionCard(
                title: '검사별 상태',
                children: [
                  for (final taskResult in result.tasks) ...[
                    StatusBadge(
                      '${taskNames[taskResult.type]} · ${taskResultText(taskResult)}',
                      icon: taskResult.status == TaskStatus.succeeded
                          ? Icons.check_circle_outline
                          : Icons.info_outline,
                    ),
                    if (taskResult.isModelResult)
                      ModelTaskDetail(result: taskResult),
                  ],
                ],
              ),
              SectionCard(
                title: '영역별 결과',
                children: [
                  for (final domain in result.domains)
                    StatusBadge(
                      '${domainNames[domain.id]} · ${domainStatusText(domain)}',
                      icon: domain.status == DomainStatus.evaluated
                          ? Icons.assignment_outlined
                          : Icons.remove_circle_outline,
                    ),
                ],
              ),
              if (result.status == JobStatus.partial)
                OutlinedButton(
                  onPressed: controller.retry,
                  child: const Text('부분 결과 다시 확인'),
                ),
              GuidelineContent(
                result: result,
                loading: controller.guidelineLoading,
                refreshFailed: controller.guidelineRefreshFailed,
                onRetry: controller.canRetryGuideline
                    ? controller.retryGuideline
                    : null,
              ),
              NavigationButton(
                label: '인지 건강 프로그램 시작!',
                page: ProgramJourneyScreen(
                  result: result,
                  repository: widget.programRepository,
                  history: _session?.history,
                ),
              ),
              if (controller.cdtCapture != null)
                NavigationButton(
                  label: '수집한 그림 확인',
                  page: CdtPreviewScreen(capture: controller.cdtCapture!),
                  secondary: true,
                ),
              OutlinedButton(
                onPressed: controller.start,
                child: const Text('새 검사 시작'),
              ),
              TextButton(
                onPressed: () {
                  controller.interrupt();
                  Navigator.of(context).popUntil((r) => r.isFirst);
                },
                child: const Text('홈으로'),
              ),
            ],
          ],
        );
      },
    ),
  );
}

class PlaceholderScreeningInput extends StatelessWidget {
  const PlaceholderScreeningInput({
    super.key,
    required this.task,
    required this.phase,
    required this.onComplete,
  });
  final ScreeningTaskType task;
  final ScreeningPhase? phase;
  final VoidCallback onComplete;

  @override
  Widget build(BuildContext context) => SectionCard(
    title: '준비 단계',
    icon: Icons.construction_outlined,
    children: [
      const StatusBadge('미평가 · 실제 입력 없음'),
      Text(taskInstructions[task] ?? '이 단계는 입력 protocol을 준비 중입니다.'),
      const SizedBox(height: 12),
      Text(
        phase == ScreeningPhase.learning
            ? '단어 학습 단계입니다. 실제 단어 입력·채점은 아직 연결하지 않습니다.'
            : '이 화면은 5개 검사 흐름을 확인하기 위한 placeholder입니다. 실제 임상 입력·분석 결과가 아닙니다.',
      ),
      const SizedBox(height: 12),
      FilledButton(
        onPressed: onComplete,
        child: Text(
          phase == ScreeningPhase.learning ? '학습 단계 확인' : 'placeholder 단계 완료',
        ),
      ),
    ],
  );
}

class GuidelineContent extends StatelessWidget {
  const GuidelineContent({
    super.key,
    required this.result,
    this.loading = false,
    this.refreshFailed = false,
    this.onRetry,
  });
  final ScreeningResult result;
  final bool loading, refreshFailed;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) {
    final guideline = result.guideline;
    final errorCode = result.guidelineErrorCode == null
        ? null
        : guidelineFailureMessages.containsKey(result.guidelineErrorCode)
        ? result.guidelineErrorCode
        : 'LLM_UNKNOWN_ERROR';
    return SectionCard(
      title: '가이드라인',
      icon: Icons.chat_bubble_outline,
      children: [
        if (result.guidelineStatus == 'pending' && !refreshFailed)
          const Text('가이드라인을 생성하고 있습니다…'),
        if (result.guidelineStatus == 'failed' || refreshFailed)
          const Text('예시 가이드라인을 불러오지 못했습니다. 검사별 상태와 영역별 결과는 유지됩니다.'),
        if (result.guidelineErrorCode == 'LLM_NOT_CONFIGURED')
          const Text('서버의 LLM 설정(OpenAI 키 또는 AWS Bedrock 권한)과 모델이 필요합니다.'),
        if (result.guidelineErrorCode != null &&
            result.guidelineErrorCode != 'LLM_NOT_CONFIGURED')
          const Text('LLM 연결 또는 응답 검증에 실패했습니다. 검사 분석 실패와는 별개입니다.'),
        if (errorCode != null) ...[
          if (errorCode != 'LLM_NOT_CONFIGURED')
            Text(
              guidelineFailureMessages[errorCode] ?? '가이드라인 오류를 구분하지 못했습니다.',
            ),
          Text('오류 코드: $errorCode'),
        ],
        if (onRetry != null)
          OutlinedButton(
            onPressed: loading ? null : onRetry,
            child: Text(loading ? '가이드라인 생성 중…' : '가이드라인만 재시도'),
          ),
        if (result.guidelineStatus == 'succeeded' && guideline != null) ...[
          Text(guidelineSourceLabel(guideline)),
          Text(guideline['overall_summary'] as String),
          for (final item in guideline['domain_guidance'] as List)
            Text('${domainNames[item['domain_id']]} · ${item['text']}'),
          for (final item in guideline['task_notes'] as List? ?? [])
            if (item is Map &&
                item['task_type'] is String &&
                item['text'] is String)
              Text(
                '${taskNames[ScreeningTaskType.parse(item['task_type'])]} · ${item['text']}',
              ),
          for (final item in guideline['limitations'] as List)
            Text(item as String),
          for (final item in guideline['next_steps'] as List)
            Text(item as String),
        ],
        const Text(serviceNotice),
      ],
    );
  }
}

String guidelineSourceLabel(Map<String, dynamic> guideline) {
  if (guideline['provenance'] == 'local') return '앱 안내 · LLM 생성 아님';
  if (guideline['provenance'] != 'llm') return '고정 데모 가이드라인 · LLM 생성 아님';
  final provider = guideline['provider'] == 'bedrock'
      ? 'Claude(AWS Bedrock)'
      : 'OpenAI';
  final input = guideline['input_analysis_mode'] == 'mixed'
      ? '입력은 실제 모델 결과 포함'
      : '입력은 Mock 데모 결과';
  return '$provider 생성 가이드라인 · $input';
}

class NavigationButton extends StatefulWidget {
  const NavigationButton({
    super.key,
    required this.label,
    required this.page,
    this.secondary = false,
  });
  final String label;
  final Widget page;
  final bool secondary;
  @override
  State<NavigationButton> createState() => _NavigationButtonState();
}

class _NavigationButtonState extends State<NavigationButton> {
  bool _opening = false;
  Future<void> _open() async {
    if (_opening) return;
    setState(() => _opening = true);
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => widget.page));
    if (mounted) setState(() => _opening = false);
  }

  @override
  Widget build(BuildContext context) => widget.secondary
      ? OutlinedButton(
          onPressed: _opening ? null : _open,
          child: Text(widget.label),
        )
      : FilledButton(
          onPressed: _opening ? null : _open,
          child: Text(widget.label),
        );
}
