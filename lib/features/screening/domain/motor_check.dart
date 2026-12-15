import 'dart:math' as math;

/// 시계 그리기 전 손가락 조작 연습(점선 동그라미·직선 따라 그리기).
///
/// 목적: 고령 사용자의 화면 조작 미숙·손 떨림이 시계 점수를 낮추는 것을 막는다(9주차 멘토 피드백,
/// 10주차 CDT 흐름). 연습이 두 번 모두 어려우면 시계 그림은 받되 점수를 매기지 않는다(판정 보류).
/// 기준값은 개발용 정책이며 임상적으로 검증한 값이 아니다.
abstract final class MotorPolicy {
  static const version = 'motor_check_dev_v1';
  static const maxCircleDeviation = 0.18;
  static const maxLineDeviation = 0.15;
  static const minCoverage = 0.7;
  static const maxJitter = 0.5;
  static const minPoints = 8;

  /// 떨림 계산용 재표본 간격(논리 px). 터치 좌표 잡음보다 충분히 크게 둔다.
  static const resampleStep = 8.0;
}

class MotorPoint {
  const MotorPoint(this.x, this.y, this.elapsedMs);
  final double x, y;
  final int elapsedMs;
}

/// 따라 그린 한 번의 흔적 평가.
/// deviation: 안내선에서 벗어난 평균 거리(원은 반지름, 직선은 절반 길이로 나눔).
/// coverage: 안내선을 얼마나 따라갔는지(0–1). jitter: 짧은 구간의 꺾임 평균(떨림).
class TraceScore {
  const TraceScore({
    required this.deviation,
    required this.coverage,
    required this.jitter,
    required this.points,
  });
  final double deviation, coverage, jitter;
  final int points;
  Map<String, Object?> toJson() => {
    'deviation': _round(deviation),
    'coverage': _round(coverage),
    'jitter': _round(jitter),
    'points': points,
  };
}

double _round(double v) => (v * 1000).round() / 1000;

double _dist(double ax, double ay, double bx, double by) =>
    math.sqrt((ax - bx) * (ax - bx) + (ay - by) * (ay - by));

TraceScore scoreCircleTrace(
  List<MotorPoint> points, {
  required double cx,
  required double cy,
  required double radius,
}) {
  if (points.length < MotorPolicy.minPoints || radius <= 0) {
    return TraceScore(
      deviation: 1,
      coverage: 0,
      jitter: 0,
      points: points.length,
    );
  }
  var sum = 0.0;
  final bins = <int>{};
  for (final p in points) {
    sum += (_dist(p.x, p.y, cx, cy) - radius).abs() / radius;
    final angle = math.atan2(p.y - cy, p.x - cx);
    bins.add(((angle + math.pi) / (2 * math.pi) * 36).floor().clamp(0, 35));
  }
  return TraceScore(
    deviation: sum / points.length,
    coverage: bins.length / 36,
    jitter: traceJitter(points),
    points: points.length,
  );
}

TraceScore scoreLineTrace(
  List<MotorPoint> points, {
  required double ax,
  required double ay,
  required double bx,
  required double by,
}) {
  final length = _dist(ax, ay, bx, by);
  if (points.length < MotorPolicy.minPoints || length <= 0) {
    return TraceScore(
      deviation: 1,
      coverage: 0,
      jitter: 0,
      points: points.length,
    );
  }
  final ux = (bx - ax) / length, uy = (by - ay) / length;
  var sum = 0.0;
  var lo = double.infinity, hi = -double.infinity;
  for (final p in points) {
    final dx = p.x - ax, dy = p.y - ay;
    final along = (dx * ux + dy * uy) / length;
    final across = (dx * uy - dy * ux).abs();
    sum += across / (length / 2);
    lo = math.min(lo, along.clamp(0.0, 1.0));
    hi = math.max(hi, along.clamp(0.0, 1.0));
  }
  return TraceScore(
    deviation: sum / points.length,
    coverage: (hi - lo).clamp(0.0, 1.0),
    jitter: traceJitter(points),
    points: points.length,
  );
}

/// 흔적을 같은 간격으로 다시 찍은 뒤 이웃 세 점의 2차 차분 크기를 간격으로 나눈 평균.
/// 매끄러운 곡선은 0에 가깝고, 짧게 흔들리는 선은 커진다.
double traceJitter(List<MotorPoint> points) {
  const step = MotorPolicy.resampleStep;
  final xs = <double>[], ys = <double>[];
  if (points.isEmpty) return 0;
  xs.add(points.first.x);
  ys.add(points.first.y);
  var carry = 0.0;
  for (var i = 1; i < points.length; i++) {
    final ax = points[i - 1].x, ay = points[i - 1].y;
    final bx = points[i].x, by = points[i].y;
    final seg = _dist(ax, ay, bx, by);
    if (seg == 0) continue;
    var at = step - carry;
    while (at <= seg) {
      final t = at / seg;
      xs.add(ax + (bx - ax) * t);
      ys.add(ay + (by - ay) * t);
      at += step;
    }
    carry = seg - (at - step);
  }
  if (xs.length < 3) return 0;
  var sum = 0.0;
  for (var i = 1; i < xs.length - 1; i++) {
    final ddx = xs[i - 1] - 2 * xs[i] + xs[i + 1];
    final ddy = ys[i - 1] - 2 * ys[i] + ys[i + 1];
    sum += math.sqrt(ddx * ddx + ddy * ddy) / step;
  }
  return sum / (xs.length - 2);
}

bool tracePasses(TraceScore score, {required bool circle}) =>
    score.points >= MotorPolicy.minPoints &&
    score.deviation <=
        (circle
            ? MotorPolicy.maxCircleDeviation
            : MotorPolicy.maxLineDeviation) &&
    score.coverage >= MotorPolicy.minCoverage &&
    score.jitter <= MotorPolicy.maxJitter;

enum MotorCheckStatus { passed, passedWithSmoothing, failed, skipped }

/// 연습 결과. 같은 검사 세션에서 '다시 그리기'를 해도 다시 묻지 않는다.
class MotorOutcome {
  const MotorOutcome({
    required this.status,
    required this.attempts,
    this.circle,
    this.line,
  });
  final MotorCheckStatus status;
  final int attempts;
  final TraceScore? circle, line;

  /// 첫 연습이 어려우면 떨림 보정(One Euro Filter)을 켠 채로 다시 연습하고 시계를 그린다.
  bool get smoothing =>
      status == MotorCheckStatus.passedWithSmoothing ||
      status == MotorCheckStatus.failed;

  /// 두 번 모두 어려우면 판정 보류: 서버가 점수를 매기지 않는다.
  bool get hold => status == MotorCheckStatus.failed;

  List<String> get qualityFlags => switch (status) {
    MotorCheckStatus.passed => const [],
    MotorCheckStatus.passedWithSmoothing => const ['smoothing_applied'],
    MotorCheckStatus.failed => const [
      'smoothing_applied',
      'motor_check_failed',
    ],
    MotorCheckStatus.skipped => const ['motor_check_skipped'],
  };

  Map<String, Object?> toJson() => {
    'policy': MotorPolicy.version,
    'status': status.name,
    'attempts': attempts,
    'smoothing': smoothing,
    'circle': ?circle?.toJson(),
    'line': ?line?.toJson(),
  };
}

/// One Euro Filter (Casiez et al., CHI 2012): 느린 움직임의 떨림은 강하게, 빠른 움직임은 약하게 거른다.
class OneEuroFilter {
  OneEuroFilter({this.minCutoff = 1.0, this.beta = 0.02, this.dCutoff = 1.0});
  final double minCutoff, beta, dCutoff;
  double? _x, _dx;
  int? _t;

  double filter(double x, int elapsedMs) {
    if (_x == null) {
      _x = x;
      _dx = 0;
      _t = elapsedMs;
      return x;
    }
    final dt = math.max(1, elapsedMs - _t!) / 1000.0;
    _t = elapsedMs;
    final rawDx = (x - _x!) / dt;
    final aD = _alpha(dCutoff, dt);
    _dx = aD * rawDx + (1 - aD) * _dx!;
    final cutoff = minCutoff + beta * _dx!.abs();
    final a = _alpha(cutoff, dt);
    _x = a * x + (1 - a) * _x!;
    return _x!;
  }

  void reset() {
    _x = null;
    _dx = null;
    _t = null;
  }

  static double _alpha(double cutoff, double dt) {
    final tau = 1 / (2 * math.pi * cutoff);
    return 1 / (1 + tau / dt);
  }
}
