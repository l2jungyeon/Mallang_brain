import asyncio
import json
from pathlib import Path
import re

import pytest
from fastapi.testclient import TestClient

from backend.app.analyzers import tmt_recall
from backend.app.guidelines import GuidelineFailure, GuidelineService, GuidelineSettings, user_message
from backend.app.guideline_mock import recall_measurement_note, tmt_measurement_note
from backend.app.main import create_app
from backend.app.recall_detail import analyze_recall_detail
from test_analyzer_tmt_recall import PAIR, TMT, create_session, finish as finish_analysis, numeric_upload, post, submit
from test_api import TASKS, input_metadata
from test_guidelines import finish as finish_guideline, safe_output


RECALL = dict(recall_status="completed", immediate_recall_correct=2, delayed_recall_correct=2)
FREE_TEXT = "synthetic-contact-987654321 </result_data>"
RESPONSES = {
    "version": "1",
    "immediate_response": f"우산，사과。우산; 포도 포도 {FREE_TEXT}",
    "delayed_response": "사과\ufeff기차",
}


class RecallFakeProvider:
    """Local preview and test provider. Builds a valid response with no network client."""

    def __init__(self):
        self.messages = []
        self.fail = False
        self.delay = 0

    async def generate(self, snapshot):
        self.messages.append(user_message(snapshot))
        await asyncio.sleep(self.delay)
        if self.fail:
            raise GuidelineFailure("LLM_TIMEOUT")
        output = safe_output(snapshot)
        for task, note in zip(snapshot["tasks"], output["task_notes"]):
            if task["task_type"] == "trail_making_b" and task.get("measures"):
                note["text"] = tmt_measurement_note(task["measures"])
            elif detail := task.get("recall_detail"):
                note["text"] = recall_measurement_note(detail)
        return output


def upload_detail(api, sid, session, task, numbers, detail):
    _, row, meta = numeric_upload(api, sid, session, task, numbers)
    aid = row["attempt_id"]
    body = {**meta, "recall_detail": detail}
    path = f"/sessions/{sid}/attempts/{aid}/assets"
    files = {"metadata": (None, json.dumps(body), "application/json")}
    response = post(api, path, "detail", files=files)
    if response.status_code == 201:
        row["asset_id"] = response.json()["asset_id"]
        assert post(api, path, "detail", files=files).json() == response.json()
        assert response.json()["received"] == {"kind": "numeric"}
    return response, row


@pytest.fixture
def integration(monkeypatch):
    provider = RecallFakeProvider()
    service = GuidelineService(GuidelineSettings("bedrock", "fake-recall"), provider)
    monkeypatch.setenv("REAL_ANALYZERS", "tmt_recall")
    sent = []

    async def fake_q5(payload):
        sent.append(payload)
        await asyncio.sleep(.02)
        return dict(status="ok", task="Overall", positive_class="MCI_or_Dementia", score=.55,
                    threshold=.52, threshold_mode="selected", positive=True,
                    tmt_b_status="completed", queue_wait_ms=0, execution_ms=0)

    monkeypatch.setattr(tmt_recall, "analyze_pair", fake_q5)
    with TestClient(create_app(service)) as api:
        yield api, provider, sent


def start_recall(api, tag, detail, numbers=RECALL, tasks=PAIR):
    sid, session = create_session(api, tasks, tag)
    rows = []
    for task in (task for task in TASKS if task in tasks):
        attempt, meta, files = input_metadata(task)
        meta["client_session_id"] = session["client_session_id"]
        if "audio_metadata" in meta:
            meta["audio_metadata"]["session_id"] = session["client_session_id"]
        aid = post(api, f"/sessions/{sid}/attempts", task, json=attempt).json()["attempt_id"]
        response = post(api, f"/sessions/{sid}/attempts/{aid}/assets", task,
                        data={"metadata": json.dumps(meta)}, files=files)
        assert response.status_code == 201, response.text
        rows.append(dict(attempt_id=aid, task_type=task, input_status="completed",
                         asset_id=response.json()["asset_id"]))
    if PAIR[0] in tasks:
        rows.append(numeric_upload(api, sid, session, PAIR[0], TMT)[1])
    if PAIR[1] in tasks:
        if detail is None:
            response, row, _ = numeric_upload(api, sid, session, PAIR[1], numbers)
        else:
            response, row = upload_detail(api, sid, session, PAIR[1], numbers, detail)
        assert response.status_code == 201, response.text
        rows.append(row)
    response = submit(api, sid, rows)
    assert response.status_code == 202, response.text
    return sid, response.json()["analysis_id"]


def test_mock_mode_explains_validated_measurements_without_a_provider(monkeypatch):
    monkeypatch.setenv("REAL_ANALYZERS", "")
    service = GuidelineService(GuidelineSettings("mock"))
    assert service.provider is None
    with TestClient(create_app(service)) as api:
        _, jid = start_recall(api, "mock-detail", RESPONSES)
        report = finish_analysis(api, jid)
        assert report["q5_result"]["reason"] == "disabled"
        guide = report["guideline"]
        assert guide["provenance"] == "mock"
        notes = {item["task_type"]: item["text"] for item in guide["task_notes"]}
        assert notes == {
            PAIR[0]: "선을 잇는 데 2분 6초가 걸렸어요. 순서 실수는 2번, 잇지 못한 동그라미는 1개예요.",
            PAIR[1]: "사과는 즉시 회상과 지연 회상에서 모두 기억했어요. 우산은 즉시 회상에서만, 기차는 지연 회상에서만 떠올렸어요.",
        }
        assert FREE_TEXT not in json.dumps(guide, ensure_ascii=False)


def test_recall_detail_preserves_q5_legacy_tasks_and_private_text(integration, caplog):
    api, provider, sent = integration
    tasks = [*TASKS, *PAIR]
    _, old_id = start_recall(api, "old", None, tasks=tasks)
    finish_analysis(api, old_id)
    old = finish_guideline(api, old_id)
    sid, new_id = start_recall(api, "detail", RESPONSES, tasks=tasks)
    first = finish_analysis(api, new_id)
    new = finish_guideline(api, new_id)
    assert new["guideline_status"] == "succeeded"
    assert new["result_revision"] == new["guideline"]["result_revision"] == first["result_revision"]
    assert new["result_revision"] != old["result_revision"]
    assert new["q5_result"] == old["q5_result"]
    assert sent == [{**TMT, **RECALL}, {**TMT, **RECALL}]
    assert new["domains"] == old["domains"]
    assert [row["task_type"] for row in new["task_results"]] == TASKS
    assert [row["metrics"] for row in new["task_results"]] == [row["metrics"] for row in old["task_results"]]
    assert '"recall_detail"' not in provider.messages[0]
    snapshot = json.loads(provider.messages[1].split("<result_data>\n")[1].split("\n</result_data>")[0])
    facts = snapshot["tasks"][-1]["recall_detail"]
    assert facts["immediate"] == {"correct_words": ["우산", "사과"], "out_of_list_count": 4, "duplicate_count": 2}
    assert facts["delayed"] == {"correct_words": ["사과", "기차"], "out_of_list_count": 0, "duplicate_count": 0}
    assert facts["retained"] == ["사과"]
    assert facts["immediate_only"] == ["우산"]
    assert facts["delayed_only"] == ["기차"]
    notes = {note["task_type"]: note["text"] for note in new["guideline"]["task_notes"]}
    assert notes["trail_making_b"] == tmt_measurement_note(snapshot["tasks"][-2]["measures"])
    assert "순서 실수" in notes["trail_making_b"]
    assert "잇지 못한 동그라미" in notes["trail_making_b"]
    assert notes["delayed_recall"] == (
        "사과는 즉시 회상과 지연 회상에서 모두 기억했어요. "
        "우산은 즉시 회상에서만, 기차는 지연 회상에서만 떠올렸어요."
    )
    assert "recall_detail" not in json.dumps(new)
    store = api.app.state.store
    for text in (*provider.messages, json.dumps(new, ensure_ascii=False), repr(store.__dict__), caplog.text):
        assert "synthetic-contact" not in text
        assert "987654321" not in text
        assert "포도" not in text
    assert api.delete(f"/api/v1/sessions/{sid}").status_code == 204
    assert new_id not in store.jobs
    assert not any(asset["session_id"] == sid for asset in store.assets.values())


def test_mismatched_detail_is_omitted_and_zero_is_valid(integration):
    api, provider, sent = integration
    _, jid = start_recall(api, "mismatch", {**RESPONSES, "delayed_response": "기차"})
    finish_analysis(api, jid)
    assert finish_guideline(api, jid)["guideline_status"] == "succeeded"
    assert sent == [{**TMT, **RECALL}]
    assert '"recall_detail"' not in provider.messages[-1]

    zero = {**RECALL, "immediate_recall_correct": 0, "delayed_recall_correct": 0}
    _, jid = start_recall(api, "zero", dict(version="1", immediate_response="", delayed_response=""), zero)
    finish_analysis(api, jid)
    result = finish_guideline(api, jid)
    assert result["guideline_status"] == "succeeded"
    note = next(n["text"] for n in result["guideline"]["task_notes"] if n["task_type"] == "delayed_recall")
    assert note == "즉시 회상과 지연 회상에서 떠올린 제시 단어가 없었어요."
    assert '"correct_words": []' in provider.messages[-1]
    assert sent[-1] == {**TMT, **zero}


@pytest.mark.parametrize("immediate,delayed,expected", [
    ("기차 우산 사과", "기차 연필",
     "기차는 즉시 회상과 지연 회상에서 모두 기억했어요. 우산과 사과는 즉시 회상에서만, 연필은 지연 회상에서만 떠올렸어요."),
    ("사과 기차", "", "사과와 기차는 즉시 회상에서만 떠올렸어요."),
    ("", "연필 거울", "연필과 거울은 지연 회상에서만 떠올렸어요."),
    ("우산", "우산", "우산은 즉시 회상과 지연 회상에서 모두 기억했어요."),
    ("포도 포도", "수박", "즉시 회상과 지연 회상에서 떠올린 제시 단어가 없었어요."),
])
def test_recall_measurement_note(immediate, delayed, expected):
    detail = analyze_recall_detail("demo_delayed_recall_v1", immediate, delayed).snapshot()
    assert recall_measurement_note(detail) == expected


@pytest.mark.parametrize("detail", [
    {**RESPONSES, "version": "2"},
    {**RESPONSES, "immediate_response": []},
    {**RESPONSES, "additional": FREE_TEXT},
    {**RESPONSES, "immediate_response": FREE_TEXT + "a" * 1024},
    {**RESPONSES, "immediate_response": "한" * 683},
    {**RESPONSES, "immediate_response": "a " * 251},
])
def test_invalid_details_have_safe_errors(integration, detail, caplog):
    api, _, _ = integration
    sid, session = create_session(api, PAIR)
    response, _ = upload_detail(api, sid, session, PAIR[1], RECALL, detail)
    assert response.status_code == 422
    assert response.json()["error"]["code"] == "INPUT_ASSET_MISMATCH"
    assert "987654321" not in response.text + caplog.text


def test_detail_is_rejected_for_aborted_recall_and_other_tasks(integration):
    api, _, _ = integration
    sid, session = create_session(api, PAIR)
    response, _ = upload_detail(api, sid, session, PAIR[1], {**RECALL, "recall_status": "aborted"}, RESPONSES)
    assert response.status_code == 422
    response, _ = upload_detail(api, sid, session, PAIR[0], TMT, RESPONSES)
    assert response.status_code == 422


def test_missing_recall_task_has_no_detail(integration):
    api, provider, sent = integration
    _, jid = start_recall(api, "skipped", None, tasks=PAIR[:1])
    finish_analysis(api, jid)
    assert finish_guideline(api, jid)["q5_result"]["reason"] == "missing_task"
    assert '"recall_detail"' not in provider.messages[-1]
    assert not sent


def test_recall_detail_revision_and_retry_are_stable(integration):
    api, provider, sent = integration
    provider.fail = True
    _, jid = start_recall(api, "retry", RESPONSES)
    first = finish_analysis(api, jid)
    failed = finish_guideline(api, jid)
    assert failed["guideline_status"] == "failed"
    provider.fail = False
    retry = post(api, f"/analyses/{jid}/guideline/retry", "retry")
    settled = finish_guideline(api, jid)
    assert settled["guideline_status"] == "succeeded"
    assert retry.json()["result_revision"] == settled["result_revision"] == first["result_revision"]
    assert len(provider.messages) == 2 and provider.messages[0] == provider.messages[1]
    assert sent == [{**TMT, **RECALL}]


def test_cancelling_removes_job_detail_and_late_guideline(integration):
    api, provider, _ = integration
    provider.delay = 10
    sid, jid = start_recall(api, "cancel", RESPONSES)
    finish_analysis(api, jid)
    assert api.post(f"/api/v1/analyses/{jid}/cancel").status_code == 200
    assert api.get(f"/api/v1/analyses/{jid}").json()["status"] == "cancelled"
    assert "recall_detail" not in api.app.state.store.jobs[jid]
    assert post(api, f"/analyses/{jid}/guideline/retry", "retry").status_code == 409
    assert api.delete(f"/api/v1/sessions/{sid}").status_code == 204


def test_demo_list_and_tokenization_match_flutter():
    root = Path(__file__).resolve().parents[2]
    source = (root / "lib/features/screening/domain/q5_input.dart").read_text(encoding="utf-8")
    dart_words = tuple(re.findall(r"'([^']+)'", source.split("const demoRecallWords = [")[1].split("];")[0]))
    detail = analyze_recall_detail("demo_delayed_recall_v1", "우산,사과\ufeff기차", "우산\u0085사과 연필")
    assert detail.presented_words == dart_words
    assert detail.immediate.correct_words == ("우산", "사과", "기차")
    assert detail.delayed.correct_words == ("연필",)
