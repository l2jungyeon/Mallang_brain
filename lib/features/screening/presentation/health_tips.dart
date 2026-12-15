import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/design.dart';

/// 결과를 기다리는 동안 보여 주는 뇌 건강 생활 습관 팁(2026-11-30 사용자 요청:
/// '결과 분석 중' 화면이 지루하지 않게).
///
/// 근거: 보건복지부·중앙치매센터 '치매예방수칙 3·3·3'(3권·3금·3행),
/// WHO(2019) 인지 저하·치매 위험 감소 지침, Lancet 치매 위원회(2024)의 조절 가능한
/// 위험 요인(청력·시력·우울). 진단·효과 보장 표현은 쓰지 않는다.
/// 제목·설명 모두 360dp 폰에서 한 줄(test/health_tips_test.dart 가 실제 글꼴로 확인).
class HealthTip {
  const HealthTip(this.icon, this.title, this.text);
  final IconData icon;
  final String title;
  final String text;
}

const healthTips = [
  HealthTip(Icons.directions_walk_rounded, '일주일에 3번 걸어요', '몸을 움직이면 뇌에도 좋아요.'),
  HealthTip(Icons.set_meal_outlined, '골고루 챙겨 먹어요', '생선·채소·과일을 골고루 드세요.'),
  HealthTip(Icons.menu_book_rounded, '읽고 쓰기를 즐겨요', '신문 읽기, 일기 쓰기가 좋아요.'),
  HealthTip(Icons.no_drinks_outlined, '술은 적게 마셔요', '한 번에 많이 마시지 않아요.'),
  HealthTip(Icons.smoke_free_rounded, '담배는 피우지 않아요', '지금 끊어도 늦지 않아요.'),
  HealthTip(Icons.sports_motorsports_outlined, '머리를 조심해요', '자전거를 탈 때는 헬멧을 써요.'),
  HealthTip(Icons.monitor_heart_outlined, '혈압·혈당을 챙겨요', '콜레스테롤도 꾸준히 확인해요.'),
  HealthTip(Icons.groups_rounded, '사람들과 자주 만나요', '가족·친구와 자주 연락해요.'),
  HealthTip(
    Icons.event_available_rounded,
    '60세부터 해마다 검사받아요',
    '치매안심센터에서 무료로 받아요.',
  ),
  HealthTip(Icons.hearing_rounded, '잘 들리는지 확인해요', '청력은 뇌 건강과도 관련 있어요.'),
  HealthTip(Icons.visibility_outlined, '눈 검진도 챙겨요', '잘 보여야 활동도 즐거워요.'),
  HealthTip(
    Icons.sentiment_satisfied_alt_rounded,
    '마음 건강도 챙겨요',
    '우울함이 오래가면 상담을 받아요.',
  ),
];

/// 팁을 [interval] 마다 바꿔 보여 주는 카드. 누르면 바로 다음 팁.
/// 팁이 바뀌어도 카드 높이는 그대로다(가장 긴 팁의 자리를 잡아 둔다).
class HealthTipCard extends StatefulWidget {
  const HealthTipCard({
    super.key,
    this.tips = healthTips,
    this.interval = const Duration(seconds: 8),
    this.initialIndex,
  });
  final List<HealthTip> tips;
  final Duration interval;

  /// 첫 팁. 없으면 무작위(검사할 때마다 다른 팁부터).
  final int? initialIndex;

  @override
  State<HealthTipCard> createState() => _HealthTipCardState();
}

class _HealthTipCardState extends State<HealthTipCard> {
  late int _index =
      (widget.initialIndex ?? math.Random().nextInt(widget.tips.length)) %
      widget.tips.length;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  /// 누르면 바로 넘기고 시간을 처음부터 다시 잰다(넘기자마자 또 바뀌지 않게).
  void _schedule() {
    _timer?.cancel();
    _timer = Timer.periodic(widget.interval, (_) => _advance());
  }

  void _advance() {
    if (!mounted) return;
    setState(() => _index = (_index + 1) % widget.tips.length);
  }

  void _next() {
    _advance();
    _schedule();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final tip = widget.tips[_index];
    // 앱 보라 디자인(2026-11-30 사용자 요청): 연보라 바탕·보라 테두리, 번호 없이.
    return Material(
      color: AppColors.softer,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        key: const ValueKey('health_tip_card'),
        borderRadius: BorderRadius.circular(22),
        onTap: _next,
        child: Ink(
          padding: const EdgeInsets.fromLTRB(
            AppGap.l,
            AppGap.l,
            AppGap.l,
            AppGap.xs,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0xffddd4ff), width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Align(
                alignment: Alignment.centerLeft,
                child: ToneChip(
                  '말랑뇌 만들기 꿀팁',
                  icon: Icons.tips_and_updates_rounded,
                  tone: Tone.info,
                ),
              ),
              const SizedBox(height: AppGap.m),
              // 바뀔 때 부드럽게. 글자 자리는 가장 긴 팁 기준이라 높이가 그대로다.
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: Semantics(
                  key: ValueKey(_index),
                  liveRegion: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Icon(
                              tip.icon,
                              size: 24,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(width: AppGap.s),
                          Expanded(
                            child: StableText(
                              keepAll(tip.title),
                              candidates: [
                                for (final t in widget.tips) keepAll(t.title),
                              ],
                              style: theme.titleMedium,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppGap.xs),
                      StableText(
                        keepAll(tip.text),
                        candidates: [
                          for (final t in widget.tips) keepAll(t.text),
                        ],
                        style: theme.bodyLarge,
                      ),
                    ],
                  ),
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: _next,
                  iconAlignment: IconAlignment.end,
                  icon: const Icon(Icons.chevron_right_rounded),
                  label: const Text('다음 꿀팁'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
