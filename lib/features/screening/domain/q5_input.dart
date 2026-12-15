import 'dart:convert';

const demoRecallWords = [
  '우산',
  '사과',
  '기차',
  '연필',
  '거울',
  '모자',
  '비누',
  '바다',
  '구름',
  '의자',
];

final _recallSeparators = RegExp(r'[\s,，.。;]+');

int countDemoRecallWords(String response) {
  final words = response.split(_recallSeparators).toSet();
  return demoRecallWords.where(words.contains).length;
}

class RecallDetailInput {
  const RecallDetailInput(this.immediateResponse, this.delayedResponse);

  final String immediateResponse, delayedResponse;

  // Match the server's additional-detail limits without affecting local scoring.
  static bool accepts(String response) =>
      response.runes.length <= 1024 &&
      utf8.encode(response).length <= 2048 &&
      response
              .split(_recallSeparators)
              .where((token) => token.isNotEmpty)
              .length <=
          250;

  Map<String, Object?> toJson() => {
    'version': '1',
    'immediate_response': immediateResponse,
    'delayed_response': delayedResponse,
  };
}

const demoTmtTimeLimit = Duration(minutes: 5);
const tmtEarlyTerminationMinimumErrors = 5;
const demoTmtLabels = [
  '1',
  '가',
  '2',
  '나',
  '3',
  '다',
  '4',
  '라',
  '5',
  '마',
  '6',
  '바',
  '7',
  '사',
  '8',
  '아',
  '9',
  '자',
  '10',
  '차',
  '11',
  '카',
  '12',
  '타',
  '13',
];

class TmtBInput {
  const TmtBInput({
    required this.elapsedMs,
    required this.commissionErrors,
    required this.omissionErrors,
    required this.timedOut,
  }) : earlyTerminated = false;

  const TmtBInput.earlyTerminated({
    required this.elapsedMs,
    required this.commissionErrors,
    required this.omissionErrors,
  }) : earlyTerminated = true,
       timedOut = false;

  final int elapsedMs, commissionErrors, omissionErrors;
  final bool timedOut, earlyTerminated;

  int get modelElapsedMs =>
      earlyTerminated ? demoTmtTimeLimit.inMilliseconds : elapsedMs;

  Map<String, Object?> toJson() => {
    'tmt_b_status': earlyTerminated
        ? 'early_terminated'
        : timedOut
        ? 'timed_out'
        : 'completed',
    'tmt_b_elapsed_ms': modelElapsedMs,
    if (earlyTerminated) 'tmt_b_actual_elapsed_ms': elapsedMs,
    'tmt_b_commission_errors': commissionErrors,
    'tmt_b_omission_errors': omissionErrors,
  };
}

class RecallInput {
  const RecallInput(this.immediateCorrect, this.delayedCorrect);

  final int immediateCorrect, delayedCorrect;

  Map<String, Object?> toJson() => {
    'recall_status': 'completed',
    'immediate_recall_correct': immediateCorrect,
    'delayed_recall_correct': delayedCorrect,
  };
}

class Q5Result {
  const Q5Result._(
    this.positive,
    this.failed, {
    this.reason,
    this.referenceOnly = false,
  });

  bool? get followUpSuggested => referenceOnly ? null : positive;

  factory Q5Result.fromJson(Map<String, dynamic> json) =>
      switch (json['status']) {
        'ok' when json['positive'] is bool => Q5Result._(
          json['positive'] as bool,
          false,
          referenceOnly: json['tmt_b_status'] == 'early_terminated',
        ),
        'not_evaluated' => Q5Result._(null, false, reason: _readReason(json)),
        'failed' => Q5Result._(null, true, reason: _readReason(json)),
        _ => throw const FormatException('Invalid Q5 result'),
      };

  static String? _readReason(Map<String, dynamic> json) =>
      switch (json['reason']) {
        final String reason => reason,
        _ => null,
      };

  final String? reason;
  final bool? positive;
  final bool referenceOnly;
  final bool failed;
}
