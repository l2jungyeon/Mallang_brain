import 'package:flutter/material.dart';

import '../../../app/design.dart';

/// MCI 선별 단계(1 정상 · 2 주의 · 3 MCI 위험)를 가로 막대로 보여 준다
/// (2026-11-30 사용자 요청: 단계를 수평선으로 도식화해 한눈에).
///
/// 지금 단계는 색만이 아니라 위쪽 화살표(▼)·진한 막대·굵은 이름으로 함께
/// 구분한다(2026-11-30 사용자 요청: '지금' 글자와 단계 번호 없이 화살표·이름만). [level] 이 없으면(말랑이가 아직 판단 중) 세 칸을 흐리게만 그려,
/// 단계가 도착해도 자리가 움직이지 않는다.
class MciScale extends StatelessWidget {
  const MciScale({super.key, this.level});

  /// 1~3. null 이면 판단 전.
  final int? level;

  static const steps = [
    (1, '정상', Tone.success),
    (2, '주의', Tone.warning),
    (3, 'MCI 위험', Tone.alert),
  ];

  @override
  Widget build(BuildContext context) {
    final current = level;
    final label = current == null
        ? 'MCI 선별 단계 판단 중'
        : 'MCI 선별 단계 3단계 중 $current단계, ${steps[current - 1].$2}';
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (n, name, tone) in steps) ...[
            if (n > 1) const SizedBox(width: AppGap.xs),
            Expanded(
              child: _Step(
                number: n,
                name: name,
                tone: tone,
                active: n == current,
                first: n == 1,
                last: n == steps.length,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.number,
    required this.name,
    required this.tone,
    required this.active,
    required this.first,
    required this.last,
  });
  final int number;
  final String name;
  final Tone tone;
  final bool active, first, last;

  @override
  Widget build(BuildContext context) {
    const end = Radius.circular(8);
    return Column(
      children: [
        // 지금 단계 표시. 자리는 늘 잡아 두어 단계가 바뀌어도 막대 위치가 같다.
        SizedBox(
          height: 26,
          child: active
              ? Icon(
                  Icons.arrow_drop_down_rounded,
                  key: const ValueKey('mci_scale_marker'),
                  size: 34,
                  color: tone.foreground,
                )
              : null,
        ),
        Container(
          height: active ? 16 : 10,
          margin: EdgeInsets.symmetric(vertical: active ? 0 : 3),
          decoration: BoxDecoration(
            color: active
                ? tone.foreground
                : tone.foreground.withValues(alpha: 0.22),
            borderRadius: BorderRadius.horizontal(
              left: first ? end : const Radius.circular(3),
              right: last ? end : const Radius.circular(3),
            ),
          ),
        ),
        const SizedBox(height: AppGap.s),
        Text(
          name,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppType.label(active ? tone.foreground : AppColors.muted)
              .copyWith(fontWeight: active ? FontWeight.w800 : FontWeight.w500),
        ),
      ],
    );
  }
}
