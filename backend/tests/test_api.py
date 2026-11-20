import asyncio
import io
import json
import struct
import wave
from pathlib import Path

import httpx
import pytest
from fastapi.testclient import TestClient
from PIL import Image, ImageDraw

from backend.app.main import create_app
from backend.app.models import PROTOCOLS

TASKS = ["clock_drawing", "picture_description", "semantic_fluency"]
ROOT = Path(__file__).resolve().parents[2]


@pytest.fixture
def api():
    with TestClient(create_app()) as client:
        yield client


def session_body(scenario="completed", tasks=None):
    return dict(schema_version="1.0", client_session_id="synthetic_session",
                plan_id="demo_three_tasks_v1", locale="ko-KR", scenario=scenario,
                expected_task_types=tasks or TASKS,
                consent=dict(upload_allowed=True, consent_version="demo_upload_v1"))


def create_session(api, scenario="completed", tasks=None):
    response = api.post("/api/v1/sessions", json=session_body(scenario, tasks),
                        headers={"Idempotency-Key": "session"})
    assert response.status_code == 201
    return response.json()["session_id"]


def input_metadata(task):
    attempt = dict(client_attempt_id="synthetic_" + task, task_type=task,
                   protocol_id=PROTOCOLS[task], input_status="completed",
                   steps=[dict(step_id=task + "_input", phase="single",
                               started_elapsed_ms=0, ended_elapsed_ms=1000,
                               input_status="completed")])
    meta = {**attempt, "attempt_id": attempt["client_attempt_id"],
            "client_session_id": "synthetic_session", "plan_id": "demo_three_tasks_v1"}
    del meta["client_attempt_id"]
    if task == "clock_drawing":
        cdt = dict(schema_version="1.0", attempt_id=meta["attempt_id"],
                   protocol_id=PROTOCOLS[task], task_type=task, duration_ms=1000,
                   canvas=dict(logical_width=320, logical_height=320, export_width=640,
                               export_height=640, background_argb=0xffffffff,
                               ink_argb=0xff111111, stroke_width_logical=3),
                   coordinate_space="normalized_0_1", timestamp_origin="task_start_monotonic_ms",
                   quality_flags=["demo_protocol"])
        meta["cdt_metadata"] = cdt
        stroke = {**cdt, "strokes": [dict(stroke_id="stroke_1", status="completed", points=[
            dict(x=.1, y=.2, elapsed_ms=10, event="down"),
            dict(x=.9, y=.2, elapsed_ms=20, event="up")])]}
        image = Image.new("RGB", (640, 640), "white")
        ImageDraw.Draw(image).line((64, 128, 576, 128), fill="black", width=6)
        png = io.BytesIO(); image.save(png, format="PNG")
        files = {"image": ("input.png", png.getvalue(), "image/png"),
                 "strokes": ("strokes.json", json.dumps(stroke), "application/json")}
    else:
        buffer = io.BytesIO()
        with wave.open(buffer, "wb") as wav:
            wav.setparams((1, 2, 16000, 16000, "NONE", "not compressed"))
            wav.writeframes(b"\0\0" * 16000)  # Synthetic PCM only, never user audio.
        raw = buffer.getvalue()
        facts = dict(codec="pcm_s16le", container="wav", sample_rate_hz=16000,
                     channels=1, duration_ms=1000, verification="verified_from_file_header")
        meta["audio_metadata"] = dict(
            session_id="synthetic_session", attempt_id=meta["attempt_id"], task_type=task,
            step_id=attempt["steps"][0]["step_id"], phase="single", protocol_id=PROTOCOLS[task],
            protocol_version="1", demo_maximum_recording_ms=120000 if task=="picture_description" else 30000,
            locale="ko-KR", stimulus_id="own_park_scene_v1" if task=="picture_description" else None,
            stimulus_version="1" if task=="picture_description" else None,
            category_id="demo_animals_v1" if task=="semantic_fluency" else None,
            requested={**facts, "duration_ms": None, "verification": "requested"},
            recorder_reported=dict(codec=None, container=None, sample_rate_hz=None, channels=None,
                                   duration_ms=None, verification="not_reported"),
            file_verified=facts, byte_length=len(raw), started_session_elapsed_ms=0,
            stopped_session_elapsed_ms=1000, capture_elapsed_ms=1000,
            timestamp_origin="session_start_monotonic_ms", recording_timestamp_origin="successful_recording_start",
            duration_source="wav_header_frames", stop_reason="manual", quality_flags=["demo_protocol", "mock_analysis"])
        files = {"audio": ("input.wav", raw, "audio/wav")}
    return attempt, meta, files


def upload_input(api, sid, task):
    attempt, meta, files = input_metadata(task)
    response = api.post(f"/api/v1/sessions/{sid}/attempts", json=attempt,
                        headers={"Idempotency-Key": "attempt_" + task})
    assert response.status_code == 201
    aid = response.json()["attempt_id"]
    path = f"/api/v1/sessions/{sid}/attempts/{aid}/assets"
    response = api.post(path, data={"metadata": json.dumps(meta)}, files=files,
                        headers={"Idempotency-Key": "asset_" + task})
    assert response.status_code == 201, response.json()
    return dict(attempt_id=aid, task_type=task, input_status="completed", asset_id=response.json()["asset_id"])


def make_job(api, scenario="completed", tasks=None):
    tasks = tasks or TASKS
    sid = create_session(api, scenario, tasks)
    rows = [upload_input(api, sid, task) for task in tasks]
    body = dict(schema_version="1.0", analysis_mode="mock", attempts=rows)
    response = api.post(f"/api/v1/sessions/{sid}/analyze", json=body,
                        headers={"Idempotency-Key": "analysis"})
    assert response.status_code == 202
    return sid, response.json()["analysis_id"], body


def test_complete_contract_and_programs(api):
    assert api.get("/api/v1/health").json()["analysis_mode"] == "mock"
    sid, jid, body = make_job(api)
    assert api.get(f"/api/v1/analyses/{jid}").json()["status"] == "processing"
    result = api.get(f"/api/v1/analyses/{jid}").json()
    assert result["status"] == "succeeded" and result["analysis_mode"] == "mock"
    assert all(row["raw_score"] is None and row["client_attempt_id"].startswith("synthetic_") for row in result["task_results"])
    assert sum(row["status"] == "not_evaluated" for row in result["domains"]) == 3
    programs = api.get("/api/v1/programs").json()
    assert len({p["id"] for p in programs}) == len(programs)
    assert {r["program_id"] for r in result["recommendations"]}.issubset({p["id"] for p in programs})
    assert api.get("/api/v1/programs/" + programs[0]["id"]).json() == programs[0]
    assert len(api.get("/api/v1/programs?domain_id=visuospatial").json()) == 1
    # Store only validated receipts. No raw bytes, paths, or source strokes retained.
    assert all(set(a) == {"session_id", "attempt_id", "asset_id", "received"} for a in api.app.state.store.assets.values())
    assert api.delete(f"/api/v1/sessions/{sid}").status_code == 204
    assert api.get(f"/api/v1/analyses/{jid}").status_code == 404
    assert not api.app.state.store.assets and not api.app.state.store.keys


@pytest.mark.parametrize("scenario", ["partial", "error", "failed", "guideline_error"])
def test_failure_provenance_and_same_job_retry(api, scenario):
    sid, jid, _ = make_job(api, scenario)
    first = api.get(f"/api/v1/analyses/{jid}")
    if scenario == "error":
        assert first.status_code == 503
    final = api.get(f"/api/v1/analyses/{jid}").json()
    assert final["analysis_id"] == jid
    assert final["status"] == {"partial":"partial", "failed":"failed"}.get(scenario, "succeeded")
    if scenario in ("partial", "failed", "guideline_error"):
        assert final["guideline_status"] == "failed" and final["guideline"] is None
    assert len(api.app.state.store.jobs) == 1


def test_consent_and_validation_do_not_echo_input(api):
    body = session_body(); body["consent"]["upload_allowed"] = False
    assert api.post("/api/v1/sessions", json=body, headers={"Idempotency-Key":"no"}).status_code == 403
    body["private_payload"] = "must_not_echo_this"
    response = api.post("/api/v1/sessions", json=body, headers={"Idempotency-Key":"no"})
    assert response.status_code == 422 and "must_not_echo_this" not in response.text
    assert not api.app.state.store.sessions


def test_idempotency_response_loss_conflict_and_concurrent_creation(api):
    sid = create_session(api)
    assert create_session(api) == sid
    changed = session_body(); changed["plan_id"] = "different_plan"
    assert api.post("/api/v1/sessions", json=changed, headers={"Idempotency-Key":"session"}).status_code == 409

    async def concurrent():
        app = create_app()
        async with httpx.AsyncClient(transport=httpx.ASGITransport(app=app), base_url="http://test") as client:
            responses = await asyncio.gather(*[client.post("/api/v1/sessions", json=session_body(), headers={"Idempotency-Key":"same"}) for _ in range(6)])
            assert len({r.json()["session_id"] for r in responses}) == 1
            assert len(app.state.store.sessions) == 1
    asyncio.run(concurrent())


def test_analysis_replay_and_cancel(api):
    sid, jid, body = make_job(api)
    response = api.post(f"/api/v1/sessions/{sid}/analyze", json=body, headers={"Idempotency-Key":"analysis"})
    assert response.json()["analysis_id"] == jid
    api.post(f"/api/v1/analyses/{jid}/cancel")
    assert api.get(f"/api/v1/analyses/{jid}").json()["status"] == "cancelled"


def test_reordered_two_task_plan_still_matches_results(api):
    _, jid, _ = make_job(api, tasks=["semantic_fluency", "clock_drawing"])
    api.get(f"/api/v1/analyses/{jid}")
    result = api.get(f"/api/v1/analyses/{jid}").json()
    assert [r["task_type"] for r in result["task_results"]] == ["semantic_fluency", "clock_drawing"]


@pytest.mark.parametrize("mutation", ["empty", "truncated", "wrong_rate", "wrong_identity", "wrong_duration", "unexpected_image"])
def test_audio_structure_and_identity_rejection(api, mutation):
    sid = create_session(api)
    attempt, meta, files = input_metadata("picture_description")
    aid = api.post(f"/api/v1/sessions/{sid}/attempts", json=attempt, headers={"Idempotency-Key":"a"}).json()["attempt_id"]
    raw = bytearray(files["audio"][1])
    if mutation == "empty": raw = bytearray()
    if mutation == "truncated": raw = raw[:-2]
    if mutation == "wrong_rate": struct.pack_into("<I", raw, 24, 44100)
    if mutation == "wrong_identity": meta["audio_metadata"]["attempt_id"] = "other_attempt"
    if mutation == "wrong_duration": meta["audio_metadata"]["file_verified"]["duration_ms"] = 2
    files["audio"] = ("input.wav", bytes(raw), "audio/wav")
    if mutation == "unexpected_image": files["image"] = ("input.png", b"bad", "image/png")
    response = api.post(f"/api/v1/sessions/{sid}/attempts/{aid}/assets", data={"metadata":json.dumps(meta)}, files=files, headers={"Idempotency-Key":"u"})
    assert response.status_code == 422
    assert not api.app.state.store.assets


def test_image_stroke_mismatch_and_ownership(api):
    sid = create_session(api)
    attempt, meta, files = input_metadata("clock_drawing")
    aid = api.post(f"/api/v1/sessions/{sid}/attempts", json=attempt, headers={"Idempotency-Key":"a"}).json()["attempt_id"]
    meta["cdt_metadata"]["attempt_id"] = "different"
    response = api.post(f"/api/v1/sessions/{sid}/attempts/{aid}/assets", data={"metadata":json.dumps(meta)}, files=files, headers={"Idempotency-Key":"u"})
    assert response.status_code == 422
    other = session_body(); other["client_session_id"]="other"
    sid2 = api.post("/api/v1/sessions", json=other, headers={"Idempotency-Key":"other"}).json()["session_id"]
    assert api.post(f"/api/v1/sessions/{sid2}/attempts/{aid}/assets", data={"metadata":json.dumps(meta)}, files=files, headers={"Idempotency-Key":"u"}).status_code == 404


def test_body_bound_without_content_length(api):
    response = api.post("/api/v1/sessions", content=iter([b"x" * 70000, b"x" * 70000]), headers={"Content-Type":"application/json", "Idempotency-Key":"big"})
    assert response.status_code == 413


def test_asset_replay_and_changed_bytes_conflict(api):
    sid = create_session(api)
    attempt, meta, files = input_metadata("clock_drawing")
    aid = api.post(f"/api/v1/sessions/{sid}/attempts", json=attempt, headers={"Idempotency-Key":"a"}).json()["attempt_id"]
    path = f"/api/v1/sessions/{sid}/attempts/{aid}/assets"
    first = api.post(path, data={"metadata":json.dumps(meta)}, files=files, headers={"Idempotency-Key":"upload"})
    replay = api.post(path, data={"metadata":json.dumps(meta)}, files=files, headers={"Idempotency-Key":"upload"})
    assert first.status_code == 201 and replay.json() == first.json()
    image = Image.open(io.BytesIO(files["image"][1])).copy()
    ImageDraw.Draw(image).point((30,30), fill="black")
    buffer = io.BytesIO(); image.save(buffer,format="PNG")
    files["image"] = ("input.png",buffer.getvalue(),"image/png")
    assert api.post(path, data={"metadata":json.dumps(meta)}, files=files, headers={"Idempotency-Key":"upload"}).status_code == 409
    assert len(api.app.state.store.assets) == 1


@pytest.mark.parametrize("invalid", ["png", "coordinates", "empty_strokes"])
def test_cdt_corruption_cannot_create_asset(api, invalid):
    sid = create_session(api)
    attempt, meta, files = input_metadata("clock_drawing")
    aid = api.post(f"/api/v1/sessions/{sid}/attempts", json=attempt, headers={"Idempotency-Key":"a"}).json()["attempt_id"]
    if invalid == "png":
        files["image"] = ("input.png",b"not_png","image/png")
    else:
        strokes = json.loads(files["strokes"][1])
        if invalid == "coordinates": strokes["strokes"][0]["points"][0]["x"] = -1
        else: strokes["strokes"] = []
        files["strokes"] = ("strokes.json",json.dumps(strokes),"application/json")
    assert api.post(f"/api/v1/sessions/{sid}/attempts/{aid}/assets", data={"metadata":json.dumps(meta)}, files=files, headers={"Idempotency-Key":"upload"}).status_code == 422
    assert not api.app.state.store.assets


def test_unsupported_extension_and_expiry(api):
    body = session_body(); body["expected_task_types"] = ["unknown_task"]
    assert api.post("/api/v1/sessions", json=body, headers={"Idempotency-Key":"bad"}).status_code == 422
    sid = create_session(api)
    api.app.state.store.sessions[sid]["created"] -= 601
    api.get("/api/v1/health")
    assert not api.app.state.store.sessions


def test_openapi_snapshot(api):
    snapshot = json.loads((ROOT / "backend/openapi.json").read_text(encoding="utf-8"))
    assert api.get("/openapi.json").json() == snapshot
    assert snapshot["paths"]["/api/v1/sessions/{sid}/attempts/{aid}/assets"]["post"]["requestBody"]["content"].get("multipart/form-data")
