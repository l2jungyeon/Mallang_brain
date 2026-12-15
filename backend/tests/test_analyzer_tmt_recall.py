"""Exercise the Q5 job contract with synthetic inputs and in-process HTTP."""

import asyncio
from concurrent.futures import ThreadPoolExecutor
import json
import os
from pathlib import Path
import sys
import threading
import time
from types import SimpleNamespace

from fastapi.testclient import TestClient
from pydantic import ValidationError
import pytest

from backend.app import analyzers
from backend.app.analyzers import cdt, speech, tmt_recall
from backend.app.domain_rules import evaluate
from backend.app.guideline_bedrock import BedrockGuidelineProvider
from backend.app.guidelines import GuidelineService, GuidelineSettings
from backend.app.main import create_app
from backend.app.models import PROTOCOLS, Q5Prediction, Q5Success
from test_api import TASKS, make_job, session_body, upload_input

PAIR = ["trail_making_b", "delayed_recall"]
TMT = {
    "tmt_b_status": "completed",
    "tmt_b_elapsed_ms": 125500,
    "tmt_b_commission_errors": 2,
    "tmt_b_omission_errors": 1,
}
RECALL = {"recall_status": "completed", "immediate_recall_correct": 8, "delayed_recall_correct": 6}
TIMED_OUT = dict(TMT, tmt_b_status="timed_out", tmt_b_elapsed_ms=300000,
                 tmt_b_commission_errors=0, tmt_b_omission_errors=7)


EARLY = dict(TMT, tmt_b_status="early_terminated", tmt_b_elapsed_ms=300000,
             tmt_b_actual_elapsed_ms=82000, tmt_b_commission_errors=7, tmt_b_omission_errors=16)


@pytest.fixture
def q5_api(monkeypatch):
    monkeypatch.setenv("REAL_ANALYZERS", "tmt_recall")
    with TestClient(create_app()) as client:
        yield client


def post(client, path, key, **kwargs):
    return client.post("/api/v1" + path, headers={"Idempotency-Key": key}, **kwargs)


def create_session(client, tasks, suffix="1"):
    body = session_body(tasks=tasks)
    if suffix != "1":
        body["client_session_id"] += suffix
    response = post(client, "/sessions", suffix, json=body)
    assert response.status_code == 201, response.text
    return response.json()["session_id"], body


def numeric_upload(client, sid, session, task, numbers, *, tag="1", file=False):
    phases = ["single"] if task == PAIR[0] else ["learning", "recall"]
    steps = [dict(step_id=phase, phase=phase, started_elapsed_ms=i * 350000,
                  ended_elapsed_ms=i * 350000 + 300000, input_status="completed")
             for i, phase in enumerate(phases)]
    attempt = dict(client_attempt_id=task, task_type=task, protocol_id=PROTOCOLS[task],
                   input_status="completed", steps=steps)
    response = post(client, f"/sessions/{sid}/attempts", task, json=attempt)
    assert response.status_code == 201, response.text
    aid = response.json()["attempt_id"]
    meta = dict(attempt, attempt_id=task, client_session_id=session["client_session_id"],
                plan_id=session["plan_id"], q5_input=numbers)
    meta.pop("client_attempt_id")
    fields = {"metadata": (None, json.dumps(meta), "application/json")}
    if file:
        fields["audio"] = ("unexpected.wav", b"unexpected", "audio/wav")
    response = post(client, f"/sessions/{sid}/attempts/{aid}/assets", tag, files=fields)
    row = dict(attempt_id=aid, task_type=task, input_status="completed")
    if response.status_code == 201:
        row["asset_id"] = response.json()["asset_id"]
        assert response.json()["received"] == {"kind": "numeric"}
    return response, row, meta


def submit(client, sid, rows, key="job"):
    return post(client, f"/sessions/{sid}/analyze", key,
                json={"schema_version": "1.0", "analysis_mode": "mock", "attempts": rows})


def finish(client, jid):
    since = time.monotonic()
    while time.monotonic() - since < 30:
        response = client.get(f"/api/v1/analyses/{jid}")
        assert response.status_code == 200, response.text
        result = response.json()
        if result["status"] != "processing":
            return result
        time.sleep(0.05)
    pytest.fail("Analysis did not complete")


def make_inputs(client, tmt=TMT, recall=RECALL, *, both=True, legacy_tasks=False):
    tasks = [*TASKS, *PAIR] if legacy_tasks else PAIR if both else PAIR[:1]
    sid, session = create_session(client, tasks)
    rows = [upload_input(client, sid, task) for task in TASKS] if legacy_tasks else []
    for task, numbers in zip(PAIR if both else PAIR[:1], (tmt, recall)):
        response, row, _ = numeric_upload(client, sid, session, task, numbers)
        assert response.status_code == 201, response.text
        rows.append(row)
    return sid, rows


@pytest.mark.parametrize(("numbers", "recall", "overall_score", "cn_mci_score", "legacy"), [
    (TMT, RECALL, 0.5428223331478721, 0.5334798354120491, True),
    (TIMED_OUT, RECALL, 0.7162251340903105, 0.6982141933747544, False),
    (EARLY, RECALL, None, None, False),
    (dict(TMT, tmt_b_elapsed_ms=180000, tmt_b_commission_errors=0),
     dict(RECALL, immediate_recall_correct=10), None, 0.5102625057157769, False),
    (dict(TMT, tmt_b_elapsed_ms=55000, tmt_b_commission_errors=0, tmt_b_omission_errors=0),
     dict(RECALL, immediate_recall_correct=0, delayed_recall_correct=0), None, 0.9441123607930538, False),
])
def test_actual_adapter(q5_api, monkeypatch, numbers, recall, overall_score, cn_mci_score, legacy):
    candidate = os.getenv("Q5_TEST_ADAPTER")
    if candidate:
        adapter = Path(candidate).resolve(strict=True)
        python = adapter.parent / ".venv/bin/python"
        monkeypatch.setattr(tmt_recall, "COMMAND", (str(python), "-E", "-s", "-B", str(adapter)))
    elif not Path(tmt_recall.COMMAND[-1]).is_file():
        pytest.skip("Q5 adapter not deployed")

    sid, rows = make_inputs(q5_api, numbers, recall, legacy_tasks=legacy)
    response = submit(q5_api, sid, rows)
    assert response.status_code == 202, response.text
    jid = response.json()["analysis_id"]
    result = finish(q5_api, jid)
    q5 = result["q5_result"]
    assert result["analysis_mode"] == "mixed"
    assert result["expected_task_types"] == ([*TASKS, *PAIR] if legacy else PAIR)
    assert [row["task_type"] for row in result["task_results"]] == (TASKS if legacy else [])
    assert all(row["analysis_mode"] == "mock" for row in result["task_results"])
    assert q5["status"] == "ok"
    if candidate:
        assert q5["task"] == "CN_vs_MCI"
    positive_class, threshold, score = {
        "Overall": ("MCI_or_Dementia", 0.521056122106947, overall_score),
        "CN_vs_MCI": ("MCI", 0.513559148122017, cn_mci_score),
    }[q5["task"]]
    assert q5["positive_class"] == positive_class
    assert q5["threshold_mode"] == "selected" and q5["threshold"] == threshold
    if score is not None:
        assert q5["score"] == pytest.approx(score)
        assert q5["positive"] == (score >= threshold)
    assert q5["tmt_b_status"] == numbers["tmt_b_status"]
    if numbers == EARLY:
        assert q5["task"] == "CN_vs_MCI"
        assert "tmt_b_early_termination_reference_only" in q5["quality_flags"]
    assert q5["execution_ms"] > 0 and q5["queue_wait_ms"] >= 0
    assert q5_api.get(f"/api/v1/analyses/{jid}").json() == result
    print(json.dumps({"assets_q5_input": {"tmt_b": numbers, "recall": recall},
                      "analyze_http_status": response.status_code, "q5_result": q5}))


@pytest.mark.parametrize("model", [Q5Prediction, Q5Success])
@pytest.mark.parametrize(("task", "positive_class", "valid"), [
    ("Overall", "MCI_or_Dementia", True),
    ("CN_vs_MCI", "MCI", True),
    ("Overall", "MCI", False),
    ("CN_vs_MCI", "MCI_or_Dementia", False),
    ("MCI_vs_Dementia", "Dementia", False),
])
def test_q5_response_task_class_and_threshold_equality(model, task, positive_class, valid):
    prediction = dict(status="ok", task=task, positive_class=positive_class, score=0.5, threshold=0.5,
                      threshold_mode="selected", positive=True, tmt_b_status="completed")
    if model is Q5Success:
        prediction.update(queue_wait_ms=0, execution_ms=1)
    if valid:
        assert model.model_validate(prediction).positive is True
        with pytest.raises(ValidationError, match="Classification does not match"):
            model.model_validate({**prediction, "positive": False})
    else:
        with pytest.raises(ValidationError):
            model.model_validate(prediction)


@pytest.mark.parametrize("numbers", [
    dict(TIMED_OUT, tmt_b_elapsed_ms=299999), dict(TMT, tmt_b_commission_errors=False),
    dict(TMT, tmt_b_omission_errors=-1), dict(TMT, unknown=0),
])
def test_numeric_validation(q5_api, numbers):
    sid, session = create_session(q5_api, PAIR)
    response, _, _ = numeric_upload(q5_api, sid, session, PAIR[0], numbers)
    assert response.status_code == 422


@pytest.mark.parametrize("numbers", [
    dict(RECALL, immediate_recall_correct=True), dict(RECALL, delayed_recall_correct=11),
])
def test_invalid_recall_measurements_rejected(q5_api, numbers):
    sid, session = create_session(q5_api, PAIR)
    response, _, _ = numeric_upload(q5_api, sid, session, PAIR[1], numbers)
    assert response.status_code == 422


def test_all_measured_zero_counts_are_passed_to_q5(q5_api, monkeypatch):
    sent = []

    async def run(payload):
        sent.append(payload)
        return {"status": "failed", "reason": "adapter_error"}

    monkeypatch.setattr(tmt_recall, "analyze_pair", run)
    tmt = dict(TMT, tmt_b_commission_errors=0, tmt_b_omission_errors=0)
    recall = dict(RECALL, immediate_recall_correct=0, delayed_recall_correct=0)
    sid, rows = make_inputs(q5_api, tmt, recall)
    jid = submit(q5_api, sid, rows).json()["analysis_id"]
    assert finish(q5_api, jid)["q5_result"]["status"] == "failed"
    assert sent == [{**tmt, **recall}]


def test_numeric_upload_rejects_files_and_cross_session_mix(q5_api):
    sid, session = create_session(q5_api, PAIR)
    other_sid, other_session = create_session(q5_api, PAIR, "other")
    assert numeric_upload(q5_api, sid, session, PAIR[0], TMT, file=True)[0].status_code == 422
    _, tmt, _ = numeric_upload(q5_api, sid, session, PAIR[0], TMT)
    _, foreign, _ = numeric_upload(q5_api, other_sid, other_session, PAIR[1], RECALL)
    response = submit(q5_api, sid, [tmt, foreign])
    assert response.status_code == 422
    assert response.json()["error"]["code"] == "ASSET_OWNERSHIP_MISMATCH"


@pytest.mark.parametrize(("tmt", "recall", "reason"), [
    (dict(TMT, tmt_b_elapsed_ms=None), RECALL, "missing_required_field"),
    (dict(TIMED_OUT, tmt_b_commission_errors=None), RECALL, "missing_required_field"),
    (TMT, dict(RECALL, delayed_recall_correct=None), "missing_required_field"),
    (dict(TMT, tmt_b_status="aborted"), RECALL, "tmt_b_aborted"),
    (TMT, dict(RECALL, recall_status="aborted"), "recall_aborted"),
])
def test_incomplete_or_aborted_measurement_never_calls_q5(q5_api, monkeypatch, tmt, recall, reason):
    async def unexpected(payload):
        pytest.fail("Q5 called with incomplete or aborted measurements")

    monkeypatch.setattr(tmt_recall, "analyze_pair", unexpected)
    sid, rows = make_inputs(q5_api, tmt, recall)
    jid = submit(q5_api, sid, rows).json()["analysis_id"]
    assert "q5_task" not in q5_api.app.state.store.jobs[jid]
    result = finish(q5_api, jid)["q5_result"]
    assert (result["status"], result["reason"]) == ("not_evaluated", reason)


@pytest.mark.parametrize(("task", "field"), [
    (PAIR[0], "tmt_b_elapsed_ms"),
    (PAIR[0], "tmt_b_commission_errors"),
    (PAIR[0], "tmt_b_omission_errors"),
    (PAIR[1], "immediate_recall_correct"),
    (PAIR[1], "delayed_recall_correct"),
])
@pytest.mark.parametrize("send_null", [False, True])
def test_each_measurement_is_required(q5_api, monkeypatch, task, field, send_null):
    async def unexpected(payload):
        pytest.fail(f"Q5 called with missing field {field}")

    monkeypatch.setattr(tmt_recall, "analyze_pair", unexpected)
    tmt, recall = dict(TMT), dict(RECALL)
    values = tmt if task == PAIR[0] else recall
    if send_null:
        values[field] = None
    else:
        del values[field]
    sid, rows = make_inputs(q5_api, tmt, recall)
    jid = submit(q5_api, sid, rows).json()["analysis_id"]
    assert "q5_task" not in q5_api.app.state.store.jobs[jid]
    result = finish(q5_api, jid)["q5_result"]
    assert result == {"status": "not_evaluated", "reason": "missing_required_field",
                      "queue_wait_ms": None, "execution_ms": None}


@pytest.mark.parametrize("command", [
    ("/nonexistent-python-for-q5",),
    (sys.executable, "-B", "-c", "print('invalid JSON')"),
    (sys.executable, "-B", "-c", "print('x' * 200_000)"),
])
def test_adapter_failure(q5_api, monkeypatch, command):
    monkeypatch.setattr(tmt_recall, "COMMAND", command)
    sid, rows = make_inputs(q5_api)
    response = submit(q5_api, sid, rows)
    result = finish(q5_api, response.json()["analysis_id"])["q5_result"]
    assert (result["status"], result["reason"]) == ("failed", "adapter_error")
    assert "score" not in result


def test_single_job_freezes_inputs_and_deduplicates(q5_api, monkeypatch):
    submitted = []
    started = threading.Event()
    release = threading.Event()

    async def run(payload):
        submitted.append(payload)
        started.set()
        while not release.is_set():
            await asyncio.sleep(0.01)
        return {"status": "not_evaluated", "reason": "missing_required_field"}

    monkeypatch.setattr(tmt_recall, "analyze_pair", run)
    sid, session = create_session(q5_api, PAIR)
    _, tmt, _ = numeric_upload(q5_api, sid, session, PAIR[0], TMT)
    _, recall, _ = numeric_upload(q5_api, sid, session, PAIR[1], RECALL)
    response = submit(q5_api, sid, [tmt, recall])
    jid = response.json()["analysis_id"]
    assert started.wait(2)
    try:
        assert submit(q5_api, sid, [tmt, recall]).json()["analysis_id"] == jid
        assert numeric_upload(q5_api, sid, session, PAIR[1],
                              dict(RECALL, delayed_recall_correct=1), tag="late")[0].status_code == 201
        with ThreadPoolExecutor(max_workers=4) as pool:
            statuses = list(pool.map(lambda _: q5_api.get(f"/api/v1/analyses/{jid}").json()["status"], range(8)))
        assert statuses == ["processing"] * 8
        assert submitted == [{**TMT, **RECALL}]
    finally:
        release.set()
    assert finish(q5_api, jid)["q5_result"]["status"] == "not_evaluated"
    assert submitted == [{**TMT, **RECALL}]


@pytest.mark.parametrize("action", ["cancel", "delete", "expire"])
def test_pending_job_cleanup(q5_api, monkeypatch, action):
    started, cancelled = threading.Event(), threading.Event()

    async def run(payload):
        started.set()
        try:
            await asyncio.Future()
        finally:
            cancelled.set()

    monkeypatch.setattr(tmt_recall, "analyze_pair", run)
    sid, rows = make_inputs(q5_api)
    jid = submit(q5_api, sid, rows).json()["analysis_id"]
    assert started.wait(2)
    if action == "cancel":
        assert q5_api.post(f"/api/v1/analyses/{jid}/cancel").status_code == 200
        assert q5_api.get(f"/api/v1/analyses/{jid}").json()["status"] == "cancelled"
    else:
        if action == "delete":
            assert q5_api.delete(f"/api/v1/sessions/{sid}").status_code == 204
        else:
            q5_api.app.state.store.sessions[sid]["created"] -= 601
        assert q5_api.get(f"/api/v1/analyses/{jid}").status_code == 404
    assert cancelled.wait(2)


def test_disabled_leaves_old_api_unchanged(monkeypatch):
    monkeypatch.delenv("REAL_ANALYZERS", raising=False)
    monkeypatch.setenv("Q5_ENABLED", "1")  # Obsolete toggle must have no effect.
    with TestClient(create_app()) as client:
        assert client.get("/api/v1/health").json()["analysis_mode"] == "mock"
        _, legacy_jid, _ = make_job(client)
        assert "q5_result" not in finish(client, legacy_jid)
        sid, rows = make_inputs(client)
        jid = submit(client, sid, rows).json()["analysis_id"]
        assert finish(client, jid)["q5_result"]["reason"] == "disabled"


def test_all_preserves_existing_analyzers_without_starting_q5(monkeypatch):
    monkeypatch.setenv("REAL_ANALYZERS", "all")
    assert "tmt_recall" in analyzers.enabled_modules()
    calls = []

    def legacy(inp):
        calls.append(inp.task_type)
        return {"status": "failed"}

    async def unexpected(payload):
        pytest.fail("Legacy all setting started Q5")

    monkeypatch.setattr(cdt, "analyze", legacy)
    monkeypatch.setattr(speech, "analyze", legacy)
    monkeypatch.setattr(tmt_recall, "analyze_pair", unexpected)
    with TestClient(create_app()) as client:
        sid, rows = make_inputs(client, legacy_tasks=True)
        jid = submit(client, sid, rows).json()["analysis_id"]
        result = finish(client, jid)
        assert result["q5_result"]["reason"] == "disabled"
        assert "q5_task" not in client.app.state.store.jobs[jid]
        assert result["analysis_mode"] == "mixed"
        assert [row["analysis_mode"] for row in result["task_results"]] == ["model"] * 3
        assert calls == TASKS


def test_explicit_joint_configuration_enables_all_three_models(monkeypatch):
    monkeypatch.setenv("REAL_ANALYZERS", "cdt,speech,tmt_recall")
    assert analyzers.enabled_modules() == ["cdt", "speech", "tmt_recall"]
    assert tmt_recall.enabled()


def test_openapi_declares_typed_q5_metadata_and_result(q5_api):
    spec = q5_api.get("/openapi.json").json()
    upload = spec["paths"]["/api/v1/sessions/{sid}/attempts/{aid}/assets"]["post"]
    options = upload["x-q5-metadata-schema"]["oneOf"]
    assert [value["required"] for value in options] == [["tmt_b_status"], ["recall_status"]]
    schemas = spec["components"]["schemas"]
    assert "q5_result" in schemas["AnalysisSnapshot"]["properties"]
    assert schemas["Q5Success"]["properties"]["threshold_mode"]["const"] == "selected"
    assert {
        (pair["properties"]["task"]["const"], pair["properties"]["positive_class"]["const"])
        for pair in schemas["Q5Success"]["oneOf"]
    } == {("Overall", "MCI_or_Dementia"), ("CN_vs_MCI", "MCI")}


def test_adapter_execution_timeout_reaps_process(monkeypatch):
    processes = []
    spawn = asyncio.create_subprocess_exec

    async def track(*args, **kwargs):
        process = await spawn(*args, **kwargs)
        processes.append(process)
        return process

    monkeypatch.setattr(asyncio, "create_subprocess_exec", track)
    monkeypatch.setattr(tmt_recall, "COMMAND", (sys.executable, "-B", "-c", "import time; time.sleep(10)"))
    monkeypatch.setattr(tmt_recall, "TIMEOUT_SECONDS", 0.3)
    result = asyncio.run(tmt_recall.analyze_pair({**TMT, **RECALL}))
    assert (result["status"], result["reason"]) == ("failed", "adapter_timeout")
    assert len(processes) == 1 and processes[0].returncode is not None


def test_queue_serializes_and_reports_wait_separately(monkeypatch):
    async def exercise():
        first_started, release_first = asyncio.Event(), asyncio.Event()
        calls = 0

        async def exchange(payload):
            nonlocal calls
            calls += 1
            if calls == 1:
                first_started.set()
                await release_first.wait()
            return 0, b'{"status":"insufficient_data","reason":"missing_required_field"}'

        monkeypatch.setattr(tmt_recall, "_SLOT", asyncio.Semaphore(1))
        monkeypatch.setattr(tmt_recall, "exchange", exchange)
        first = asyncio.create_task(tmt_recall.analyze_pair({**TMT, **RECALL}))
        await first_started.wait()
        second = asyncio.create_task(tmt_recall.analyze_pair({**TMT, **RECALL}))
        await asyncio.sleep(0.03)
        assert calls == 1
        release_first.set()
        first_result, second_result = await asyncio.gather(first, second)
        assert calls == 2
        assert first_result["execution_ms"] >= 10
        assert second_result["queue_wait_ms"] >= 10
        assert second_result["queue_wait_ms"] > second_result["execution_ms"]

    asyncio.run(exercise())


@pytest.mark.parametrize("numbers", [
    dict(EARLY, tmt_b_commission_errors=4),
    dict(EARLY, tmt_b_commission_errors=None),
    dict(EARLY, tmt_b_actual_elapsed_ms=None),
    dict(EARLY, tmt_b_actual_elapsed_ms=300000),
    dict(EARLY, tmt_b_actual_elapsed_ms=True),
    dict(EARLY, tmt_b_elapsed_ms=82000),
    dict(EARLY, tmt_b_omission_errors=0),
    dict(EARLY, tmt_b_omission_errors=26),
    dict(EARLY, tmt_b_omission_errors=None),
    dict(EARLY, tmt_b_status="completed"),
    dict(EARLY, tmt_b_status="timed_out"),
])
def test_invalid_early_termination_rejected_at_upload(q5_api, numbers):
    sid, session = create_session(q5_api, PAIR)
    response, _, _ = numeric_upload(q5_api, sid, session, PAIR[0], numbers)
    assert response.status_code == 422


def test_early_termination_at_five_errors_uses_existing_q5_adapter_contract(q5_api, monkeypatch):
    monkeypatch.setenv("GUIDELINE_MODE", "mock")
    expected = {field: {**EARLY, **RECALL}[field] for field in tmt_recall.REQUIRED_MEASUREMENTS}
    expected.update(tmt_b_status="completed", recall_status="completed", tmt_b_commission_errors=5)

    async def adapter(payload):
        assert payload == expected
        prediction = dict(status="ok", task="CN_vs_MCI", positive_class="MCI", score=0.92,
                          threshold=0.513559148122017, threshold_mode="selected", positive=True,
                          tmt_b_status="completed")
        return 0, json.dumps(prediction).encode()

    monkeypatch.setattr(tmt_recall, "exchange", adapter)
    with TestClient(create_app()) as client:
        sid, rows = make_inputs(client, dict(EARLY, tmt_b_commission_errors=5))
        result = finish(client, submit(client, sid, rows).json()["analysis_id"])
    q5 = result["q5_result"]
    assert q5["status"] == "ok" and q5["positive"]
    assert q5["tmt_b_status"] == "early_terminated"
    assert q5["quality_flags"] == ["app_protocol_differs_from_adni", "tmt_b_early_termination_reference_only"]
    assert set(d["domain_id"] for d in result["domains"] if d["status"] == "evaluated") == {"episodic_memory"}
    guideline = result["guideline"]
    note = next(t["text"] for t in guideline["task_notes"] if t["task_type"] == "trail_making_b")
    assert all(fact in note for fact in ("조기 종료", "1분 22초", "5번", "16개", "300초", "참고용"))
    assert guideline.get("mci_level") is None


@pytest.mark.parametrize("positive", [True, False])
def test_early_q5_never_changes_independent_domain_rules(positive):
    low_recall = dict(RECALL, immediate_recall_correct=1, delayed_recall_correct=1)
    measures = {PAIR[0]: EARLY, PAIR[1]: low_recall}
    pair = dict(status="ok", tmt_b_status="early_terminated", positive=positive)
    early = evaluate([], measures, pair)
    assert early == evaluate([], {PAIR[1]: low_recall})
    assert early["episodic_memory"]["level"] == "follow_up_suggested"
    assert evaluate([], {PAIR[0]: TIMED_OUT})["processing_speed"]["level"] == "follow_up_suggested"


@pytest.mark.parametrize("with_recall", [True, False])
def test_early_termination_bedrock_payload_and_independent_mci_judgment(with_recall):
    captures = []

    async def fake_create(**request):
        assert "reference_only" in request["system"]
        message = request["messages"][0]["content"]
        snapshot = json.loads(message.split("<result_data>\n", 1)[1].split("\n</result_data>", 1)[0])
        captures.append(snapshot)
        tmt = next(t for t in snapshot["tasks"] if t["task_type"] == PAIR[0])
        did_early = tmt.get("measures", {}).get("status") == "early_terminated"
        payload = dict(
            overall_summary="선별 참고용 안내예요.",
            task_notes=[{"task_type": t["task_type"],
                         "text": "이번에는 미평가예요." if t["source"] == "not_submitted"
                         else "검사를 수행한 결과예요."}
                        for t in snapshot["tasks"]],
            next_steps=["검사별 안내를 살펴보세요."],
            mci_level=3 if did_early else 2,
            mci_reason="선 잇기에서 신호가 보였어요." if did_early else "단어 회상 결과를 살펴볼 필요가 있어요.",
        )
        return SimpleNamespace(stop_reason="end_turn",
                               content=[SimpleNamespace(type="text", text=json.dumps(payload))])

    settings = GuidelineSettings("bedrock", "fake", timeout_seconds=5)
    provider = BedrockGuidelineProvider(settings, client=SimpleNamespace(messages=SimpleNamespace(create=fake_create)))
    result = {"analysis_id": "synthetic", "domains": [], "measures": {PAIR[0]: EARLY}}
    if with_recall:
        result["measures"][PAIR[1]] = RECALL
        result["q5_result"] = dict(status="ok", tmt_b_status="early_terminated", positive=True,
                                   score=0.92, threshold=0.513559148122017, positive_class="MCI")
    generated = asyncio.run(GuidelineService(settings, provider).generate(result))
    assert generated["guideline_status"] == "succeeded", generated
    full = next(s for s in captures if any(t.get("measures", {}).get("status") == "early_terminated"
                                           for t in s["tasks"]))
    facts = next(t["measures"] for t in full["tasks"] if t["task_type"] == PAIR[0])
    assert facts == dict(status="early_terminated", limit_text="5분", time_text="1분 22초",
                         actual_elapsed_ms=82000, model_time_score_seconds=300, order_errors=7, missed_circles=16)
    guide = generated["guideline"]
    note = next(t["text"] for t in guide["task_notes"] if t["task_type"] == PAIR[0])
    assert "1분 22초" in note and "조기 종료" in note
    if with_recall:
        pair = full["paired_tmt_recall"]
        assert pair["reference_only"] and pair["model_score"] == 0.92
        assert "follow_up_suggested" not in pair
        assert len(captures) == 2
        independent = next(s for s in captures if s is not full)
        assert "paired_tmt_recall" not in independent
        assert next(t for t in independent["tasks"] if t["task_type"] == PAIR[0])["source"] == "not_submitted"
        assert "300초" in note and "참고용" in note
        assert guide["mci_level"] == 2 and "회상" in guide["mci_reason"]
    else:
        assert len(captures) == 1
        assert guide["mci_level"] is None and not guide["mci_reason"]
        assert "300초" not in note
