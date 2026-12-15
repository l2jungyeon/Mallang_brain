import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../features/programs/program_repository.dart';
import '../features/programs/program_journey_screen.dart';
import '../features/programs/training_catalog.dart';
import '../features/screening/domain/audio_input.dart' show cookieTheftCredit;
import '../features/programs/preview/quiz_preview_screen.dart';

import '../features/screening/data/mock_screening_module.dart';
import '../features/screening/domain/models.dart';
import '../features/screening/domain/q5_input.dart';
import '../features/screening/domain/analysis_failure.dart';
import '../features/screening/domain/screening_module.dart';
import '../features/screening/presentation/screening_controller.dart';
import '../features/screening/domain/screening_plan.dart';
import '../features/screening/data/cdt_png_exporter.dart';
import '../features/screening/presentation/cdt_input_view.dart';
import '../features/screening/presentation/cdt_drawing_controller.dart';
import '../features/screening/presentation/audio_capture_controller.dart';
import '../features/screening/presentation/audio_input_view.dart';
import '../features/screening/presentation/model_result_view.dart';
import '../features/screening/presentation/q5_input_view.dart';
import '../features/screening/presentation/health_tips.dart';
import '../features/screening/presentation/mci_scale.dart';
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
    this.screeningPlan,
    this.splashDuration = Duration.zero,
  });
  final CdtExporter cdtExporter;
  final AudioControllerFactory audioFactory;
  final ScreeningModule Function(MockScenario)? moduleFactory;

  /// Null means the production five-task plan.
  final ScreeningPlan? screeningPlan;

  /// 앱을 켤 때 보여 주는 시작 화면 시간. 0 이면 바로 홈(테스트 기본값).
  final Duration splashDuration;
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
    title: '말랑뇌',
    builder: (context, child) => AppSessionScope(
      session: _session,
      child: DefaultAssetBundle(
        bundle: widget.assets ?? rootBundle,
        child: clampTextScale(context, child!),
      ),
    ),
    theme: buildAppTheme(),
    home: widget.splashDuration > Duration.zero
        ? SplashScreen(duration: widget.splashDuration, next: _home)
        : _home(),
  );

  Widget _home() => HomeScreen(
    moduleFactory: widget.moduleFactory,
    cdtExporter: widget.cdtExporter,
    audioFactory: widget.audioFactory,
    config: widget.config,
    apiClient: _client,
    programRepository: _programs,
    screeningPlan: widget.screeningPlan,
  );
}

/// 앱을 켤 때 잠깐 보이는 시작 화면: 말랑이와 앱 이름. 시간이 지나면 홈으로 바뀐다.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, required this.duration, required this.next});
  final Duration duration;
  final Widget Function() next;
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  Timer? _timer;
  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.duration, () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => widget.next(),
          transitionsBuilder: (_, animation, _, child) =>
              FadeTransition(opacity: animation, child: child),
          transitionDuration: const Duration(milliseconds: 400),
        ),
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const MalangMascot(size: 160, mood: MascotMood.cheer),
          const SizedBox(height: 20),
          Text(
            '말랑뇌',
            style: Theme.of(context).textTheme.displaySmall?.copyWith(
              color: AppColors.primaryDeep,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            keepAll('말랑말랑, 오늘의 뇌 건강 체크'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ],
      ),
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
    this.screeningPlan,
  });
  final AudioControllerFactory audioFactory;
  final CdtExporter cdtExporter;
  final ScreeningModule Function(MockScenario)? moduleFactory;

  /// Null means the production five-task plan.
  final ScreeningPlan? screeningPlan;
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
    screeningPlan: widget.screeningPlan,
  );

  @override
  Widget build(BuildContext context) {
    final session = AppSessionScope.maybeOf(context);
    final result = session?.latestResult;
    return FitPage(
      title: '말랑뇌',
      // 그림·글·꿀팁 출처와 저작권은 화면마다 쓰지 않고 여기 한 곳에 모은다
      // (2026-11-30 사용자 요청으로 그림 밑·활동 화면의 출처를 지움. CC BY 그림과
      // 저작권 그림은 출처를 앱 안 어딘가에 밝혀야 한다).
      actions: [
        IconButton(
          tooltip: '출처·저작권',
          icon: const Icon(Icons.info_outline_rounded),
          onPressed: () => showCreditsDialog(context),
        ),
      ],
      body: FitColumn(
        children: [
          // 남는 아래 공간은 두 카드가 3:2 로 나눠 화면을 채운다(Grow).
          Grow(
            flex: 3,
            child: HeroPanel(
              title: result == null ? '오늘도 말랑말랑,\n뇌 건강 체크해요' : '다시 만나서\n반가워요!',
              subtitle: result == null
                  ? '그리기, 말하기, 기억하기\n검사를 차근차근 해 보세요.'
                  : '최근 검사 결과로\n두뇌 활동을 이어가요.',
              mood: result == null ? MascotMood.happy : MascotMood.cheer,
            ),
          ),
          const Grow(
            flex: 2,
            child: SectionCard(
              contentAlignment: MainAxisAlignment.center,
              children: [
                JourneySteps(
                  steps: [
                    (Icons.edit_note_rounded, '검사'),
                    (Icons.forum_outlined, '결과 설명'),
                    (Icons.extension_outlined, '두뇌 활동'),
                  ],
                ),
              ],
            ),
          ),
          // 홈에는 '데모 결과 · 실제 분석 아님' 같은 결과 표시를 두지 않는다(2026-11-30
          // 사용자 요청). 결과 화면에는 그대로 있다.
          if (!widget.config.usesHttp)
            const InfoNote(
              '체험 모드 · 서버로 보내지 않고 예시 결과를 보여줘요.',
              icon: Icons.phone_android_rounded,
            )
          else if (showDevInfo)
            InfoNote(
              '[개발] 서버 연결 · ${widget.config.apiBaseUrl}',
              icon: Icons.cloud_outlined,
            ),
        ],
      ),
      bottom: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          FilledButton(
            onPressed: _opening ? null : () => _open(_instructions()),
            child: const ButtonLabel('검사 시작'),
          ),
          // 검사 전에는 잠긴 프로그램 버튼을 두지 않는다(2026-11-30, 홈은 검사 시작
          // 하나). 결과가 있으면 홈에서 프로그램으로 돌아갈 길이 이것뿐이라 남긴다.
          if (result != null) ...[
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: _opening
                  ? null
                  : () => _open(
                      ProgramJourneyScreen(
                        repository: widget.programRepository,
                        result: result,
                        history: session!.history,
                      ),
                    ),
              child: const ButtonLabel(
                '인지 건강 프로그램',
                icon: Icons.arrow_forward_rounded,
                trailing: true,
              ),
            ),
          ],
          if (kDebugMode)
            TextButton.icon(
              onPressed: _opening
                  ? null
                  : () => _open(const QuizPreviewGallery()),
              icon: const Icon(Icons.science_outlined),
              label: const Text('퀴즈 GUI 미리보기 (개발용)'),
            ),
        ],
      ),
    );
  }
}

/// 앱 안 그림·글·꿀팁의 출처와 저작권(홈 제목 줄 오른쪽 ⓘ).
Future<void> showCreditsDialog(BuildContext context) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    title: const Text('출처·저작권'),
    content: SizedBox(
      width: 480,
      // 법적 고지라 길어도 다 보여야 한다: 이 창 안에서만 스크롤.
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          spacing: AppGap.m,
          children: [
            for (final (title, text) in [
              ('그림 설명 검사 그림', cookieTheftCredit),
              ('두뇌 활동 그림·이야기', TrainingCatalog.notice),
              (
                '말랑뇌 만들기 꿀팁',
                '보건복지부·중앙치매센터 치매예방수칙 3·3·3, WHO(2019) 인지 저하와 치매 위험 감소 지침, Lancet 치매 위원회(2024) 보고서를 바탕으로 썼어요.',
              ),
              ('글꼴', 'Pretendard · SIL Open Font License 1.1'),
            ])
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleMedium),
                  Text(
                    text.replaceFirst('# Training content notices', '').trim(),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
          ],
        ),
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

/// 시계 그림판이 다른 내용보다 좌우로 더 넓게 쓰는 폭(화면 가장자리에서 4dp).
const cdtBleed = 16.0;

class InstructionScreen extends StatefulWidget {
  const InstructionScreen({
    super.key,
    this.moduleFactory,
    required this.cdtExporter,
    this.audioFactory = createPlatformAudioController,
    this.config = const AppConfig(),
    this.apiClient,
    this.programRepository,
    this.screeningPlan,
  });
  final CdtExporter cdtExporter;
  final AudioControllerFactory audioFactory;
  final ScreeningModule Function(MockScenario)? moduleFactory;

  /// Null means the production five-task plan.
  final ScreeningPlan? screeningPlan;
  final AppConfig config;
  final ApiClient? apiClient;
  final ProgramRepository? programRepository;
  @override
  State<InstructionScreen> createState() => _InstructionScreenState();
}

class _InstructionScreenState extends State<InstructionScreen> {
  ScreeningPlan get plan => widget.screeningPlan ?? fiveTaskQ5DemoPlan;
  static const _mockPreview =
      kIsWeb && bool.fromEnvironment('MOCK_GUIDELINE_PREVIEW');
  bool _opening = false;
  bool _uploadAllowed = false;
  static const _consentHint = '위의 동의에 체크하면 시작할 수 있어요.';
  static const _consentDone = '동의했어요. 시작할 수 있어요.';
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
          module: module,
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
  Widget build(BuildContext context) {
    final headline = Theme.of(context).textTheme.headlineMedium;
    return FitPage(
      title: '선별검사 안내',
      body: PagedBody(
        pages: [
          FitColumn(
            children: [
              // 제목 + 'N단계' 칩을 제목 하나로(2026-11-30: 6단계 목록이 한 화면에
              // 배율 1.0 으로 들어가게).
              Text('${plan.steps.length}단계로 진행해요', style: headline),
              SectionCard(
                children: [
                  Column(
                    children: [
                      for (var i = 0; i < plan.steps.length; i++)
                        NumberedStep(
                          number: i + 1,
                          title: _stepLabel(plan.steps[i]),
                          detail: _stepDetail(plan.steps[i]),
                          icon: _stepIcon(plan.steps[i]),
                          last: i == plan.steps.length - 1,
                        ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          FitColumn(
            children: [
              Text('시작하기 전에', style: headline),
              const TipRow(Icons.volume_off_outlined, '조용하고 편안한 곳에서 해 주세요.'),
              const TipRow(
                Icons.mic_none_rounded,
                '말하기 검사는 마이크를 써요.\n녹음 후 들어 보고 제출해요.',
              ),
              const TipRow(
                Icons.skip_next_rounded,
                '어려운 검사는 건너뛸 수 있어요.\n건너뛴 검사는 평가하지 않아요.',
              ),
              // '선 잇기·회상은 병원과 달라요' 안내는 뺐다(2026-11-30 사용자 요청).
              const TipRow(Icons.health_and_safety_outlined, serviceNotice),
            ],
          ),
          FitColumn(
            children: [
              Text(
                widget.config.usesHttp ? '검사 내용 보내기' : '준비됐어요',
                style: headline,
              ),
              Text(
                keepAll(
                  widget.config.usesHttp
                      ? '검사한 내용을 분석 서버로 전송해요.\n그림 녹음 단어 입력이 전송돼요'
                      : '앱 안에서 예시 결과를 보여 드려요.\n선 잇기·회상 통합 분석은 미평가예요.',
                ),
              ),
              if (widget.config.usesHttp)
                CheckboxListTile(
                  tileColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: const BorderSide(color: AppColors.line, width: 2),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  value: _uploadAllowed,
                  onChanged: _opening
                      ? null
                      : (value) =>
                            setState(() => _uploadAllowed = value ?? false),
                  title: Text(keepAll('검사 자료 전송에 동의합니다.')),
                  subtitle: Text(keepAll('언제든 검사를 그만둘 수 있어요.')),
                ),
              // 서버로 보낼 때 알릴 세 가지(2026-11-30 사용자 지정): (1) 이번 검사에만
              // 동의, (2) 검사 후 서버에서 삭제, (3) AI 가 설명을 씀(무엇을 보내는지 포함 —
              // START.md: LLM 에 보내는 입력은 동의 문구에 적혀 있어야 한다).
              if (widget.config.usesHttp) ...[
                const InfoNote(
                  '이번 검사에만 동의가 적용돼요.',
                  icon: Icons.event_available_outlined,
                ),
                const InfoNote(
                  '보낸 기록은 검사 후 서버에서 지워요.',
                  icon: Icons.delete_outline_rounded,
                ),
              ] else
                const InfoNote(
                  '시험판 검사예요.\n시간·문항·채점은 아직 검증 중이에요.',
                  icon: Icons.science_outlined,
                ),
              if (widget.config.usesHttp)
                const InfoNote(
                  _mockPreview ? '미리 준비한 결과 설명을 보여 드려요.' : '결과 설명은 사람이 아닌 AI가 자동으로 써요.\n점수·기억한 단어·말한 내용(글)·시계 그림만 보내요.\n녹음 파일과 이름은 보내지 않으니 안심하세요.',
                  icon: Icons.lock_outline,
                ),
            ],
          ),
        ],
        // 체크해도 이 줄의 자리는 그대로 둔다(2026-11-30: 줄이 사라지면 화면 전체
        // 배율이 바뀌어 글씨가 커졌다 작아졌다 했다).
        lastNote: widget.config.usesHttp
            ? StableText(
                keepAll(_uploadAllowed ? _consentDone : _consentHint),
                candidates: [keepAll(_consentHint), keepAll(_consentDone)],
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              )
            : null,
        last: FilledButton(
          onPressed: _opening || (widget.config.usesHttp && !_uploadAllowed)
              ? null
              : _start,
          child: const ButtonLabel('검사 시작하기', icon: Icons.play_arrow_rounded),
        ),
      ),
    );
  }

  String _stepLabel(ScreeningStep step) {
    if (step.phase == ScreeningPhase.learning) return '단어 외우기';
    return taskNames[step.taskType]!;
  }

  String _stepDetail(ScreeningStep step) {
    if (step.phase == ScreeningPhase.learning) {
      return '단어를 외운 뒤 바로 떠올려 적어요';
    }
    return switch (step.taskType) {
      ScreeningTaskType.clockDrawing => '손가락으로 시계를 그려요',
      ScreeningTaskType.pictureDescription => '그림을 보고 보이는 것을 말해요',
      ScreeningTaskType.semanticFluency => '생각나는 동물 이름을 말해요',
      ScreeningTaskType.trailMakingB => '숫자와 글자를 번갈아 이어요',
      ScreeningTaskType.delayedRecall => '아까 외운 단어를 다시 떠올려요',
    };
  }

  IconData _stepIcon(ScreeningStep step) {
    if (step.phase == ScreeningPhase.learning) return Icons.menu_book_rounded;
    return switch (step.taskType) {
      ScreeningTaskType.clockDrawing => Icons.schedule_rounded,
      ScreeningTaskType.pictureDescription => Icons.image_outlined,
      ScreeningTaskType.semanticFluency => Icons.record_voice_over_outlined,
      ScreeningTaskType.trailMakingB => Icons.timeline_rounded,
      ScreeningTaskType.delayedRecall => Icons.psychology_alt_outlined,
    };
  }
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

  /// 결과 쪽을 이미 보여 준 분석 id. 결과 설명(LLM)을 다시 만들 때는 로딩 화면으로
  /// 되돌아가지 않고 보던 쪽을 유지한다.
  String? _revealedId;

  /// 지금 보고 있는 결과 쪽. 결과 화면에서 왼쪽 위 화살표·뒤로 가기는 앞쪽으로
  /// 한 쪽 넘기고, 첫 쪽에서만 결과를 나간다(2026-11-30: 마지막 쪽 아래 '이전'을
  /// 없애면서 위 화살표를 '이전'으로).
  final _resultPage = ValueNotifier<int>(0);

  void _back() {
    if (controller.stage == SessionStage.result && _resultPage.value > 0) {
      _resultPage.value--;
      return;
    }
    _leave();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final module = widget.module;
    controller = ScreeningController(
      module,
      collectRecallDetail: module is ApiScreeningModule && module.uploadAllowed,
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
                content: Text(keepAll('지금 검사를 끝내요.\n다시 하면 처음부터 시작해요.')),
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
    _resultPage.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _back();
    },
    child: ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final task = controller.currentTask;
        final result = controller.result;
        final back = IconButton(
          onPressed: _leave,
          icon: const Icon(Icons.arrow_back),
          tooltip: '검사 나가기',
        );
        if (result != null && controller.stage == SessionStage.result) {
          // 분석은 끝났지만 말랑이(LLM) 설명이 아직이면 결과 대신 로딩 화면(2026-11-28 이정연).
          // 설명이 실패하거나 앱이 기다리기를 멈추면(90초) 바로 결과를 보여 준다.
          if (result.guidelineStatus == 'pending' &&
              !controller.guidelineRefreshFailed &&
              _revealedId != result.analysisId) {
            return _analyzingScreen(explaining: true);
          }
          if (_revealedId != result.analysisId) _resultPage.value = 0;
          _revealedId = result.analysisId;
          return FitPage(
            title: '검사 결과',
            leading: ValueListenableBuilder<int>(
              valueListenable: _resultPage,
              builder: (context, page, _) => IconButton(
                onPressed: _back,
                icon: const Icon(Icons.arrow_back),
                tooltip: page > 0 ? '이전' : '검사 나가기',
              ),
            ),
            body: _resultPages(context, result),
          );
        }
        final server = widget.module is ApiScreeningModule;
        if (task == null && controller.stage == SessionStage.processing) {
          return _analyzingScreen();
        }
        if (task == null) {
          return FitPage(
            title: controller.stage == SessionStage.processing
                ? '결과 분석 중'
                : '검사 세션',
            leading: back,
            header: server && !showDevInfo
                ? null
                : Align(
                    alignment: Alignment.centerLeft,
                    child: ToneChip(
                      server ? '[개발] 서버 분석' : demoBanner,
                      icon: server
                          ? Icons.cloud_outlined
                          : Icons.science_outlined,
                      tone: server ? Tone.info : Tone.warning,
                    ),
                  ),
            body: FitColumn(children: _stateCards(context)),
            bottom: _stateActions(),
          );
        }
        final stepId = controller.currentStep?.stepId;
        final cdt = task == ScreeningTaskType.clockDrawing
            ? controller.cdt
            : null;
        // 아래 '건너뛰기·중단' 줄은 낮게(48): 그림판·그림이 그만큼 커진다(2026-11-30).
        final compact = ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: AppGap.m, vertical: AppGap.s),
          ),
        );
        return FitPage(
          title: controller.currentStep?.phase == ScreeningPhase.learning
              ? '단어 외우기'
              : taskNames[task]!,
          leading: back,
          // 시계 그리기: 그림판만 화면 가장자리 4dp 까지(2026-11-30 사용자 요청).
          bleed: cdt == null ? 0 : cdtBleed,
          // 시계 그리기는 그림판을 화면 폭까지 키우려고(2026-11-30 사용자 요청: 휴대폰
          // 브라우저처럼 세로가 짧으면 그림판이 290dp 에 그쳤다) 아래 '건너뛰기·중단'
          // 줄을 없애고 제목 줄 오른쪽에 둔다: 연습 중에는 '연습 건너뛰기', 그다음엔
          // '이 검사 건너뛰기'. 검사 중단은 왼쪽 위 화살표(확인 창).
          actions: cdt == null
              ? null
              : [
                  ListenableBuilder(
                    listenable: cdt,
                    builder: (context, _) =>
                        const {
                          CdtStage.practiceCircle,
                          CdtStage.practiceLine,
                        }.contains(cdt.stage)
                        ? TextButton(
                            onPressed: cdt.skipPractice,
                            child: const Text('연습 건너뛰기'),
                          )
                        : TextButton(
                            onPressed:
                                controller.canSkipCurrent && stepId != null
                                ? () => controller.skipCurrent(stepId)
                                : null,
                            child: const Text('이 검사 건너뛰기'),
                          ),
                  ),
                ],
          header: StepProgress(
            compact: cdt != null,
            position: controller.taskPosition,
            total: controller.stepCount,
            extra: server && !showDevInfo
                ? null
                : BannerLine(
                    server ? '[개발] 서버 분석 · 연결된 모델만 실제로 분석' : demoBanner,
                    icon: server
                        ? Icons.cloud_outlined
                        : Icons.science_outlined,
                    tone: server ? Tone.info : Tone.warning,
                  ),
          ),
          body: _taskView(task),
          // 시계 그리기에는 아래 줄이 없다(건너뛰기는 제목 줄, 중단은 위 화살표).
          bottom: cdt != null
              ? null
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (showDevInfo && controller.cdtCapture != null)
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              '그림 수집 완료 (개발용 확인)',
                              style: TextStyle(fontSize: AppType.small),
                            ),
                          ),
                          TextButton(
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => CdtPreviewScreen(
                                  capture: controller.cdtCapture!,
                                ),
                              ),
                            ),
                            child: const Text('수집한 그림 확인'),
                          ),
                        ],
                      ),
                    // 건너뛰기·중단을 한 줄에: 두 줄이면 그림판·그림이 그만큼 작아진다.
                    Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: TextButton.icon(
                            style: compact,
                            onPressed:
                                controller.canSkipCurrent && stepId != null
                                ? () => controller.skipCurrent(stepId)
                                : null,
                            icon: const Icon(Icons.skip_next_rounded),
                            label: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                controller.currentStep?.phase ==
                                        ScreeningPhase.learning
                                    ? '학습·회상 건너뛰기'
                                    : '이 검사 건너뛰기',
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 2,
                          child: OutlinedButton(
                            style: compact,
                            onPressed: _leave,
                            child: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text('검사 중단'),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
        );
      },
    ),
  );

  Widget _taskView(ScreeningTaskType task) {
    final stepId = controller.currentStep?.stepId;
    final attemptId = controller.currentAttempt?.id;
    if (task == ScreeningTaskType.clockDrawing) {
      return CdtInputView(
        key: ValueKey(controller.currentAttempt!.id),
        drawing: controller.cdt!,
        exporting: controller.isExportingCdt,
        exportFailed: controller.cdtExportFailed,
        onSubmit: () => controller.submitCdt(attemptId!),
        onRestart: () => controller.restartCdt(attemptId!),
        showSkipPractice: false,
        bleed: cdtBleed,
      );
    }
    if (task == ScreeningTaskType.pictureDescription ||
        task == ScreeningTaskType.semanticFluency) {
      return AudioInputView(
        key: ValueKey(attemptId),
        controller: controller.audio!,
        onSubmit: () => controller.submitAudio(attemptId!),
        onRestart: () => controller.restartAudio(attemptId!),
      );
    }
    if (task == ScreeningTaskType.trailMakingB) {
      return TmtBInputView(
        key: ValueKey(attemptId),
        onSubmit: (input) => controller.submitTmtB(attemptId!, input),
      );
    }
    return RecallInputView(
      key: ValueKey((attemptId, stepId)),
      learning: controller.currentStep?.phase == ScreeningPhase.learning,
      onSubmit: (response) =>
          controller.submitRecall(attemptId!, stepId!, response),
    );
  }

  List<Widget> _stateCards(BuildContext context) => [
    if (controller.stage == SessionStage.error)
      SectionCard(
        title:
            analysisFailureTitles[controller.analysisFailure ??
                AnalysisFailure.unknown]!,
        icon: Icons.error_outline,
        tone: Tone.alert,
        children: [
          Text(
            analysisFailureMessages[controller.analysisFailure ??
                AnalysisFailure.unknown]!,
          ),
        ],
      ),
    if (controller.stage == SessionStage.cancelled)
      const StatusBadge(
        '검사가 중단됐어요.\n다른 앱으로 나가거나 화면이 꺼지면 처음부터 다시 해요.',
        icon: Icons.pause_circle_outline,
        tone: Tone.neutral,
      ),
    if (showDevInfo && controller.cdtCapture != null) ...[
      const Text('그림 수집 완료 (개발용 확인)'),
      NavigationButton(
        label: '수집한 그림 확인',
        page: CdtPreviewScreen(capture: controller.cdtCapture!),
        secondary: true,
      ),
    ],
  ];

  /// 결과 분석 중 화면: 시작 화면처럼 가운데에 말랑이·문구·로딩바(2026-11-28 이정연).
  /// 검사 분석(서버 모델) → 말랑이 설명(LLM) 두 단계 모두 같은 모습. 나가기는 뒤로 가기.
  /// 아래에 뇌 건강 꿀팁 카드(2026-11-30 사용자 요청: 기다리는 동안 지루하지 않게).
  /// 두 단계가 같은 자리의 같은 위젯이라 단계가 바뀌어도 팁은 이어서 넘어간다.
  Widget _analyzingScreen({bool explaining = false}) {
    final server = widget.module is ApiScreeningModule;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppGap.xl),
          // 화면 가운데에. 작은 폰·큰 글씨에서만 통째로 줄인다(스크롤 없음).
          child: Center(
            child: FitBox(
              alignment: Alignment.center,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const MalangMascot(size: 120, mood: MascotMood.think),
                  const SizedBox(height: AppGap.l),
                  Text(
                    server || explaining ? '결과 분석 중…' : '예시 결과를 준비하고 있어요',
                    textAlign: TextAlign.center,
                    style: text.headlineSmall?.copyWith(
                      color: AppColors.primaryDeep,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: 240,
                    child: LinearProgressIndicator(
                      minHeight: 10,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                  const SizedBox(height: 16),
                  // 두 단계 문구의 자리를 같게: 단계가 바뀌어도 꿀팁 카드가 움직이지 않는다.
                  StableText(
                    keepAll(explaining ? _explainingText : _waitingText),
                    candidates: [
                      keepAll(_explainingText),
                      keepAll(_waitingText),
                    ],
                    textAlign: TextAlign.center,
                    style: text.bodyLarge,
                  ),
                  const SizedBox(height: AppGap.xl),
                  // 꿀팁 출처는 화면에 쓰지 않는다(2026-11-30 사용자 요청). 근거는
                  // health_tips.dart 와 홈의 '출처·저작권' 창.
                  const HealthTipCard(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static const _explainingText = '말랑이가 모든 결과를 모아 정리하고 있어요.';
  static const _waitingText = '잠시만 기다려 주세요.';

  Widget? _stateActions() {
    final buttons = <Widget>[
      if (controller.stage == SessionStage.error) ...[
        if (controller.canRetryAnalysis) ...[
          FilledButton(onPressed: controller.retry, child: const Text('다시 시도')),
          TextButton(onPressed: controller.start, child: const Text('새 검사 시작')),
        ] else
          FilledButton(
            onPressed: controller.canStartPlan ? controller.start : null,
            child: const Text('새 검사 시작'),
          ),
      ],
      if (controller.stage == SessionStage.cancelled)
        FilledButton(onPressed: controller.start, child: const Text('새 검사 시작')),
    ];
    if (buttons.isEmpty) return null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < buttons.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          buttons[i],
        ],
      ],
    );
  }

  List<Widget> _domainPages(BuildContext context, ScreeningResult result) {
    final evaluated = [
      for (final d in result.domains)
        if (d.status == DomainStatus.evaluated) d,
    ];
    final others = [
      for (final d in result.domains)
        if (d.status != DomainStatus.evaluated) d,
    ];
    // 한 쪽에 평가한 영역 4개까지(2026-11-30 UI 통일: 4개 + 미평가 목록을 한 쪽에
    // 넣으면 0.83배로 줄어 다른 쪽보다 글씨가 작았다). 미평가 목록은 평가한 영역이
    // 2개 이하일 때만 같은 쪽에, 아니면 다음 쪽에.
    const perPage = 4;
    final chunks = [
      for (var i = 0; i < evaluated.length; i += perPage)
        evaluated.sublist(i, math.min(i + perPage, evaluated.length)),
    ];
    if (chunks.isEmpty) chunks.add(const []);
    final othersTogether = evaluated.length <= 2;
    final otherWidgets = [
      Text('이번에 평가하지 않은 영역', style: Theme.of(context).textTheme.titleMedium),
      Wrap(
        spacing: AppGap.s,
        runSpacing: AppGap.s,
        children: [
          for (final d in others)
            ToneChip(
              '${domainNames[d.id]} · ${domainStatusText(d)}',
              tone: Tone.neutral,
              icon: Icons.remove_rounded,
            ),
        ],
      ),
      Text(
        keepAll('미평가 영역은 평가에 반영하지 않아요.'),
        style: Theme.of(context).textTheme.bodySmall,
      ),
    ];
    return [
      for (var c = 0; c < chunks.length; c++)
        FitColumn(
          key: ValueKey(c == 0 ? 'domains' : 'domains_$c'),
          children: [
            SectionCard(
              title: chunks.length == 1
                  ? '영역별 결과'
                  : '영역별 결과 ${c + 1}/${chunks.length}',
              icon: Icons.hub_outlined,
              children: [
                for (final d in chunks[c])
                  StatusBadge(
                    '${domainNames[d.id]} · ${domainStatusText(d)}',
                    icon: domainIcon(d),
                    tone: domainTone(d),
                    detail: domainBasis(d, result),
                  ),
                if (evaluated.isEmpty) const Text('이번 검사로 평가한 영역이 없어요.'),
                if (others.isNotEmpty &&
                    othersTogether &&
                    c == chunks.length - 1)
                  ...otherWidgets,
              ],
            ),
          ],
        ),
      if (others.isNotEmpty && !othersTogether)
        FitColumn(
          key: const ValueKey('domains_others'),
          children: [
            SectionCard(
              title: '평가하지 않은 영역',
              icon: Icons.remove_circle_outline_rounded,
              tone: Tone.neutral,
              children: otherWidgets.sublist(1),
            ),
          ],
        ),
    ];
  }

  /// 결과는 한 쪽에 한 가지씩:
  /// 한눈에 → 검사별 → 시계 그림 → (다른 모델 상세) → 선 잇기·회상 → 영역별 → 말랑이 설명 → 두뇌 활동.
  Widget _resultPages(BuildContext context, ScreeningResult result) {
    final drawing = controller.cdtCapture;
    final cdt = result.tasks
        .where((t) => t.type == ScreeningTaskType.clockDrawing)
        .firstOrNull;
    final guideline = result.guidelineStatus == 'succeeded'
        ? result.guideline
        : null;
    final tmt = controller.tmtBResult;
    final recall = controller.recallResult;

    // 쪽마다 key 를 둔다: 결과 설명(LLM)이 늦게 도착해 쪽이 늘어나도
    // PagedBody 가 보던 쪽을 그대로 유지한다.
    final pages = <Widget>[
      FitColumn(
        key: const ValueKey('summary'),
        children: [
          // 맨 위 '선별 참고 결과 · 진단 아님' 줄은 뺐다(2026-11-30 사용자 요청: 아래
          // 한눈에 보기의 '선별 참고용이며 의학적 진단이 아니에요.'와 겹침). 체험 결과의
          // '데모 결과 · 실제 분석 아님'은 남긴다(AGENTS.md: Mock 결과는 항상 표시).
          if (!result.hasModelResults)
            const StatusBadge(
              demoBanner,
              icon: Icons.science_outlined,
              tone: Tone.warning,
            ),
          // '일부 결과만 제공됩니다'·'남은 결과 다시 받기' 카드는 뺐다(2026-11-30 사용자
          // 요청: 다시 받아도 서버가 같은 결과를 돌려줘 쓸모가 없었다. 빠진 검사는
          // '검사별 결과' 쪽에 이유와 함께 나온다). 남는 높이는 한눈에 보기 카드가 채운다.
          Grow(
            child: OverallSummary(
              result: result,
              explanationStopped: controller.guidelineRefreshFailed,
            ),
          ),
        ],
      ),
      FitColumn(
        key: const ValueKey('tasks'),
        children: [
          SectionCard(
            title: '검사별 결과',
            icon: Icons.fact_check_outlined,
            children: [
              for (final taskResult in result.tasks)
                TaskResultBadge(
                  task: taskResult,
                  tmt: tmt,
                  recall: recall,
                  q5: result.q5Result,
                ),
            ],
          ),
        ],
      ),
      // 시계 점수(위 카드)와 그림(아래, 남는 높이를 채워 크게). 말랑이의 그림 이야기(LLM)는
      // 뒤 '말랑이의 결과 설명'에서 시계 그리기 안내와 함께 한 번에 말한다(2026-11-30
      // 사용자 요청). 그림은 누르면 전체 화면.
      if (drawing != null || (cdt?.isModelResult ?? false))
        FitColumn(
          key: const ValueKey('clock'),
          children: [
            SectionCard(
              title: '${taskNames[ScreeningTaskType.clockDrawing]} 결과',
              icon: Icons.schedule_rounded,
              children: [
                if (cdt != null && cdt.isModelResult)
                  ModelTaskDetail(result: cdt)
                else
                  const InfoNote(
                    '직접 그린 시계예요.\n누르면 크게 볼 수 있어요.',
                    icon: Icons.zoom_in_rounded,
                  ),
              ],
            ),
            if (drawing != null)
              Grow(
                child: LayoutBuilder(
                  builder: (context, box) => DrawingThumb(
                    png: drawing.png,
                    // 처음 잴 때(높이 제한 없음)는 작게, 남는 높이를 받으면 폭까지 크게.
                    size: box.hasBoundedHeight
                        ? math.min(box.maxWidth, box.maxHeight)
                        : 160,
                  ),
                ),
              ),
          ],
        ),
      for (final taskResult in result.tasks)
        if (taskResult.isModelResult &&
            taskResult.type != ScreeningTaskType.clockDrawing)
          FitColumn(
            key: ValueKey('model-${taskResult.type.id}'),
            children: [
              SectionCard(
                title: '${taskNames[taskResult.type]} 결과',
                icon: Icons.insights_rounded,
                children: [ModelTaskDetail(result: taskResult)],
              ),
            ],
          ),
      if (tmt != null || recall != null)
        FitColumn(
          key: const ValueKey('paired'),
          children: [
            PairedResultCard(tmt: tmt, recall: recall, result: result.q5Result),
          ],
        ),
      ..._domainPages(context, result),
      for (final (i, page) in guidelinePages(
        result,
        loading: controller.guidelineLoading,
        refreshFailed: controller.guidelineRefreshFailed,
        onRetry: controller.canRetryGuideline
            ? controller.retryGuideline
            : null,
        didTmt: tmt != null,
        didRecall: recall != null,
      ).indexed)
        FitColumn(key: ValueKey('guide-$i'), children: [page]),
      FitColumn(
        key: const ValueKey('program'),
        children: [
          const HeroPanel(
            title: '이제 두뇌 활동을\n해 볼까요?',
            subtitle: '맞춤 활동을 골라 드려요.\n약 15분이면 충분해요.',
            mood: MascotMood.cheer,
          ),
          SectionCard(
            title: '꼭 알아 두세요',
            icon: Icons.health_and_safety_outlined,
            tone: Tone.neutral,
            children: [
              for (final item
                  in (guideline?['limitations'] as List?) ??
                      const [serviceNotice])
                InfoNote('$item', icon: Icons.check_rounded, large: true),
            ],
          ),
          if (showDevInfo && controller.cdtCapture != null)
            NavigationButton(
              label: '수집한 그림 확인',
              page: CdtPreviewScreen(capture: controller.cdtCapture!),
              secondary: true,
            ),
        ],
      ),
    ];
    return PagedBody(
      pages: pages,
      page: _resultPage,
      // 마지막 쪽 아래 '이전'은 없앤다(2026-11-30 사용자 요청). 왼쪽 위 화살표가 이전.
      previousOnLast: false,
      last: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          NavigationButton(
            label: '인지 건강 프로그램 시작!',
            icon: Icons.extension_outlined,
            page: ProgramJourneyScreen(
              result: result,
              repository: widget.programRepository,
              history: _session?.history,
            ),
          ),
          // 새 검사는 홈 → 검사 시작에서 동의를 다시 받고 시작한다.
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () {
              controller.interrupt();
              Navigator.of(context).popUntil((r) => r.isFirst);
            },
            icon: const Icon(Icons.home_outlined),
            label: const Text('홈으로'),
          ),
        ],
      ),
    );
  }
}

String formatSeconds(int elapsedMs) {
  final total = (elapsedMs / 1000).round();
  final minutes = total ~/ 60, seconds = total % 60;
  if (minutes == 0) return '$seconds초';
  return seconds == 0 ? '$minutes분' : '$minutes분 $seconds초';
}

/// 영역 단계를 정한 근거 검사(서버 규칙의 supporting_tasks). 시계는 점수를,
/// 선 잇기·단어 회상을 함께 본 종합 결과(Q5)는 한 묶음으로 쓴다.
String? domainBasis(DomainResult d, ScreeningResult result) {
  final tasks = [...d.supportingTasks];
  if (tasks.isEmpty) return null;
  final paired =
      result.q5Result?.followUpSuggested != null &&
      tasks.contains(ScreeningTaskType.trailMakingB) &&
      tasks.contains(ScreeningTaskType.delayedRecall);
  final parts = <String>[];
  for (final t in tasks) {
    if (paired && t == ScreeningTaskType.delayedRecall) continue;
    if (paired && t == ScreeningTaskType.trailMakingB) {
      parts.add('선 잇기·${taskNames[ScreeningTaskType.delayedRecall]} 종합');
      continue;
    }
    final row = result.tasks.where((r) => r.type == t).firstOrNull;
    if (t == ScreeningTaskType.clockDrawing &&
        row != null &&
        row.isModelResult &&
        row.status == TaskStatus.succeeded &&
        row.rawScore != null) {
      parts.add('${taskNames[t]} ${row.rawScore!.round()}점');
    } else {
      parts.add(taskNames[t]!);
    }
  }
  return '근거: ${parts.join(' · ')}';
}

IconData domainIconFor(String id) => switch (id) {
  'visuospatial' => Icons.view_in_ar_rounded,
  'executive_function' => Icons.account_tree_outlined,
  'language' => Icons.record_voice_over_outlined,
  'semantic_memory' => Icons.menu_book_rounded,
  'episodic_memory' => Icons.photo_library_outlined,
  'processing_speed' => Icons.speed_rounded,
  'attention' => Icons.center_focus_strong_outlined,
  _ => Icons.hub_outlined,
};

IconData taskIconFor(ScreeningTaskType type) => switch (type) {
  ScreeningTaskType.clockDrawing => Icons.schedule_rounded,
  ScreeningTaskType.pictureDescription => Icons.image_outlined,
  ScreeningTaskType.semanticFluency => Icons.record_voice_over_outlined,
  ScreeningTaskType.trailMakingB => Icons.timeline_rounded,
  ScreeningTaskType.delayedRecall => Icons.psychology_alt_outlined,
};

/// 결과 화면의 가이드라인 쪽: 말랑이의 결과 설명 → 검사별 안내 카드 → 이렇게 해 보세요.
/// 평가한 검사만 카드로 보여 준다(미평가 사실은 '검사별 결과'·'영역별 결과' 쪽에 그대로 있다).
List<Widget> guidelinePages(
  ScreeningResult result, {
  bool loading = false,
  bool refreshFailed = false,
  VoidCallback? onRetry,
  bool didTmt = false,
  bool didRecall = false,
}) {
  final pages = <Widget>[
    GuidelineContent(
      result: result,
      loading: loading,
      refreshFailed: refreshFailed,
      onRetry: onRetry,
      sections: const {GuidelinePart.status},
    ),
  ];
  final guideline = result.guideline;
  if (result.guidelineStatus != 'succeeded' || guideline == null) return pages;
  // 영역별 안내(LLM)는 따로 쪽을 두지 않는다(2026-11-28 이정연): 영역 단계와
  // 근거 검사는 '영역별 결과' 쪽에 규칙 결과 그대로 보여 준다.
  final done = {
    for (final t in result.tasks)
      if (t.status == TaskStatus.succeeded ||
          (t.isModelResult && t.status != TaskStatus.skipped))
        t.type,
    if (didTmt) ScreeningTaskType.trailMakingB,
    if (didRecall) ScreeningTaskType.delayedRecall,
  };
  // 검사별 안내 + 말랑이가 본 그림(drawing_note) + 말랑이가 판단한 말하기(speech_notes)를
  // 검사마다 카드 하나로 한 번에 말한다(2026-11-30 사용자 요청: 검사 쪽에는 AI 글을 두지 않음).
  String note(Object? value) => value is String ? value.trim() : '';
  final extra = <ScreeningTaskType, String>{
    if (note(guideline['drawing_note']) case final text when text.isNotEmpty)
      ScreeningTaskType.clockDrawing: text,
    for (final item in guideline['speech_notes'] as List? ?? const [])
      if (item is Map &&
          item['task_type'] is String &&
          note(item['text']).isNotEmpty)
        ScreeningTaskType.parse(item['task_type']): note(item['text']),
  };
  final notes = <ScreeningTaskType, String>{
    for (final item in guideline['task_notes'] as List? ?? [])
      if (item is Map && item['task_type'] is String)
        ScreeningTaskType.parse(item['task_type']): note(item['text']),
  };
  final taskCards = <(Widget, bool)>[
    // 검사 순서대로(서버 task_notes 순서와 같다). 평가한 검사만.
    for (final type in ScreeningTaskType.values)
      if (done.contains(type) &&
          ((notes[type] ?? '').isNotEmpty || extra.containsKey(type)))
        (
          GuideCard(
            key: ValueKey('guide_task_${type.id}'),
            icon: taskIconFor(type),
            title: taskNames[type]!,
            text: [
              notes[type] ?? '',
              extra[type] ?? '',
            ].where((t) => t.isNotEmpty).join('\n'),
          ),
          extra.containsKey(type),
        ),
  ];
  // 한 쪽에 짧은 카드 두 장, 그림·말하기 이야기가 붙은 긴 카드는 한 장.
  final groups = <List<Widget>>[];
  var used = 0;
  for (final (card, long) in taskCards) {
    final weight = long ? 2 : 1;
    if (groups.isEmpty || used + weight > 2) {
      groups.add([]);
      used = 0;
    }
    groups.last.add(card);
    used += weight;
  }
  for (final (i, cards) in groups.indexed) {
    pages.add(
      // 앞쪽 '말랑이의 결과 설명'에 이어지도록 같은 제목·아이콘(2026-11-28 이정연).
      SectionCard(
        title: '말랑이의 결과 설명',
        icon: Icons.chat_bubble_outline_rounded,
        children: [
          if (groups.length > 1)
            Align(
              alignment: Alignment.centerLeft,
              child: ToneChip(
                '${i + 1} / ${groups.length}',
                tone: Tone.neutral,
              ),
            ),
          ...cards,
        ],
      ),
    );
  }
  final steps = [for (final s in guideline['next_steps'] as List) s as String];
  // 말랑이의 다음 할 일 + 결과에 맞춘 꿀팁 하나 + 인지 건강 프로그램 소개
  // (2026-11-30 사용자 요청: 이 쪽에서 꿀팁과 프로그램을 함께 권한다).
  final focus = [
    for (final d in result.domains)
      if (d.status == DomainStatus.evaluated &&
          (d.level == practiceLevel ||
              d.level == followUpLevel ||
              d.level == 'demo_practice_suggested'))
        domainNames[d.id] ?? d.id,
  ];
  pages.add(
    SectionCard(
      title: '이렇게 해 보세요',
      icon: Icons.directions_walk_rounded,
      tone: Tone.success,
      // 보라 번호 1, 2, 3…으로 말랑이의 안내 → 뇌 건강 꿀팁 → 인지 건강 프로그램
      // (2026-11-30 사용자 요청: 꿀팁 상자·버튼 대신 번호 목록, 프로그램은 글만).
      children: [
        for (final (i, (label, text)) in [
          for (final step in steps) ('말랑이의 안내', step),
          ('말랑뇌 만들기 꿀팁', '${tipFor(result).title}.\n${tipFor(result).text}'),
          (
            '인지 건강 프로그램',
            focus.isEmpty
                ? '두뇌 활동으로 꾸준히 연습해요.\n마지막 쪽에서 시작해요.'
                : '${focus.join('·')} 활동을 더 넣었어요.\n마지막 쪽에서 시작해요.',
          ),
        ].indexed)
          StepCard(number: i + 1, label: label, text: text),
      ],
    ),
  );
  return pages;
}

/// 결과에 맞춘 뇌 건강 꿀팁 하나: 더 확인할 영역이 있으면 정기 검사, 연습할 영역에
/// 따라 읽고 쓰기·사람 만나기·걷기. 꿀팁은 생활 습관 안내라 결과 판정과 무관하다.
HealthTip tipFor(ScreeningResult result) {
  HealthTip find(String title) => healthTips.firstWhere(
    (t) => t.title == title,
    orElse: () => healthTips.first,
  );
  final evaluated = [
    for (final d in result.domains)
      if (d.status == DomainStatus.evaluated) d,
  ];
  if (evaluated.any((d) => d.level == followUpLevel)) {
    return find('60세부터 해마다 검사받아요');
  }
  final practice = {
    for (final d in evaluated)
      if (d.level == practiceLevel || d.level == 'demo_practice_suggested')
        d.id,
  };
  if (practice.contains('language') || practice.contains('semantic_memory')) {
    return find('읽고 쓰기를 즐겨요');
  }
  if (practice.contains('episodic_memory')) return find('사람들과 자주 만나요');
  return find('일주일에 3번 걸어요');
}

List<(String, IconData, List<String>)> _guidelineGroups(
  Map<String, dynamic> guideline,
) => [
  (
    '영역별 안내',
    Icons.hub_outlined,
    [
      for (final item in guideline['domain_guidance'] as List)
        '${domainNames[item['domain_id']]} · ${item['text']}',
    ],
  ),
  (
    '검사별 메모',
    Icons.fact_check_outlined,
    [
      for (final item in guideline['task_notes'] as List? ?? [])
        if (item is Map &&
            item['task_type'] is String &&
            item['text'] is String)
          '${taskNames[ScreeningTaskType.parse(item['task_type'])]} · ${item['text']}',
    ],
  ),
  (
    '다음에 해 볼 일',
    Icons.directions_walk_rounded,
    [for (final item in guideline['next_steps'] as List) item as String],
  ),
  (
    '꼭 알아 두세요',
    Icons.health_and_safety_outlined,
    [
      for (final item in guideline['limitations'] as List) item as String,
      serviceNotice,
    ],
  ),
];

enum GuidelinePart { status, details }

class GuidelineContent extends StatelessWidget {
  const GuidelineContent({
    super.key,
    required this.result,
    this.loading = false,
    this.refreshFailed = false,
    this.onRetry,
    this.sections = const {GuidelinePart.status, GuidelinePart.details},
  });
  final ScreeningResult result;
  final bool loading, refreshFailed;
  final VoidCallback? onRetry;
  final Set<GuidelinePart> sections;
  @override
  Widget build(BuildContext context) {
    final guideline = result.guideline;
    final errorCode = result.guidelineErrorCode == null
        ? null
        : guidelineFailureMessages.containsKey(result.guidelineErrorCode)
        ? result.guidelineErrorCode
        : 'LLM_UNKNOWN_ERROR';
    final succeeded =
        result.guidelineStatus == 'succeeded' && guideline != null;
    return SectionCard(
      title: '말랑이의 결과 설명',
      icon: Icons.chat_bubble_outline_rounded,
      children: [
        if (sections.contains(GuidelinePart.status)) ...[
          if (result.guidelineStatus == 'pending' && !refreshFailed) ...[
            const Center(
              child: MalangMascot(size: 120, mood: MascotMood.think),
            ),
            const Text(
              '말랑이가 설명을 쓰고 있어요…',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: AppType.title,
                height: AppType.titleHeight,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              keepAll('결과를 쉬운 말로 정리하고 있어요. 30초쯤 걸릴 수 있어요.'),
              textAlign: TextAlign.center,
            ),
            const LinearProgressIndicator(minHeight: 10),
          ],
          if (result.guidelineStatus == 'failed' || refreshFailed) ...[
            const Center(child: MalangMascot(size: 96, mood: MascotMood.think)),
            Text(keepAll('결과 설명을 만들지 못했어요.\n앞쪽의 검사별·영역별 결과는 그대로 볼 수 있어요.')),
          ],
          // 아래 세 줄(LLM 설정·오류 코드)은 유지보수용이라 debug 빌드에서만 보인다.
          if (showDevInfo && result.guidelineErrorCode == 'LLM_NOT_CONFIGURED')
            const Text(
              '[개발] 서버의 AWS Bedrock 권한(또는 Bedrock API 키)과 모델 설정이 필요합니다.',
            ),
          if (showDevInfo &&
              result.guidelineErrorCode != null &&
              result.guidelineErrorCode != 'LLM_NOT_CONFIGURED')
            const Text('[개발] LLM 연결 또는 응답 검증에 실패했습니다. 검사 분석 실패와는 별개입니다.'),
          if (showDevInfo && errorCode != null) ...[
            if (errorCode != 'LLM_NOT_CONFIGURED')
              Text(
                guidelineFailureMessages[errorCode] ?? '가이드라인 오류를 구분하지 못했습니다.',
              ),
            Text('오류 코드: $errorCode'),
          ],
          if (onRetry != null)
            OutlinedButton(
              onPressed: loading ? null : onRetry,
              child: Text(loading ? '설명을 다시 만드는 중…' : '설명 다시 만들기'),
            ),
          if (succeeded) ...[
            SpeechBubble(text: guideline['overall_summary'] as String),
            Align(
              alignment: Alignment.centerLeft,
              child: ToneChip(
                showDevInfo
                    ? guidelineSourceLabel(guideline)
                    : guidelineUserLabel(guideline),
                tone: Tone.neutral,
                icon: guideline['provenance'] == 'llm'
                    ? Icons.auto_awesome_outlined
                    : Icons.description_outlined,
              ),
            ),
          ],
        ],
        if (sections.contains(GuidelinePart.details) && succeeded) ...[
          for (final (title, icon, lines) in _guidelineGroups(guideline))
            GuideSection(title: title, icon: icon, lines: lines),
        ] else if (sections.contains(GuidelinePart.details))
          const InfoNote(serviceNotice, icon: Icons.health_and_safety_outlined),
      ],
    );
  }
}

class TaskResultBadge extends StatelessWidget {
  const TaskResultBadge({
    super.key,
    required this.task,
    this.tmt,
    this.recall,
    this.q5,
  });

  final TaskResult task;
  final TmtBInput? tmt;
  final RecallInput? recall;
  final Q5Result? q5;

  ({String text, Tone tone, IconData icon}) _display() {
    final status = task.status;
    if (!task.type.isQ5Task ||
        (status != TaskStatus.notEvaluated && status != TaskStatus.succeeded)) {
      return (
        text: taskResultText(task),
        tone: taskStatusTone(status),
        icon: taskStatusIcon(status),
      );
    }

    final measured = task.type == ScreeningTaskType.trailMakingB
        ? tmt != null
        : recall != null;
    if (!measured) {
      return (
        text: taskStatusText(TaskStatus.notEvaluated),
        tone: Tone.neutral,
        icon: taskStatusIcon(TaskStatus.notEvaluated),
      );
    }

    if (task.type == ScreeningTaskType.trailMakingB &&
        tmt?.earlyTerminated == true) {
      return (text: '조기 종료', tone: Tone.info, icon: Icons.info_outline_rounded);
    }
    if (q5?.referenceOnly == true) {
      return (
        text: '통합 분석 완료',
        tone: Tone.info,
        icon: Icons.info_outline_rounded,
      );
    }
    if (tmt == null || recall == null || q5?.reason == 'missing_task') {
      return (
        text: '측정 완료 · 통합 분석 미완료',
        tone: Tone.info,
        icon: Icons.info_outline_rounded,
      );
    }
    if (q5?.followUpSuggested != null) {
      return (
        text: modelAnalysisComplete,
        tone: taskStatusTone(TaskStatus.succeeded),
        icon: taskStatusIcon(TaskStatus.succeeded),
      );
    }
    if (q5?.failed == true) {
      return (
        text: '통합 분석 실패',
        tone: taskStatusTone(TaskStatus.failed),
        icon: taskStatusIcon(TaskStatus.failed),
      );
    }
    if (q5?.reason == 'missing_required_field') {
      return (
        text: taskStatusText(TaskStatus.insufficientData),
        tone: taskStatusTone(TaskStatus.insufficientData),
        icon: taskStatusIcon(TaskStatus.insufficientData),
      );
    }
    final analysisStatus = q5?.reason == 'disabled'
        ? '통합 분석 미실시'
        : '통합 분석 결과 없음';
    return (
      text: '측정 완료 · $analysisStatus',
      tone: Tone.info,
      icon: Icons.info_outline_rounded,
    );
  }

  /// 검사별 줄 아래에 보여 줄 실제 값(앱이 잰 값·모델 점수). '참고' 같은 말은
  /// 붙이지 않는다(2026-11-30 사용자 요청).
  String? _taskValue() {
    final tmt = this.tmt;
    final recall = this.recall;
    if (task.status == TaskStatus.skipped) return null;
    if (task.type == ScreeningTaskType.trailMakingB && tmt != null) {
      final time = tmt.timedOut
          ? '5분 안에 다 잇지 못했어요'
          : formatSeconds(tmt.elapsedMs);
      return '$time · 순서 실수 ${tmt.commissionErrors}번';
    }
    if (task.type == ScreeningTaskType.delayedRecall && recall != null) {
      return '바로 ${recall.immediateCorrect}개 · 나중에 ${recall.delayedCorrect}개 (10개 중)';
    }
    if (task.isModelResult &&
        task.status == TaskStatus.succeeded &&
        task.scoringSystem == 'nhats_cdt_0_5' &&
        task.rawScore != null) {
      return '점수 ${task.rawScore!.round()} / ${(task.maxScore ?? 5).round()}점';
    }
    if (task.isModelResult &&
        task.status == TaskStatus.succeeded &&
        (task.scoringSystem?.startsWith('p2_voice') ?? false) &&
        task.rawScore != null) {
      return 'MCI 가능성 ${task.rawScore!.toStringAsFixed(2)} (0–1)';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final display = _display();
    return StatusBadge(
      '${taskNames[task.type]} · ${display.text}',
      icon: display.icon,
      tone: display.tone,
      detail: _taskValue(),
    );
  }
}

class PairedResultCard extends StatelessWidget {
  const PairedResultCard({
    super.key,
    required this.tmt,
    required this.recall,
    required this.result,
  });

  final TmtBInput? tmt;
  final RecallInput? recall;
  final Q5Result? result;

  @override
  Widget build(BuildContext context) {
    final tmt = this.tmt;
    final recall = this.recall;
    final groups = [
      if (tmt != null)
        _measurementGroup(context, '선 잇기 검사', [
          ValueTile(
            label: tmt.earlyTerminated ? '실제 수행시간' : '걸린 시간',
            value: tmt.timedOut ? '시간 초과' : formatSeconds(tmt.elapsedMs),
            icon: Icons.timer_outlined,
          ),
          ValueTile(
            label: '순서 실수',
            value: '${tmt.commissionErrors}번',
            icon: Icons.swap_horiz_rounded,
            tone: Tone.neutral,
          ),
          ValueTile(
            label: '잇지 못한 동그라미',
            value: '${tmt.omissionErrors}개',
            icon: Icons.radio_button_unchecked,
            tone: Tone.neutral,
          ),
        ]),
      if (recall != null)
        _measurementGroup(context, '$wordRecallName 검사', [
          ValueTile(
            label: '바로 떠올린 단어',
            value: '${recall.immediateCorrect} / 10',
            icon: Icons.lightbulb_outline_rounded,
          ),
          ValueTile(
            label: '나중에 떠올린 단어',
            value: '${recall.delayedCorrect} / 10',
            icon: Icons.psychology_alt_outlined,
            tone: Tone.neutral,
          ),
        ]),
    ];
    return SectionCard(
      title: '선 잇기와 $wordRecallName 결과',
      icon: Icons.timeline_rounded,
      children: [
        if (groups.length == 1)
          groups.single
        else if (groups.length == 2)
          LayoutBuilder(
            builder: (context, constraints) {
              // Keep room for tile labels and values as system text grows.
              final minWidth = MediaQuery.textScalerOf(context).scale(264);
              if (constraints.maxWidth < minWidth) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: groups,
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppGap.m,
                children: [for (final group in groups) Expanded(child: group)],
              );
            },
          ),
        if (tmt?.earlyTerminated == true) ...[
          const InfoNote(
            '선 잇기를 요청에 따라 일찍 마쳤어요.\n끝까지 하지 않아 결과는 참고용이에요.',
            icon: Icons.info_outline_rounded,
          ),
          if (result?.referenceOnly == true)
            const Text('통합 분석에는 최대 시간 점수인 300초를 적용했어요.'),
        ],
        Text(
          keepAll(
            pairedResultText(
              result,
              didTmt: tmt != null,
              didRecall: recall != null,
            ),
          ),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const InfoNote(
          '선별을 위한 참고 정보예요.\n의료적 진단을 대신하지 않아요.',
          icon: Icons.info_outline_rounded,
        ),
      ],
    );
  }

  Widget _measurementGroup(
    BuildContext context,
    String title,
    List<Widget> tiles,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: AppGap.s,
    children: [
      Text(keepAll(title), style: Theme.of(context).textTheme.titleMedium),
      ...tiles,
    ],
  );
}

IconData taskStatusIcon(TaskStatus? status) => switch (status) {
  TaskStatus.succeeded => Icons.check_circle_outline_rounded,
  TaskStatus.failed || TaskStatus.interrupted => Icons.error_outline_rounded,
  TaskStatus.insufficientData => Icons.report_gmailerrorred_rounded,
  TaskStatus.processing || TaskStatus.pending => Icons.hourglass_top_rounded,
  _ => Icons.remove_circle_outline_rounded,
};

Tone taskStatusTone(TaskStatus? status) => switch (status) {
  TaskStatus.succeeded => Tone.success,
  TaskStatus.failed || TaskStatus.interrupted => Tone.alert,
  TaskStatus.insufficientData => Tone.warning,
  TaskStatus.processing || TaskStatus.pending => Tone.info,
  _ => Tone.neutral,
};

IconData domainIcon(DomainResult domain) =>
    domain.status != DomainStatus.evaluated
    ? Icons.remove_circle_outline_rounded
    : switch (domain.level) {
        followUpLevel => Icons.priority_high_rounded,
        practiceLevel => Icons.fitness_center_rounded,
        noSignalLevel => Icons.check_circle_outline_rounded,
        _ => Icons.info_outline_rounded,
      };

Tone domainTone(DomainResult domain) => domain.status != DomainStatus.evaluated
    ? Tone.neutral
    : switch (domain.level) {
        followUpLevel => Tone.alert,
        practiceLevel => Tone.warning,
        noSignalLevel => Tone.success,
        _ => Tone.info,
      };

/// 사용자에게 보이는 설명 출처. AI가 쓴 글인지만 알린다(모델·입력 종류는 [guidelineSourceLabel]).
String guidelineUserLabel(Map<String, dynamic> guideline) =>
    guideline['provenance'] == 'llm' ? 'AI가 쓴 설명이에요' : '미리 준비한 예시 설명이에요';

String guidelineSourceLabel(Map<String, dynamic> guideline) {
  if (guideline['provenance'] == 'local') return '앱 안내 · LLM 생성 아님';
  if (guideline['provenance'] == 'mock' &&
      guideline['input_analysis_mode'] == 'mixed') {
    return '테스트용 안내 · 서버에서 작성';
  }
  if (guideline['provenance'] != 'llm') return '고정 데모 가이드라인 · LLM 생성 아님';
  const provider = 'Claude(AWS Bedrock)';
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
    this.icon,
  });
  final String label;
  final Widget page;
  final bool secondary;
  final IconData? icon;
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
          child: ButtonLabel(widget.label, icon: widget.icon),
        )
      : FilledButton(
          onPressed: _opening ? null : _open,
          child: ButtonLabel(widget.label, icon: widget.icon),
        );
}

/// 결과 맨 위 '한눈에 보기'. 영역 판정(rule)만 요약하고, 미평가를 정상으로 바꾸지 않는다.
class OverallSummary extends StatelessWidget {
  const OverallSummary({
    super.key,
    required this.result,
    this.explanationStopped = false,
  });

  /// 앱이 설명 기다리기를 멈췄으면(오류·90초 초과) '종합하고 있어요'를 보이지 않는다.
  final bool explanationStopped;
  final ScreeningResult result;
  @override
  Widget build(BuildContext context) {
    final evaluated = result.domains
        .where((d) => d.status == DomainStatus.evaluated)
        .toList();
    final levels = evaluated.map((d) => d.level).toSet();
    // MCI 선별 단계: LLM 이 모든 결과를 종합해 고른 1~3 단계와 이유 한 문장
    // (2026-11-28 이정연). 실제 분석 결과가 있을 때만 보인다.
    final guideline = result.guidelineStatus == 'succeeded'
        ? result.guideline
        : null;
    final mciLevel = result.hasModelResults
        ? switch (guideline?['mci_level']) {
            final int v when v >= 1 && v <= 3 => v,
            _ => null,
          }
        : null;
    final mciReason = (guideline?['mci_reason'] as String? ?? '').trim();
    final judging =
        result.hasModelResults &&
        result.guidelineStatus == 'pending' &&
        !explanationStopped;
    final (tone, icon, headline, mood) = mciLevel != null
        ? mciLevelDisplay[mciLevel]!
        : judging
        ? (
            Tone.neutral,
            Icons.hourglass_top_rounded,
            '말랑이가 결과를 종합하고 있어요',
            MascotMood.think,
          )
        : evaluated.isEmpty
        ? (
            Tone.neutral,
            Icons.help_outline_rounded,
            '판단할 수 있는 영역이 없어요',
            MascotMood.think,
          )
        : !result.hasModelResults
        ? (
            Tone.warning,
            Icons.science_outlined,
            '체험용 예시 결과예요',
            MascotMood.think,
          )
        : levels.contains(followUpLevel)
        ? (
            Tone.alert,
            Icons.priority_high_rounded,
            '추가 확인을 권하는 영역이 있어요',
            MascotMood.think,
          )
        : levels.contains(practiceLevel)
        ? (
            Tone.warning,
            Icons.fitness_center_rounded,
            '연습하면 좋은 영역이 있어요',
            MascotMood.happy,
          )
        : levels.contains(noSignalLevel)
        ? (
            Tone.success,
            Icons.check_circle_outline_rounded,
            '이번 검사에서 따로 권할 신호가 없어요',
            MascotMood.cheer,
          )
        : (
            Tone.neutral,
            Icons.help_outline_rounded,
            '판단할 수 있는 영역이 없어요',
            MascotMood.think,
          );
    final missing = result.domains.length - evaluated.length;
    return SectionCard(
      // 카드가 쪽 높이만큼 늘어나면 내용은 세로 가운데에.
      contentAlignment: MainAxisAlignment.center,
      children: [
        Row(
          children: [
            MalangMascot(size: 84, mood: mood),
            const SizedBox(width: AppGap.m),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ToneChip(
                    mciLevel != null ? 'MCI 선별 단계' : '한눈에 보기',
                    tone: tone,
                    icon: icon,
                  ),
                  const SizedBox(height: AppGap.s),
                  Text(
                    keepAll(headline),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ],
              ),
            ),
          ],
        ),
        // 단계를 가로 막대로(2026-11-30 사용자 요청). 판단 중에도 자리를 잡아 둔다.
        // 체험 모드는 단계를 판단하지 않으므로 표시 없는 막대와 안내만(가짜 단계 없음).
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppGap.xs),
          child: MciScale(level: mciLevel),
        ),
        if (!result.hasModelResults)
          const InfoNote(
            '체험 결과라 단계는 없어요.\n실제 검사에서는 단계가 나와요.',
            icon: Icons.science_outlined,
          ),
        if (mciLevel != null && mciReason.isNotEmpty)
          Text(keepAll(mciReason), style: Theme.of(context).textTheme.bodyLarge)
        else if (judging)
          InfoNote(
            '검사 결과를 모아 단계를 판단하고 있어요.\n잠시만 기다려 주세요.',
            icon: Icons.auto_awesome_outlined,
          ),
        Wrap(
          spacing: AppGap.s,
          runSpacing: AppGap.s,
          children: [
            ToneChip('평가 ${evaluated.length}개', icon: Icons.check_rounded),
            ToneChip(
              '미평가 $missing개',
              tone: Tone.neutral,
              icon: Icons.remove_rounded,
            ),
          ],
        ),
        Text(
          keepAll(
            '전체 ${result.domains.length}개 인지 영역 기준이에요.\n선별 참고용이며 의학적 진단이 아니에요.\n미평가 영역은 평가에 반영하지 않아요.',
          ),
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

/// MCI 선별 단계(LLM 종합 판정) → 결과 첫 화면 표시.
const mciLevelDisplay = {
  1: (
    Tone.success,
    Icons.check_circle_outline_rounded,
    '1단계 · 정상',
    MascotMood.cheer,
  ),
  2: (Tone.warning, Icons.visibility_outlined, '2단계 · 주의', MascotMood.think),
  3: (
    Tone.alert,
    Icons.priority_high_rounded,
    '3단계 · MCI 위험',
    MascotMood.think,
  ),
};

/// 가이드라인 요약 말풍선(말랑이가 설명).
class SpeechBubble extends StatelessWidget {
  const SpeechBubble({super.key, required this.text, this.title});
  final String text;
  final String? title;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          const MalangMascot(size: 48, mood: MascotMood.happy),
          const SizedBox(width: AppGap.m),
          // 제목은 한 줄: 좁은 화면에서 '음성검사/사'처럼 끊기지 않게 글자를 줄인다.
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                title ?? '말랑이의 한마디',
                maxLines: 1,
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(color: AppColors.primaryDeep),
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: AppGap.s),
      Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppGap.l,
          vertical: AppGap.m,
        ),
        decoration: BoxDecoration(
          color: AppColors.softer,
          border: Border.all(color: const Color(0xffe3dbff)),
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(6),
            topRight: Radius.circular(24),
            bottomLeft: Radius.circular(24),
            bottomRight: Radius.circular(24),
          ),
        ),
        child: Text(
          keepAll(text),
          // 본문 크기(18)로 통일(2026-11-30).
          style: Theme.of(context).textTheme.bodyLarge,
        ),
      ),
    ],
  );
}

/// 가이드라인의 소제목 묶음. 내용이 없으면 그리지 않는다.
class GuideSection extends StatelessWidget {
  const GuideSection({
    super.key,
    required this.title,
    required this.icon,
    required this.lines,
    this.compact = false,
  });
  final String title;
  final IconData icon;
  final List<String> lines;

  /// 쪽 나눔용: 소제목 대신 쪽 번호만(없으면 생략).
  final bool compact;
  @override
  Widget build(BuildContext context) {
    if (lines.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!compact)
          Row(
            children: [
              Icon(icon, size: 22, color: AppColors.primary),
              const SizedBox(width: 8),
              Text(title, style: Theme.of(context).textTheme.titleMedium),
            ],
          )
        else if (title.isNotEmpty)
          Align(
            alignment: Alignment.centerLeft,
            child: ToneChip(title, tone: Tone.neutral),
          ),
        const SizedBox(height: 6),
        for (final line in lines)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 11, right: 10),
                  child: CircleAvatar(
                    radius: 3,
                    backgroundColor: AppColors.primary,
                  ),
                ),
                Expanded(child: Text(line)),
              ],
            ),
          ),
      ],
    );
  }
}
