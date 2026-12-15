"""CDT 판정 보류(조작 연습 실패) — 모델을 부르지 않고 insufficient_data 로 끝나는지. 합성 입력만 사용."""
import io
import json

from PIL import Image

from backend.app.analyzers import AnalyzerInput, cdt
from backend.app.guidelines import FLAG_NOTES, approved_snapshot


def strokes(flags, motor=None):
    body = {"quality_flags": flags, "duration_ms": 900, "strokes": [
        {"stroke_id": "s1", "status": "completed", "points": [
            {"x": 0.2, "y": 0.2, "elapsed_ms": 0, "event": "down"},
            {"x": 0.6, "y": 0.6, "elapsed_ms": 900, "event": "up"}]}]}
    if motor:
        body["motor_check"] = motor
    return json.dumps(body).encode()


def png():
    buf = io.BytesIO()
    Image.new("RGB", (640, 640), "white").save(buf, "PNG")
    return buf.getvalue()


def test_motor_check_failed_holds_without_scoring(monkeypatch):
    monkeypatch.setattr(cdt, "score", lambda img: (_ for _ in ()).throw(AssertionError("model called")))
    out = cdt.analyze(AnalyzerInput("clock_drawing", "cdt_1110_v1", {}, {}, {
        "image": png(),
        "strokes": strokes(["smoothing_applied", "motor_check_failed"],
                           {"status": "failed", "attempts": 2, "smoothing": True, "policy": "x"})}))
    assert out["status"] == "insufficient_data" and out["raw_score"] is None
    assert out["quality_flags"] == ["motor_check_failed"]
    assert out["metrics"]["process"]["motor_check"] == {"status": "failed", "attempts": 2, "smoothing": True}


def test_smoothing_flag_is_kept_on_scored_drawing(monkeypatch):
    monkeypatch.setattr(cdt, "crop_clock", lambda image: Image.new("RGB", (384, 384), "white"))
    monkeypatch.setattr(cdt, "score", lambda img: (4, [0, 0, 0, 0, 1, 0]))
    out = cdt.analyze(AnalyzerInput("clock_drawing", "cdt_1110_v1", {}, {}, {
        "image": png(), "strokes": strokes(["smoothing_applied"])}))
    assert out["status"] == "succeeded" and out["raw_score"] == 4
    assert "smoothing_applied" in out["quality_flags"]


def test_hold_reaches_llm_only_as_fixed_note():
    result = {"task_results": [{"task_type": "clock_drawing", "status": "insufficient_data",
                                "analysis_mode": "model", "scoring_system": "nhats_cdt_0_5",
                                "raw_score": None, "quality_flags": ["motor_check_failed"]}],
              "domain_results": []}
    snap = approved_snapshot(result)
    cdt_item = next(t for t in snap["tasks"] if t["task_type"] == "clock_drawing")
    assert cdt_item["status"] == "insufficient_data"
    assert cdt_item.get("notes") == [FLAG_NOTES["motor_check_failed"]]
    assert "score" not in cdt_item
