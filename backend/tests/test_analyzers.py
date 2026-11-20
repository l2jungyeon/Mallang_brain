"""Analyzer registry: off by default, per-task replacement when enabled, failures never leak."""
from backend.app.analyzers import cdt
from test_api import api, make_job  # noqa: F401 — reuse the API fixture and synthetic uploads


def result_rows(api, jid):
    assert api.get(f"/api/v1/analyses/{jid}").json()["status"] == "processing"
    return {row["task_type"]: row for row in api.get(f"/api/v1/analyses/{jid}").json()["task_results"]}


def test_disabled_by_default_keeps_mock_and_no_raw_bytes(api, monkeypatch):
    monkeypatch.delenv("REAL_ANALYZERS", raising=False)
    sid, jid, _ = make_job(api)
    rows = result_rows(api, jid)
    assert all(row["model_version"] == "mock_v1" for row in rows.values())
    assert not api.app.state.store.blobs


def test_enabled_analyzer_replaces_only_its_task(api, monkeypatch):
    monkeypatch.setenv("REAL_ANALYZERS", "cdt")
    seen = {}

    def fake(inp):
        seen.update(task=inp.task_type, parts=sorted(inp.parts), png=inp.parts["image"][:4])
        return {"status": "succeeded", "scoring_system": "test_0_5", "raw_score": 4, "max_score": 5,
                "metrics": {"probabilities": [0, 0, 0, 0.1, 0.8, 0.1]}, "quality_flags": []}

    monkeypatch.setattr(cdt, "analyze", fake)
    sid, jid, _ = make_job(api)
    assert len(api.app.state.store.blobs) == 1
    rows = result_rows(api, jid)
    assert seen == {"task": "clock_drawing", "parts": ["image", "strokes"], "png": b"\x89PNG"}
    assert rows["clock_drawing"]["raw_score"] == 4 and rows["clock_drawing"]["model_version"] == cdt.MODEL_VERSION
    assert rows["picture_description"]["model_version"] == "mock_v1"
    assert api.delete(f"/api/v1/sessions/{sid}").status_code == 204
    assert not api.app.state.store.blobs


def test_analyzer_error_becomes_failed_row_without_details(api, monkeypatch):
    monkeypatch.setenv("REAL_ANALYZERS", "cdt")

    def broken(inp):
        raise RuntimeError("secret path /home/ubuntu/models/cdt")

    monkeypatch.setattr(cdt, "analyze", broken)
    _, jid, _ = make_job(api)
    row = result_rows(api, jid)["clock_drawing"]
    assert row["status"] == "failed" and row["quality_flags"] == ["analyzer_error"]
    assert "secret" not in str(row)


def test_not_ready_analyzer_keeps_mock(api, monkeypatch):
    monkeypatch.setenv("REAL_ANALYZERS", "cdt")
    monkeypatch.setattr(cdt, "analyze", lambda inp: None)
    _, jid, _ = make_job(api)
    assert result_rows(api, jid)["clock_drawing"]["model_version"] == "mock_v1"
