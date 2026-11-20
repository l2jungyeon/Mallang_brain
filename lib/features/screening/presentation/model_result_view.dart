import 'package:flutter/material.dart';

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
    final notes = [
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
                  ? '말하기 패턴 지수 ${score.toStringAsFixed(2)} (0–1)'
                  : '모델 점수 ${_fmt(score)}${max == null ? '' : ' / ${_fmt(max)}'}',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            if (max != null && max > 0) ...[
              const SizedBox(height: 6),
              LinearProgressIndicator(
                value: (score / max).clamp(0, 1).toDouble(),
                minHeight: 8,
                borderRadius: BorderRadius.circular(4),
                semanticsLabel: '모델 점수',
              ),
            ],
            const SizedBox(height: 6),
            if (_speech)
              const Text(
                '높을수록 학습 데이터의 경도인지장애·치매 참가자와 비슷한 말하기·쉬기 패턴입니다. '
                '치매 확률이 아니며, 한국어 기준선이 없어 정상·위험을 판정하지 않습니다.',
              ),
            if (result.scoringSystem == 'nhats_cdt_0_5')
              const Text('NHATS 시계 그리기 채점(0–5)을 예측한 값입니다. 높을수록 잘 그린 시계입니다.'),
          ] else if (result.status == TaskStatus.insufficientData)
            const Text('녹음·입력에서 분석할 내용이 충분하지 않아 점수를 내지 않았습니다. 재검사를 권합니다.')
          else if (result.status == TaskStatus.failed)
            const Text('모델 분석을 완료하지 못했습니다. 결과를 정상으로 간주하지 않습니다.'),
          if (_speech) ..._timing(result.metrics),
          if (notes.isNotEmpty) ...[
            const SizedBox(height: 6),
            for (final note in notes)
              Text('· $note', style: const TextStyle(fontSize: 14)),
          ],
          if (result.modelVersion != null)
            Text(
              '모델 ${result.modelVersion}',
              style: const TextStyle(fontSize: 12, color: AppColors.ink),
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
      const SizedBox(height: 6),
      Text(
        '녹음 ${dur.round()}초 · 말한 시간 ${(ratio * 100).round()}% · 0.5초 이상 쉼 ${pauses.round()}회',
        style: const TextStyle(fontSize: 14),
      ),
      ..._signal(metrics['signal_check']),
    ];
  }

  /// Model VAD treats frames within 25 dB of the loudest 5 % as speech, so a
  /// smaller speech-to-background gap means pauses cannot be detected.
  static List<Widget> _signal(Object? check) {
    if (check is! Map) return const [];
    final range = check['dynamic_range_db'];
    final speech = check['speech_level_dbfs'];
    final floor = check['noise_floor_dbfs'];
    if (range is! num || speech is! num || floor is! num) return const [];
    return [
      Text(
        '음량 진단 · 말소리 ${speech.round()} dBFS · 배경 ${floor.round()} dBFS · 차이 ${range.round()} dB'
        '${range < 25 ? ' (25 dB 이상이어야 쉼을 구분합니다)' : ''}',
        style: const TextStyle(fontSize: 14),
      ),
    ];
  }
}

const qualityFlagNotes = {
  'research_model_not_diagnostic': '연구용 모델 결과 · 진단 아님',
  'positive_class_mci_or_dementia': '치매 확률이 아니라 경도인지장애·치매 참가자 집단과의 유사도입니다',
  'trained_on_english_speakers': '영국 영어 화자(평균 72세)로 학습한 모델입니다',
  'threshold_not_calibrated_for_korean': '한국어 기준선 미보정 · 정상/위험 경계 없음',
  'single_task_estimate': '이 검사 하나만으로 낸 값입니다',
  'different_picture_stimulus': '학습 때와 다른 그림을 사용했습니다',
  'fluency_not_60s': '의미 유창성 녹음이 60초가 아니어서 점수를 내지 않았습니다',
  'recording_too_short': '녹음이 짧아 신뢰도가 낮습니다',
  'background_noise_too_high':
      '배경 소음이 커서 말과 쉼을 구분하지 못했습니다 · 조용한 곳에서 이어폰 마이크로 다시 녹음해주세요',
  'near_silent_recording': '녹음이 거의 무음입니다 · 마이크를 확인해주세요',
  'insufficient_speech': '말소리가 충분히 녹음되지 않았습니다',
  'too_few_speech_segments': '말한 구간이 너무 적습니다',
  'trained_on_paper_scans': '종이 그림으로 학습 · 스마트폰 그림 성능 미검증',
  'blank_drawing': '그림이 비어 있습니다',
  'analyzer_error': '서버 분석 중 오류가 발생했습니다',
};
