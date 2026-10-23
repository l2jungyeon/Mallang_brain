import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../features/programs/program_repository.dart';
import '../features/programs/program_journey_screen.dart';
import '../features/programs/preview/quiz_preview_screen.dart';

import '../features/screening/data/mock_screening_module.dart';
import '../features/screening/data/placeholder_screening_module.dart';
import '../features/screening/domain/models.dart';
import '../features/screening/domain/screening_module.dart';
import '../features/screening/presentation/screening_controller.dart';
import '../features/screening/domain/screening_plan.dart';
import '../features/screening/data/cdt_png_exporter.dart';
import '../features/screening/presentation/cdt_input_view.dart';
import '../features/screening/presentation/audio_capture_controller.dart';
import '../features/screening/presentation/audio_input_view.dart';
import '../features/screening/data/platform_audio.dart';
import 'copy.dart';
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
    if (widget.apiClient == null) _client?.dio.close(force: true);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: '말랑뇌 만들기',
    builder: (context, child) =>
        DefaultAssetBundle(bundle: widget.assets ?? rootBundle, child: child!),
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff426b57)),
      textTheme: const TextTheme(bodyMedium: TextStyle(fontSize: 18)),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(minimumSize: const Size(48, 56)),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 56),
          padding: const EdgeInsets.all(16),
        ),
      ),
    ),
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

  @override
  Widget build(BuildContext context) => PageLayout(
    title: '말랑뇌 만들기',
    children: [
      const Icon(Icons.spa_outlined, size: 72),
      const Text(
        '차근차근, 마음 편하게',
        style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
      ),
      const Text('실제 시계 그림·음성 입력 · 분석은 데모 Mock'),
      Text(
        widget.config.usesHttp
            ? 'HTTP 연결 · 서버의 고정 데모 결과 사용'
            : '로컬 Mock · 서버 전송 없음',
      ),
      const Text(serviceNotice),
      const Text('세션은 메모리에만 유지됩니다. 앱을 종료하면 복원되지 않습니다.'),
      FilledButton(
        onPressed: _opening
            ? null
            : () => _open(
                InstructionScreen(
                  moduleFactory: widget.moduleFactory,
                  cdtExporter: widget.cdtExporter,
                  audioFactory: widget.audioFactory,
                  config: widget.config,
                  apiClient: widget.apiClient,
                  programRepository: widget.programRepository,
                ),
              ),
        child: const Text('검사 시작'),
      ),
      OutlinedButton(
        onPressed: _opening
            ? null
            : () => _open(
                ProgramJourneyScreen(repository: widget.programRepository),
              ),
        child: const Text('인지 건강 프로그램'),
      ),
      if (kDebugMode)
        TextButton.icon(
          onPressed: _opening ? null : () => _open(const QuizPreviewGallery()),
          icon: const Icon(Icons.science_outlined),
          label: const Text('퀴즈 GUI 미리보기 (개발용)'),
        ),
    ],
  );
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
          plan: widget.moduleFactory == null
              ? fiveTaskRuntimePlan
              : defaultScreeningPlan,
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
      const Text(
        '단어 학습 → 시계 그리기 → 그림 설명 → 의미 유창성 → 선 잇기 → 지연 회상',
        style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
      ),
      const Text(
        '조용하고 편안한 곳에서 안내를 읽어주세요. 시계 그림과 음성을 직접 수집합니다. 녹음 정지 후 확인·제출해주세요. 마이크 권한이 필요합니다.',
      ),
      Text(
        widget.config.usesHttp
            ? '그림·획 데이터와 두 음성 파일을 개발 서버로 전송해 형식을 확인합니다. 실제 모델 분석은 하지 않습니다. 본인의 개발용 입력으로 확인해주세요.'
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
            '현재 검사 화면에서 진행하는 세션에 적용합니다. 서버는 검증 후 원본을 보관하지 않습니다.',
          ),
        ),
      const Text('Demo protocol · 녹음 시간은 개발용 설정이며 임상 검사 시간·채점 기준은 미확정입니다.'),
      if (widget.config.usesHttp)
        const Text(
          '서버가 OpenAI 가이드라인을 사용하면 고정 Mock 검사·영역 상태만 전달합니다. 그림·음성·이름은 OpenAI로 보내지 않습니다.',
        ),
      const Text(
        '5개 검사 · 6개 진행 단계입니다. 단어 학습·선 잇기·회상은 준비 화면이며 실제 입력을 수집하지 않습니다. 해당 결과는 미평가입니다.',
      ),
      const Text(serviceNotice),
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
    )..start();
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
          title: task == null ? '검사 세션' : taskNames[task]!,
          leading: IconButton(
            onPressed: _leave,
            icon: const Icon(Icons.arrow_back),
            tooltip: '검사 나가기',
          ),
          children: [
            const Text(
              demoBanner,
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            if (task != null) ...[
              Text(
                '${controller.taskPosition} / ${controller.stepCount} · Demo protocol',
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
              OutlinedButton(onPressed: _leave, child: const Text('검사 중단')),
            ],
            if (controller.stage == SessionStage.processing) ...[
              const Center(child: CircularProgressIndicator()),
              const Text('데모 분석 대기 중…'),
              const Text(
                '고정된 예시 결과를 불러옵니다. 실제 수집한 그림·음성을 모델로 분석하거나 전사하지 않습니다.',
              ),
              OutlinedButton(onPressed: _leave, child: const Text('분석 취소')),
            ],
            if (controller.cdtCapture != null) ...[
              const Text('그림 수집 완료 · 데모 분석'),
              NavigationButton(
                label: '수집한 그림 확인',
                page: CdtPreviewScreen(capture: controller.cdtCapture!),
              ),
            ],
            if (controller.stage == SessionStage.error) ...[
              const Text('데모 분석을 불러오지 못했습니다. 검사 입력 상태는 유지됩니다.'),
              FilledButton(
                onPressed: controller.retry,
                child: const Text('분석 재시도'),
              ),
              TextButton(
                onPressed: controller.start,
                child: const Text('새 검사 시작'),
              ),
            ],
            if (controller.stage == SessionStage.cancelled) ...[
              const Text('검사가 중단되었습니다. 배경 전환 시 진행 중인 데모 세션을 종료합니다.'),
              FilledButton(
                onPressed: controller.start,
                child: const Text('새 검사 시작'),
              ),
            ],
            if (result != null && controller.stage == SessionStage.result) ...[
              Text(
                result.status == JobStatus.partial
                    ? '일부 결과만 제공됩니다'
                    : '데모 결과 안내',
                style: const TextStyle(fontSize: 24),
              ),
              const Text('검사별 상태'),
              for (final taskResult in result.tasks)
                Text(
                  '${taskNames[taskResult.type]} · ${taskStatusText(taskResult.status)}',
                ),
              const Text('영역별 결과', style: TextStyle(fontSize: 24)),
              for (final domain in result.domains)
                Text('${domainNames[domain.id]} · ${domainStatusText(domain)}'),
              const Text('점수·신뢰도 정보 없음. 개인의 인지 상태를 평가한 결과가 아닙니다.'),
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
                ),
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
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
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
              phase == ScreeningPhase.learning
                  ? '학습 단계 확인'
                  : 'placeholder 단계 완료',
            ),
          ),
        ],
      ),
    ),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('가이드라인', style: TextStyle(fontSize: 24)),
        if (result.guidelineStatus == 'pending' && !refreshFailed)
          const Text('가이드라인을 생성하고 있습니다…'),
        if (result.guidelineStatus == 'failed' || refreshFailed)
          const Text('예시 가이드라인을 불러오지 못했습니다. 검사별 상태와 영역별 결과는 유지됩니다.'),
        if (result.guidelineErrorCode == 'LLM_NOT_CONFIGURED')
          const Text('서버의 OpenAI API 키와 모델 설정이 필요합니다.'),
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
          Text(
            guideline['provenance'] == 'llm'
                ? 'OpenAI 생성 가이드라인 · 입력은 Mock 데모 결과'
                : '고정 데모 가이드라인 · LLM 생성 아님',
          ),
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

class NavigationButton extends StatefulWidget {
  const NavigationButton({super.key, required this.label, required this.page});
  final String label;
  final Widget page;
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
  Widget build(BuildContext context) => FilledButton(
    onPressed: _opening ? null : _open,
    child: Text(widget.label),
  );
}

class PageLayout extends StatelessWidget {
  const PageLayout({
    super.key,
    required this.title,
    required this.children,
    this.leading,
  });
  final String title;
  final List<Widget> children;
  final Widget? leading;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title), leading: leading),
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final child in children)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 20),
                    child: child,
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
