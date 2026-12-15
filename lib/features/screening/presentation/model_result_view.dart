import 'package:flutter/material.dart';

import '../../../app/app_config.dart' show showDevInfo;
import '../../../app/design.dart';
import '../domain/models.dart';

/// Shows what a real server analyzer returned for one task. Scores are
/// screening aids, never a diagnosis; speech scores have no Korean cut-off.
class ModelTaskDetail extends StatelessWidget {
  const ModelTaskDetail({super.key, required this.result});
  final TaskResult result;

  bool get _speech => result.scoringSystem?.startsWith('p2_voice') ?? false;

  @override
  Widget build(BuildContext context) {
    final score = result.rawScore;
    final max = result.maxScore;
    // 음성 결과가 나왔으면 한계 문구 목록은 보여 주지 않는다(2026-11-28 이정연:
    // 보기 불편함). 한계는 '꼭 알아 두세요' 쪽에 모아 둔다. 점수를 못 냈을 때는
    // 이유를 알려야 하므로 그대로 보여 준다.
    final hideNotes = _speech && result.status == TaskStatus.succeeded;
    final notes = [
      if (!hideNotes)
        for (final flag in result.qualityFlags)
          if (qualityFlagNotes[flag] != null) qualityFlagNotes[flag]!,
    ];
    return Padding(
      padding: const EdgeInsets.only(left: 8, top: 4, bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (result.status == TaskStatus.succeeded && score != null) ...[
            Text(
              _speech
                  ? 'MCI 가능성 ${score.toStringAsFixed(2)} (0–1)'
                  : '점수 ${_fmt(score)}${max == null ? '' : ' / ${_fmt(max)}점'}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (max != null && max > 0) ...[
              const SizedBox(height: AppGap.s),
              LinearProgressIndicator(
                value: (score / max).clamp(0, 1).toDouble(),
                minHeight: 8,
                borderRadius: BorderRadius.circular(4),
                semanticsLabel: '점수',
              ),
            ],
            const SizedBox(height: AppGap.s),
            if (result.scoringSystem == 'nhats_cdt_0_5')
              Text(keepAll('0~5점으로 매긴 점수예요.\n높을수록 잘 그린 시계예요.')),
          ] else if (result.status == TaskStatus.insufficientData)
            Text(keepAll('내용이 부족해 점수를 내지 않았어요.\n다음에 다시 해 보세요.'))
          else if (result.status == TaskStatus.failed)
            Text(keepAll('이 검사는 분석하지 못했어요.\n결과가 없다고 정상은 아니에요.')),
          // 음성은 핵심 한 줄만(2026-11-28 이정연). 녹음 길이·쉼은 개발 정보로만.
          if (_speech && showDevInfo) ..._timing(result.metrics),
          if (notes.isNotEmpty) ...[
            const SizedBox(height: AppGap.s),
            for (final note in notes)
              Text(
                keepAll('· $note'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
          if (showDevInfo && result.modelVersion != null)
            Text(
              '[개발] 모델 ${result.modelVersion}',
              style: const TextStyle(fontSize: AppType.small),
            ),
        ],
      ),
    );
  }

  static String _fmt(num v) =>
      v == v.roundToDouble() ? '${v.toInt()}' : v.toStringAsFixed(2);

  static List<Widget> _timing(Map<String, dynamic> metrics) {
    final f = metrics['timing_features'];
    if (f is! Map) return const [];
    final dur = f['dur'], ratio = f['speech_ratio'], pauses = f['n_pause_long'];
    if (dur is! num || ratio is! num || pauses is! num) return const [];
    return [
      const SizedBox(height: AppGap.s),
      Text(
        keepAll(
          '녹음 ${dur.round()}초 · 말한 시간 ${(ratio * 100).round()}% · 0.5초 이상 쉼 ${pauses.round()}회',
        ),
        style: const TextStyle(fontSize: AppType.small),
      ),
      ..._signal(metrics['signal_check']),
    ];
  }

  /// Model VAD treats frames within 25 dB of the loudest 5 % as speech, so a
  /// smaller speech-to-background gap means pauses cannot be detected.
  static List<Widget> _signal(Object? check) {
    if (!showDevInfo || check is! Map) return const [];
    final range = check['dynamic_range_db'];
    final speech = check['speech_level_dbfs'];
    final floor = check['noise_floor_dbfs'];
    if (range is! num || speech is! num || floor is! num) return const [];
    return [
      Text(
        '[개발] 음량 진단 · 말소리 ${speech.round()} dBFS · 배경 ${floor.round()} dBFS · 차이 ${range.round()} dB'
        '${range < 25 ? ' (25 dB 이상이어야 쉼을 구분합니다)' : ''}',
        style: const TextStyle(fontSize: AppType.small),
      ),
    ];
  }
}

/// 서버 quality_flags → 사용자에게 보이는 한계 문구. 기술 용어 없이 쓴다
/// (2026-11-25 사용자 요청: 사용자가 몰라도 되는 유지보수용 문구 정리).
const qualityFlagNotes = {
  'research_model_not_diagnostic': '연구 단계의 분석이에요 · 진단이 아니에요',
  'positive_class_mci_or_dementia': '치매일 확률이 아니라, 기억력이 떨어진 분들과 얼마나 비슷한지예요',
  'trained_on_english_speakers': '영어로 말한 녹음으로 만든 분석이라 한국어에서는 정확도가 다를 수 있어요',
  'threshold_not_calibrated_for_korean': '한국어 기준이 아직 없어 정상·위험을 나누지 않아요',
  'single_task_estimate': '이 검사 하나만 보고 낸 값이에요',
  'different_picture_stimulus': '분석을 만들 때와 다른 그림으로 검사했어요',
  'fluency_not_60s': '녹음이 60초가 아니어서 점수를 내지 않았어요',
  'fluency_too_short': '녹음이 15초보다 짧아 점수를 내지 않았어요',
  'fluency_shorter_than_60s': '60초보다 짧게 녹음해서 참고 정도가 낮아요',
  'noise_reduction_applied': '주변 소리를 줄인 뒤 분석했어요',
  'transcript_unavailable': '말한 내용을 알아듣지 못해 내용 확인은 빠졌어요',
  'recording_too_short': '녹음이 짧아 정확도가 낮아요',
  'background_noise_too_high':
      '주변 소리가 커서 말과 쉬는 틈을 구분하지 못했어요 · 조용한 곳에서 다시 녹음해 주세요',
  'near_silent_recording': '녹음에 소리가 거의 없어요 · 마이크를 확인해 주세요',
  'insufficient_speech': '말소리가 충분히 녹음되지 않았어요',
  'too_few_speech_segments': '말한 부분이 너무 적어요',
  'trained_on_paper_scans': '종이에 그린 시계로 만든 분석이라 휴대폰 그림에서는 정확도가 다를 수 있어요',
  'blank_drawing': '그림이 비어 있어요',
  'motor_check_failed': '판정 보류 · 그리기 전 손가락 연습이 어려워 점수를 매기지 않았어요',
  'smoothing_applied': '손 떨림 보정을 켜고 그렸어요',
  'analyzer_error': '분석 중에 문제가 생겼어요',
};
