import 'dart:async';

import 'package:flutter/material.dart';

import '../screening/domain/models.dart';
import '../screening/domain/screening_plan.dart';
import 'program_content.dart';
import 'program_journey.dart';
import 'program_repository.dart';

class ProgramJourneyScreen extends StatefulWidget {
  const ProgramJourneyScreen({
    super.key,
    this.repository,
    this.result,
    this.clock,
  });
  final ProgramRepository? repository;
  final ScreeningResult? result;
  final MonotonicClock? clock;
  @override
  State<ProgramJourneyScreen> createState() => _ProgramJourneyScreenState();
}

class _ProgramJourneyScreenState extends State<ProgramJourneyScreen>
    with WidgetsBindingObserver {
  Future<ProgramJourneyPlan>? _plan;
  late ProgramRepository _repository;
  ProgramJourneyController? _controller;
  final _recall = TextEditingController();
  Timer? _timer;
  bool _asking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _repository =
        widget.repository ??
        MockProgramRepository(DefaultAssetBundle.of(context));
    _plan ??= _load();
  }

  Future<ProgramJourneyPlan> _load() async =>
      ProgramJourneyPlan.compose(await _repository.load(), widget.result);

  void _start(ProgramJourneyPlan plan) {
    if (_controller?.stage == JourneyStage.active ||
        _controller?.stage == JourneyStage.feedback) {
      return;
    }
    _controller ??= ProgramJourneyController(plan, clock: widget.clock)
      ..addListener(_changed);
    _recall.clear();
    _controller!.start();
    _timer?.cancel();
    _timer = Timer.periodic(
      const Duration(milliseconds: 50),
      (_) => _controller?.tick(),
    );
  }

  void _changed() {
    if (!mounted) return;
    if (_controller!.stage == JourneyStage.interrupted ||
        _controller!.stage == JourneyStage.completed) {
      _timer?.cancel();
    }
    setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _controller?.interrupt();
      _recall.clear();
    }
  }

  Future<void> _leave() async {
    if (_asking) return;
    final active =
        _controller?.stage == JourneyStage.active ||
        _controller?.stage == JourneyStage.feedback;
    if (active) {
      _asking = true;
      final leave = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('활동을 중단할까요?'),
          content: const Text('현재 회차를 종료합니다. 다시 시작하면 새로운 회차로 진행합니다.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('계속 활동'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('활동 중단'),
            ),
          ],
        ),
      );
      _asking = false;
      if (leave != true || !mounted) return;
      _controller?.interrupt();
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _controller?.removeListener(_changed);
    _controller?.dispose();
    _recall.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _leave();
    },
    child: Scaffold(
      appBar: AppBar(
        title: const Text('인지 건강 프로그램'),
        leading: IconButton(
          onPressed: _leave,
          icon: const Icon(Icons.arrow_back),
          tooltip: '활동 나가기',
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: FutureBuilder<ProgramJourneyPlan>(
                future: _plan,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Column(
                      children: [
                        const Text('프로그램을 준비하지 못했습니다. 지원하는 활동과 연결 상태를 확인해주세요.'),
                        OutlinedButton(
                          onPressed: () => setState(() {
                            _plan = _load();
                          }),
                          child: const Text('다시 불러오기'),
                        ),
                      ],
                    );
                  }
                  if (!snapshot.hasData) {
                    return const CircularProgressIndicator();
                  }
                  final plan = snapshot.data!;
                  final c = _controller;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('자체 한국어 데모 활동 · 임상 검사나 치료가 아닙니다.'),
                      const SizedBox(height: 20),
                      if (c == null) ...[
                        const Text('오늘의 인지 활동', style: TextStyle(fontSize: 28)),
                        Text(
                          '${plan.items.length}개의 짧은 활동을 차례로 함께 진행합니다. 종류를 따로 선택할 필요가 없습니다.',
                        ),
                        Text(
                          widget.result == null ? '기본 순서로 다양한 활동을 경험합니다.' : '데모 결과의 추천을 참고해 활동 순서를 구성했습니다. 개인의 실제 인지 능력을 평가한 추천은 아닙니다.',
                        ),
                        const SizedBox(height: 20),
                        FilledButton(
                          onPressed: () => _start(plan),
                          child: const Text('시작!'),
                        ),
                      ] else if (c.stage == JourneyStage.completed) ...[
                        const Text('오늘 활동 완료', style: TextStyle(fontSize: 28)),
                        Text('${c.responses.length}개 활동에 응답했습니다.'),
                        const Text(
                          '활동 기록은 선별검사 점수에 합산하지 않습니다. 서로 다른 활동의 정답률과 시간을 하나의 인지 점수로 계산하지 않습니다.',
                        ),
                        FilledButton(
                          onPressed: () => _start(plan),
                          child: const Text('새 회차 시작'),
                        ),
                      ] else if (c.stage == JourneyStage.interrupted) ...[
                        const Text('활동이 중단되었습니다. 이번 회차는 완료로 처리하지 않습니다.'),
                        FilledButton(
                          onPressed: () => _start(plan),
                          child: const Text('처음부터 다시'),
                        ),
                      ] else ...[
                        LinearProgressIndicator(value: c.progress),
                        Text('활동 ${c.index + 1} / ${plan.items.length}'),
                        const SizedBox(height: 20),
                        ..._activity(c),
                      ],
                      const SizedBox(height: 24),
                      TextButton(onPressed: _leave, child: const Text('돌아가기')),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    ),
  );

  List<Widget> _activity(ProgramJourneyController c) {
    final item = c.current;
    final id = item.id;
    if (c.stage == JourneyStage.feedback) {
      final response = c.responses.last;
      return [
        Text(
          response.correct == true ? '잘했어요!' : '응답을 기록했습니다.',
          style: const TextStyle(fontSize: 26),
        ),
        if (item.kind == ActivityKind.choice)
          Text('정답: ${item.choices[item.answer]}'),
        if (item.kind == ActivityKind.memory)
          Text(
            '떠올린 단어: ${response.recalledCount} / ${activityMemoryWords.length}개',
          ),
        if (item.kind == ActivityKind.reaction)
          Text(
            response.timedOut
                ? '이번에는 반응 시간이 기록되지 않았습니다.'
                : '반응 시간: ${response.reactionMs} ms · 기기와 화면 갱신의 영향을 받습니다.',
          ),
        FilledButton(
          onPressed: () {
            _recall.clear();
            c.next(id);
          },
          child: Text(c.index == c.plan.items.length - 1 ? '활동 마치기' : '다음 활동'),
        ),
      ];
    }
    return [
      Text(item.prompt, style: const TextStyle(fontSize: 24)),
      const SizedBox(height: 20),
      if (item.kind == ActivityKind.choice) ...[
        if (item.stimulus.isNotEmpty)
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              item.stimulus,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 36,
                fontFamily: item.grid ? 'monospace' : null,
                color: item.inkColor == null ? null : Color(item.inkColor!),
              ),
            ),
          ),
        for (var i = 0; i < item.choices.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: OutlinedButton(
              onPressed: () => c.choose(id, i),
              child: Text(
                item.choices[i],
                style: TextStyle(
                  fontSize: item.grid ? 28 : 20,
                  fontFamily: item.grid ? 'monospace' : null,
                ),
              ),
            ),
          ),
      ],
      if (item.kind == ActivityKind.memory &&
          c.memoryPhase == MemoryPhase.learning) ...[
        const Text('단어를 살펴본 뒤 준비되면 가려주세요. 시간 제한이 없는 데모 학습입니다.'),
        Text(
          activityMemoryWords.join(' · '),
          style: const TextStyle(fontSize: 28),
        ),
        FilledButton(
          onPressed: () => c.beginRecall(id),
          child: const Text('단어 가리기'),
        ),
      ],
      if (item.kind == ActivityKind.memory &&
          c.memoryPhase == MemoryPhase.recall) ...[
        TextField(
          controller: _recall,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: '기억한 단어',
            hintText: '공백이나 쉼표로 구분하세요',
          ),
        ),
        FilledButton(
          onPressed: () {
            c.recall(id, _recall.text);
            _recall.clear();
          },
          child: const Text('회상 완료'),
        ),
      ],
      if (item.kind == ActivityKind.reaction) ...[
        const Text('데모 설정: 시작 후 대기, 초록 원 표시 후 10초 이내 반응. 임상 기준이 아닙니다.'),
        if (c.earlyTaps > 0) const Text('초록 원이 보이기 전에 눌렀어요. 다시 시작해주세요.'),
        if (c.reactionPhase == ReactionPhase.ready)
          FilledButton(
            onPressed: () => c.startReaction(id),
            child: const Text('준비 시작'),
          )
        else ...[
          Text(
            c.reactionPhase == ReactionPhase.signal ? '●' : '기다려주세요',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 48,
              color: c.reactionPhase == ReactionPhase.signal
                  ? const Color(0xff17833a)
                  : null,
            ),
          ),
          FilledButton(onPressed: () => c.react(id), child: const Text('반응')),
        ],
      ],
    ];
  }
}
