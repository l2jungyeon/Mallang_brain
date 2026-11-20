"""speech(p2_voice) 분석기: 학습 서버와 같은 수치, 과제 매핑, 평가 불가 처리, API 연결.

golden_*.wav 는 모델 패키지에 동봉된 합성 음성이다 (임상 녹음 아님).
모델 폴더가 없는 환경(다른 서버·CI)에서는 건너뛴다.
"""
import json

import pytest

from backend.app.analyzers import AnalyzerInput, speech
from test_api import api, make_job  # noqa: F401 — API fixture와 합성 업로드 재사용

pytestmark = pytest.mark.skipif(not (speech.MODEL_DIR / speech.MODEL_FILE).exists(),
                                reason="p2_voice model not installed on this machine")


def golden():
    return json.loads((speech.MODEL_DIR / "golden.json").read_text(encoding="utf-8"))["cases"]


def wav(name):
    return (speech.MODEL_DIR / f"golden_{name}.wav").read_bytes()


def run(task_type, raw):
    return speech.analyze(AnalyzerInput(task_type=task_type, protocol_id="test", metadata={},
                                        received={}, parts={"audio": raw}))


@pytest.mark.parametrize("name", ["fluent", "halting", "short"])
def test_matches_training_server(name):
    """bytes 경로(서비스)가 verify.py 의 golden 값과 1e-6 안에서 같아야 한다."""
    exp = golden()[name]
    f, near_silent = speech.features_of(wav(name))
    assert not near_silent
    assert max(abs(f[k] - v) for k, v in exp["features"].items()) < 1e-6
    _, models, names = speech.load()
    for task in ("SFT", "CTD"):
        p = models[task].predict_proba([[f[k] for k in names]])[0, 1]
        assert abs(p - exp["prob"][task]) < 1e-6


def test_task_mapping_and_flags():
    exp = golden()["fluent"]["prob"]
    sft = run("semantic_fluency", wav("fluent"))
    ctd = run("picture_description", wav("fluent"))
    assert sft["status"] == ctd["status"] == "succeeded"
    assert sft["raw_score"] == round(exp["SFT"], 4) and sft["max_score"] == 1
    assert ctd["raw_score"] == round(exp["CTD"], 4)
    assert sft["metrics"]["model_task"] == "SFT" and ctd["metrics"]["model_task"] == "CTD"
    assert len(sft["metrics"]["timing_features"]) == 14
    for r in (sft, ctd):
        assert {"positive_class_mci_or_dementia", "threshold_not_calibrated_for_korean"} <= set(r["quality_flags"])
    assert "different_picture_stimulus" in ctd["quality_flags"]
    assert "fluency_not_60s" not in sft["quality_flags"]  # 60초 녹음


def test_fluency_not_60s_is_not_scored():
    r = run("semantic_fluency", wav("short"))  # 30초: 학습(60초 고정)과 다른 길이
    assert r["status"] == "insufficient_data" and r["raw_score"] is None
    assert "fluency_not_60s" in r["quality_flags"]
    assert run("picture_description", wav("short"))["status"] == "succeeded"  # 그림 설명은 자유 길이


def test_silence_is_not_evaluable_not_zero():
    import io
    import wave
    buf = io.BytesIO()
    with wave.open(buf, "wb") as w:
        w.setparams((1, 2, 16000, 0, "NONE", "not compressed"))
        w.writeframes(b"\0\0" * 16000 * 5)
    r = run("picture_description", buf.getvalue())
    assert r["status"] == "insufficient_data" and r["raw_score"] is None
    assert "near_silent_recording" in r["quality_flags"]


def test_api_replaces_only_speech_rows(api, monkeypatch):
    """test_api 의 합성 업로드는 1초 무음 → 실제 분석기는 평가 불가로 돌려준다. CDT 는 Mock 유지."""
    monkeypatch.setenv("REAL_ANALYZERS", "speech")
    assert api.get("/api/v1/health").json()["analysis_mode"] == "mixed"
    _, jid, _ = make_job(api)
    assert api.get(f"/api/v1/analyses/{jid}").json()["status"] == "processing"
    result = api.get(f"/api/v1/analyses/{jid}").json()
    assert result["analysis_mode"] == "mixed"
    rows = {r["task_type"]: r for r in result["task_results"]}
    for task in speech.TASK_TYPES:
        assert rows[task]["model_version"] == speech.MODEL_VERSION and rows[task]["analysis_mode"] == "model"
        assert rows[task]["status"] == "insufficient_data" and rows[task]["raw_score"] is None
        assert "analyzer_error" not in rows[task]["quality_flags"]
    assert rows["clock_drawing"]["model_version"] == "mock_v1" and rows["clock_drawing"]["analysis_mode"] == "mock"
    domains = {d["domain_id"]: d for d in result["domains"]}
    assert domains["language"]["status"] == "not_evaluated"  # 누락을 정상 결과로 바꾸지 않는다


def test_api_accepts_60s_fluency_and_scores_real_speech(api, monkeypatch):
    """앱이 60초 유창성 녹음(합성 golden_fluent)을 올리면 실제 점수가 결과에 들어간다."""
    import test_api
    monkeypatch.setenv("REAL_ANALYZERS", "speech")
    raw = wav("fluent")
    original = test_api.input_metadata

    def sixty_seconds(task):
        attempt, meta, files = original(task)
        if task == "semantic_fluency":
            audio = meta["audio_metadata"]
            audio["demo_maximum_recording_ms"] = 60000
            audio["file_verified"] = {**audio["file_verified"], "duration_ms": 60000}
            audio["byte_length"] = len(raw)
            audio["stopped_session_elapsed_ms"] = audio["capture_elapsed_ms"] = 60000
            attempt["steps"][0]["ended_elapsed_ms"] = max(attempt["steps"][0]["ended_elapsed_ms"], 60000)
            files = {"audio": ("input.wav", raw, "audio/wav")}
        return attempt, meta, files

    monkeypatch.setattr(test_api, "input_metadata", sixty_seconds)
    _, jid, _ = make_job(api)
    api.get(f"/api/v1/analyses/{jid}")
    row = {r["task_type"]: r for r in api.get(f"/api/v1/analyses/{jid}").json()["task_results"]}["semantic_fluency"]
    assert row["status"] == "succeeded" and row["analysis_mode"] == "model"
    assert row["raw_score"] == round(golden()["fluent"]["prob"]["SFT"], 4)
    assert "fluency_not_60s" not in row["quality_flags"]


def test_constant_background_noise_is_not_scored():
    """말소리와 배경 차이가 작아 쉼을 못 찾으면(실제 노트북 마이크 사례) 점수를 내지 않는다."""
    import io
    import wave

    import numpy as np
    rng = np.random.default_rng(0)
    y = rng.normal(0, 0.02, 16000 * 40)                       # 약 −34 dBFS 배경 소음
    y[::2] += 0.1 * np.sin(np.arange(len(y))[::2] / 5.0)      # 계속 이어지는 큰 소리
    buf = io.BytesIO()
    with wave.open(buf, "wb") as w:
        w.setparams((1, 2, 16000, 0, "NONE", "not compressed"))
        w.writeframes((np.clip(y, -1, 1) * 32767).astype("<i2").tobytes())
    r = run("semantic_fluency", buf.getvalue())
    assert r["status"] == "insufficient_data" and r["raw_score"] is None
    assert "background_noise_too_high" in r["quality_flags"]
    assert r["metrics"]["signal_check"]["dynamic_range_db"] < 25


def test_training_picture_stimulus_drops_different_picture_flag():
    raw = wav("fluent")
    meta = {"audio_metadata": {"stimulus_id": "cookie_theft_bdae_v1"}}
    r = speech.analyze(AnalyzerInput(task_type="picture_description", protocol_id="test", metadata=meta,
                                     received={}, parts={"audio": raw}))
    assert r["status"] == "succeeded" and "different_picture_stimulus" not in r["quality_flags"]


def test_stimulus_endpoint_serves_only_known_file_outside_repo(api, monkeypatch, tmp_path):
    """저작권 그림은 저장소 밖 폴더에만 둔다. 없으면 404 → 앱은 자체 그림을 쓴다."""
    import io as _io

    from PIL import Image
    monkeypatch.setenv("SPEECH_STIMULUS_DIR", str(tmp_path))
    assert api.get("/api/v1/stimuli/cookie_theft_bdae_v1").json()["error"]["code"] == "STIMULUS_NOT_AVAILABLE"
    buf = _io.BytesIO()
    Image.new("RGB", (8, 8), "white").save(buf, format="PNG")  # 합성 이미지
    (tmp_path / "cookie_theft.png").write_bytes(buf.getvalue())
    r = api.get("/api/v1/stimuli/cookie_theft_bdae_v1")
    assert r.status_code == 200 and r.headers["content-type"] == "image/png" and r.content == buf.getvalue()
    assert api.get("/api/v1/stimuli/..%2Fsecret").status_code == 404
    assert api.get("/api/v1/stimuli/other").json()["error"]["code"] == "STIMULUS_NOT_FOUND"
