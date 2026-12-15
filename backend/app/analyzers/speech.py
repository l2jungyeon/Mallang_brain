"""음성 검사(그림 설명·의미 유창성) 실제 분석 — 담당: 이정연.

모델: p2_voice — PROCESS-2(영국 영어 화자 400명, 평균 72세)로 학습한 과제별 분류기.
      전사(ASR)·형태소·단어 사전 없이 파형의 말하기/쉬기 구조(timing feature 14개)만 쓴다.
      그래서 한국어 음성에 적용할 수 있지만, 학습 언어·자극과 다르다는 한계를 quality_flags 에 남긴다.
      교차검증 AUC: SFT(유창성) 0.648, CTD(그림 설명) 0.671, 둘 평균 0.697.
입력: inp.parts["audio"] = WAV (PCM16, 16 kHz, mono — validation.py 가 보장).
      semantic_fluency → 모델 과제 SFT (학습은 정확히 60초 녹음), picture_description → CTD.
      유창성은 60초가 기본이지만 15초 이상이면 점수를 낸다(짧으면 fluency_shorter_than_60s).
      배경 소음으로 쉼을 못 찾으면 소음을 줄여 한 번 더 잰다(noise_reduction_applied).
      전사(speech_asr.py, 서버 안 Whisper)한 글과 동물 이름·그림 요소 사실을 metrics.speech_content 에(LLM 설명용).
출력: raw_score = P(MCI 또는 치매) 0–1, max_score 1. '치매 확률'이 아니며 0.5 는 판정 기준선이 아니다
      (한국어 데이터로 재보정 전까지 상대 수준으로만 쓴다). metrics 에 timing feature 14개.
가중치·feature 코드: 저장소 밖 SPEECH_MODEL_DIR (기본 /home/ubuntu/models/speech/p2_voice).
      p2feat.py 는 학습 코드를 그대로 떼어낸 것이라 복사하지 않고 그 파일을 직접 불러온다.
"""
from __future__ import annotations

import importlib.util
import io
import logging
import os
import threading
from pathlib import Path

from . import AnalyzerInput, speech_asr

log = logging.getLogger("mallang.analyzers.speech")

TASK_TYPES = ("picture_description", "semantic_fluency")
MODEL_DIR = Path(os.getenv("SPEECH_MODEL_DIR", "/home/ubuntu/models/speech/p2_voice"))
MODEL_FILE = "p2_service_model.joblib"
MODEL_VERSION = "p2_voice_timing_v1"
SCORING_SYSTEM = "p2_voice_p_mci_or_dementia_0_1"

MODEL_TASK = {"semantic_fluency": "SFT", "picture_description": "CTD"}
CV_AUC = {"SFT": 0.648, "CTD": 0.671}
COMMON_FLAGS = [
    "research_model_not_diagnostic",
    "positive_class_mci_or_dementia",       # 치매 확률 아님
    "trained_on_english_speakers",
    "threshold_not_calibrated_for_korean",  # 0.5 기준선 쓰지 말 것
    "single_task_estimate",                 # 두 과제 평균(AUC 0.697)이 아니라 이 과제 하나의 값
]
TRAINING_STIMULUS = "cookie_theft_bdae_v1"  # 학습(PROCESS-2 CTD)과 같은 그림. 다르면 different_picture_stimulus

_lock = threading.Lock()
_state = None  # (p2feat module, models dict, feature names)


def _import_p2feat():
    spec = importlib.util.spec_from_file_location("p2_voice_p2feat", MODEL_DIR / "p2feat.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def load():
    """모델 파일을 한 번만 읽는다. sklearn 버전이 학습과 다르면 predict.py 와 같은 이유로 거부한다."""
    global _state
    with _lock:
        if _state is not None:
            return _state
        import joblib
        import sklearn

        bundle = joblib.load(MODEL_DIR / MODEL_FILE)
        want = bundle["versions"]["sklearn"]
        if sklearn.__version__ != want:
            raise RuntimeError(f"sklearn version mismatch: trained {want}, running {sklearn.__version__}")
        _state = (_import_p2feat(), bundle["models"], list(bundle["features"]))
        return _state


def decode_wav(raw: bytes):
    """p2feat.load_wav 의 soundfile 경로와 같은 규칙 (float64, 채널 평균). 16 kHz 라 리샘플링 없음."""
    import soundfile as sf

    y, sr = sf.read(io.BytesIO(raw), dtype="float64", always_2d=True)
    if sr != 16000:
        raise ValueError("expected 16 kHz audio")
    return y.mean(axis=1)


NEAR_SILENT_PEAK = 10 ** (-60 / 20)  # −60 dBFS. VAD 임계값이 녹음 자신의 음량 기준이라 무음도 '발화'로 볼 수 있다


def signal_check(y) -> dict:
    """녹음 품질 진단용 집계값만 (원본·내용 아님). p2feat.vad_segments 와 같은 25 ms / 10 ms 프레임 음량.
    VAD 는 '상위 5% 음량 − 25 dB' 위를 발화로 보므로 dynamic_range_db 가 25 미만이면 쉼을 찾지 못한다."""
    import numpy as np

    fl, hl = 400, 160
    if len(y) < fl:
        return {}
    n = 1 + (len(y) - fl) // hl
    idx = np.arange(fl)[None, :] + hl * np.arange(n)[:, None]
    db = 20 * np.log10(np.sqrt(np.maximum((y[idx] ** 2).mean(axis=1), 1e-12)))
    p5, p50, p95 = (float(np.percentile(db, q)) for q in (5, 50, 95))
    peak = float(np.max(np.abs(y)))
    return {"peak_dbfs": round(float(20 * np.log10(max(peak, 1e-6))), 1), "noise_floor_dbfs": round(p5, 1),
            "median_dbfs": round(p50, 1), "speech_level_dbfs": round(p95, 1),
            "dynamic_range_db": round(p95 - p5, 1), "dc_offset": round(float(np.mean(y)), 5)}


def features_of(raw: bytes) -> tuple[dict, bool]:
    """(feature 14개, 거의 무음 여부)."""
    f, near_silent, _ = analyze_signal(raw)
    return f, near_silent


def analyze_signal(raw: bytes) -> tuple[dict, bool, dict]:
    f, near_silent, check, _ = _analyze_signal(raw)
    return f, near_silent, check


def _analyze_signal(raw: bytes):
    import numpy as np

    p2feat, _, _ = load()
    y = decode_wav(raw)
    near_silent = bool(np.max(np.abs(y), initial=0.0) < NEAR_SILENT_PEAK)
    return p2feat.features_from_signal(y), near_silent, signal_check(y), y


# ── 배경 소음 줄이기 ─────────────────────────────────────────────────────────
# VAD(p2feat)는 '그 녹음의 상위 5% 음량 − 25 dB' 위를 말소리로 본다. 노트북·방 마이크처럼 배경 소음이
# 말소리와 25 dB 이상 차이 나지 않으면 쉼을 못 찾아 발화 비율이 95%를 넘고 점수를 낼 수 없다.
# 그때만(학습 녹음과 같은 깨끗한 녹음에는 손대지 않는다) 소음 스펙트럼을 빼서(spectral gating)
# 쉼 구간의 바닥 소음을 낮춘 뒤 feature 를 다시 잰다. p2feat 상수는 그대로다.
DENOISE_WHEN_SPEECH_RATIO_ABOVE = 0.90   # 개발용 값. 깨끗한 합성 골든 녹음은 0.5–0.8
NOISE_BIN_PERCENTILE = 50                # 주파수 칸마다 시간 중앙값 = 소음 크기 추정
OVER_SUBTRACT = 1.5
GAIN_FLOOR = 10 ** (-30 / 20)            # 최대 30 dB 까지만 줄인다(말소리 끝 보존)


def reduce_noise(y):
    """정상(stationary) 배경 소음(팬·웅웅·쉬익)만 줄인다. 말소리 겹침·TV 같은 소리는 못 줄인다."""
    import numpy as np
    from scipy.ndimage import uniform_filter
    from scipy.signal import istft, stft

    nper, hop = 512, 160
    _, _, z = stft(y, fs=16000, nperseg=nper, noverlap=nper - hop, boundary="zeros", padded=True)
    mag = np.abs(z)
    noise = np.percentile(mag, NOISE_BIN_PERCENTILE, axis=1, keepdims=True)
    gain = np.clip(1 - OVER_SUBTRACT * noise / np.maximum(mag, 1e-12), GAIN_FLOOR, 1.0)
    # 주파수 5칸 × 시간 9프레임(90 ms)으로 펴서 남은 소음이 짧은 '가짜 말소리'로 튀지 않게 한다.
    # 설정 근거(2026-11-25, 합성 골든 3개 × 백색·저음 출렁임·전원 웅웅 × 말소리와 차이 10/15/20 dB × 2회):
    # 깨끗한 녹음 대비 점수 차이 평균 백색 0.023(최대 0.09)·웅웅 0.008·저음 출렁임 0.092(최대 0.21).
    # 출렁이는 저음 소음(차 소리·바람)은 잘 못 줄인다 — 그래서 noise_reduction_applied 를 남긴다.
    gain = uniform_filter(gain, size=(5, 9))
    _, out = istft(z * gain, fs=16000, nperseg=nper, noverlap=nper - hop, boundary=True)
    out = np.asarray(out[: len(y)], dtype=np.float64)
    if len(out) < len(y):
        out = np.pad(out, (0, len(y) - len(out)))
    return out


# ── 짧은 유창성 녹음 ─────────────────────────────────────────────────────────
# 학습(SFT)은 정확히 60초였다. 앱은 60초를 기본으로 하되 시연 시간 때문에 일찍 멈출 수 있다.
# 15초 이상이면 점수를 낸다. 길이 보정은 하지 않는다: 합성 골든 2개를 15–50초로 잘라 본 결과(2026-11-25)
# 원래 feature 그대로가 60초 점수에 가장 가까웠다(평균 |차이| 0.035; 개수 feature 를 60초로 환산하면 0.055,
# dur 만 60으로 두면 0.052). 학습 길이와 다르다는 표시(fluency_shorter_than_60s)는 남긴다.
FLUENCY_MIN_SECONDS = 15.0
FLUENCY_SHORT_BELOW = 55.0


def recording_flags(model_task: str, f: dict) -> list[str]:
    """predict.py Scorer._sanity 와 같은 기준을 코드 문자열로. 결과는 막지 않는다."""
    flags = []
    if model_task == "CTD" and f["dur"] < 15:
        flags.append("recording_too_short")
    return flags


def analyze(inp: AnalyzerInput) -> dict | None:
    model_task = MODEL_TASK[inp.task_type]
    p2feat, models, names = load()
    f, near_silent, check, y = _analyze_signal(inp.parts["audio"])
    extra_flags = []
    noise = {"applied": False}
    if not near_silent and f["speech_ratio"] > DENOISE_WHEN_SPEECH_RATIO_ABOVE:
        cleaned = reduce_noise(y)
        f2 = p2feat.features_from_signal(cleaned)
        noise = {"applied": True, "speech_ratio_before": round(float(f["speech_ratio"]), 4),
                 "speech_ratio_after": round(float(f2["speech_ratio"]), 4),
                 "dynamic_range_db_after": signal_check(cleaned).get("dynamic_range_db")}
        f = f2
        extra_flags.append("noise_reduction_applied")
    measured_seconds = float(f["dur"])
    if model_task == "SFT" and FLUENCY_MIN_SECONDS <= measured_seconds < FLUENCY_SHORT_BELOW:
        extra_flags.append("fluency_shorter_than_60s")
    metrics = {"model_task": model_task, "cv_auc": CV_AUC[model_task],
               "recording_seconds": round(measured_seconds, 1),
               "timing_features": {k: round(float(f[k]), 4) for k in names}, "signal_check": check,
               "noise_reduction": noise}
    # 집계 수치만 로그에 남긴다 (음성·전사·식별자 없음).
    log.warning("speech signal_check task=%s dur=%.1f speech_ratio=%.3f runs=%d denoised=%s %s",
                model_task, f["dur"], f["speech_ratio"], f["n_speech_run"], noise["applied"], check)
    flags = COMMON_FLAGS + recording_flags(model_task, f) + extra_flags
    stimulus = (inp.metadata.get("audio_metadata") or {}).get("stimulus_id")
    if inp.task_type == "picture_description" and stimulus != TRAINING_STIMULUS:
        flags.append("different_picture_stimulus")

    # 발화가 거의 없으면 점수를 내지 않는다 (누락을 정상/0점으로 대체하지 않는다).
    unusable = []
    if near_silent:
        unusable.append("near_silent_recording")
    if f["speech_ratio"] < 0.08:
        unusable.append("insufficient_speech")
    if f["n_speech_run"] < 3:
        unusable.append("too_few_speech_segments")
    # 소음을 줄인 뒤에도 쉼을 거의 못 찾으면(TV·대화처럼 계속 나는 소리) timing feature 가
    # 말하기 패턴이 아니라 소음을 잰 값이라 점수를 내지 않는다.
    if f["speech_ratio"] > 0.95:
        unusable.append("background_noise_too_high")
    if model_task == "SFT" and not (FLUENCY_MIN_SECONDS <= measured_seconds <= 75):
        unusable.append("fluency_too_short")

    content = _speech_content(inp, y, near_silent)
    if content is not None:
        metrics["speech_content"] = content
    elif not near_silent:
        flags.append("transcript_unavailable")

    if unusable:
        return {"status": "insufficient_data", "scoring_system": SCORING_SYSTEM, "raw_score": None, "max_score": 1,
                "metrics": metrics, "quality_flags": unusable + flags, "model_version": MODEL_VERSION}

    import numpy as np

    x = np.array([[f[k] for k in names]], dtype=float)
    p = float(models[model_task].predict_proba(x)[0, 1])
    return {"status": "succeeded", "scoring_system": SCORING_SYSTEM, "raw_score": round(p, 4), "max_score": 1,
            "metrics": metrics, "quality_flags": flags, "model_version": MODEL_VERSION}


def _speech_content(inp: AnalyzerInput, y, near_silent: bool) -> dict | None:
    """서버 안에서 전사해 전사문과 확인된 사실(사전에 있는 동물 이름·그림 요소)을 돌려준다(LLM 설명용, 로그 없음).
    전사를 못 하면 None — 모델 점수는 그대로 낸다."""
    if near_silent:
        return None
    try:
        return speech_asr.content_facts(inp.task_type, y, (inp.metadata.get("audio_metadata") or {}).get("stimulus_id"))
    except Exception as error:  # 전사 실패가 검사 결과를 막지 않게
        log.warning("speech_asr_failed class=%s", type(error).__name__)
        return None
