import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../features/programs/program_repository.dart';

import '../features/screening/data/mock_screening_module.dart';
import '../features/screening/domain/models.dart';
import '../features/screening/domain/screening_module.dart';
import '../features/screening/presentation/screening_controller.dart';
import '../features/screening/data/cdt_png_exporter.dart';
import '../features/screening/presentation/cdt_input_view.dart';
import '../features/screening/presentation/audio_capture_controller.dart';
import '../features/screening/presentation/audio_input_view.dart';
import '../features/screening/data/platform_audio.dart';
import 'copy.dart';

class MallangApp extends StatelessWidget {
  const MallangApp({
    super.key,
    this.moduleFactory,
    this.assets,
    this.cdtExporter = const PngCdtExporter(),
    this.audioFactory = createPlatformAudioController,
  });
  final CdtExporter cdtExporter;
  final AudioControllerFactory audioFactory;
  final ScreeningModule Function(MockScenario)? moduleFactory;
  final AssetBundle? assets;
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: '말랑뇌 만들기',
    builder: (context, child) =>
        DefaultAssetBundle(bundle: assets ?? rootBundle, child: child!),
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
      moduleFactory: moduleFactory,
      cdtExporter: cdtExporter,
      audioFactory: audioFactory,
    ),
  );
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.moduleFactory,
    required this.cdtExporter,
    this.audioFactory = createPlatformAudioController,
  });
  final AudioControllerFactory audioFactory;
  final CdtExporter cdtExporter;
  final ScreeningModule Function(MockScenario)? moduleFactory;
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
                ),
              ),
        child: const Text('검사 시작'),
      ),
      OutlinedButton(
        onPressed: _opening ? null : () => _open(const ProgramListScreen()),
        child: const Text('인지 활동 보기'),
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
  });
  final CdtExporter cdtExporter;
  final AudioControllerFactory audioFactory;
  final ScreeningModule Function(MockScenario)? moduleFactory;
  @override
  State<InstructionScreen> createState() => _InstructionScreenState();
}

class _InstructionScreenState extends State<InstructionScreen> {
  MockScenario _scenario = MockScenario.completed;
  bool _opening = false;
  Future<void> _start() async {
    if (_opening) return;
    setState(() => _opening = true);
    final module =
        widget.moduleFactory?.call(_scenario) ??
        MockScreeningModule(scenario: _scenario);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ScreeningFlow(
          module: module,
          cdtExporter: widget.cdtExporter,
          audioFactory: widget.audioFactory,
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
        '시계 그리기 → 그림 설명 → 의미 유창성',
        style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
      ),
      const Text(
        '조용하고 편안한 곳에서 안내를 읽어주세요. 시계 그림과 음성을 직접 수집합니다. 녹음 정지 후 확인·제출해주세요. 마이크 권한이 필요하며 서버 업로드 없이 고정된 예시로 분석합니다.',
      ),
      const Text('Demo protocol · 녹음 시간은 개발용 설정이며 임상 검사 시간·채점 기준은 미확정입니다.'),
      const Text(serviceNotice),
      const Text('개발용 시나리오 선택'),
      for (final scenario in MockScenario.values)
        OutlinedButton(
          onPressed: _opening
              ? null
              : () => setState(() => _scenario = scenario),
          child: Text(
            '${_scenario == scenario ? '✓ ' : ''}${scenarioNames[scenario]}',
          ),
        ),
      FilledButton(
        onPressed: _opening ? null : _start,
        child: const Text('데모 검사 시작'),
      ),
    ],
  );
}

class ScreeningFlow extends StatefulWidget {
  const ScreeningFlow({
    super.key,
    required this.module,
    this.cdtExporter = const PngCdtExporter(),
    this.audioFactory = createPlatformAudioController,
  });
  final CdtExporter cdtExporter;
  final AudioControllerFactory audioFactory;
  final ScreeningModule module;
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
              else
                AudioInputView(
                  key: ValueKey(attemptId),
                  controller: controller.audio!,
                  onSubmit: () => controller.submitAudio(attemptId!),
                  onRestart: () => controller.restartAudio(attemptId!),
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
              NavigationButton(
                label: '가이드라인 보기',
                page: GuidelineScreen(result: result),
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

class GuidelineScreen extends StatelessWidget {
  const GuidelineScreen({super.key, required this.result});
  final ScreeningResult result;
  @override
  Widget build(BuildContext context) {
    final guideline = result.guideline;
    return PageLayout(
      title: '가이드라인',
      children: [
        const Text(demoBanner),
        if (result.guidelineStatus != 'succeeded' || guideline == null)
          const Text('예시 가이드라인을 불러오지 못했습니다. 검사별 상태와 영역별 결과는 유지됩니다.'),
        if (result.guidelineStatus == 'succeeded' && guideline != null) ...[
          Text(guideline['overall_summary'] as String),
          for (final item in guideline['domain_guidance'] as List)
            Text('${domainNames[item['domain_id']]} · ${item['text']}'),
          for (final item in guideline['limitations'] as List)
            Text(item as String),
          for (final item in guideline['next_steps'] as List)
            Text(item as String),
        ],
        const Text(serviceNotice),
        const NavigationButton(label: '프로그램 목록 보기', page: ProgramListScreen()),
      ],
    );
  }
}

class ProgramListScreen extends StatefulWidget {
  const ProgramListScreen({super.key});
  @override
  State<ProgramListScreen> createState() => _ProgramListScreenState();
}

class _ProgramListScreenState extends State<ProgramListScreen> {
  Future<List<Map<String, dynamic>>>? _programs;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _programs ??= MockProgramRepository(DefaultAssetBundle.of(context)).load();
  }

  @override
  Widget build(BuildContext context) => PageLayout(
    title: '인지 프로그램 목록',
    children: [
      const Text(demoBanner),
      const Text('자체 데모 활동 예시입니다. 실제 게임 실행은 후속 단계에서 제공합니다.'),
      FutureBuilder<List<Map<String, dynamic>>>(
        future: _programs,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Text('활동 목록을 불러오지 못했습니다. 화면을 다시 열어주세요.');
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          return Column(
            children: [
              for (final p in snapshot.data!)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          p['title'] as String,
                          style: const TextStyle(fontSize: 24),
                        ),
                        Text(
                          (p['domain_ids'] as List)
                              .map((id) => domainNames[id])
                              .join(' · '),
                        ),
                        Text(p['instructions'] as String),
                        Text('난이도: ${p['difficulty']} · 예상 시간: 미정'),
                        Text('안내 이유: ${p['recommendation_reason']}'),
                        const Text('실행 준비 중'),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
      TextButton(
        onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
        child: const Text('홈으로'),
      ),
    ],
  );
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
