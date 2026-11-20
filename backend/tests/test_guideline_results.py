"""결과를 넣은 LLM 가이드라인: 승인된 입력, 출력 검증, Bedrock(Claude) 제공자. 합성 데이터만 사용."""
import asyncio
import json
from types import SimpleNamespace

import anthropic
import httpx2
import pytest
from fastapi.testclient import TestClient

from backend.app.guideline_bedrock import BedrockGuidelineProvider
from backend.app.guidelines import (LIMITATIONS_MIXED, OUTPUT_SCHEMA, PROMPT_VERSION, SYSTEM_PROMPT,
    GuidelineFailure, GuidelineService, GuidelineSettings, approved_snapshot, validate_output)
from backend.app.main import create_app
from backend.tests.test_guidelines import FakeProvider, finish, start_job

PRIMARY, FALLBACK = "anthropic.claude-opus-5-5", "anthropic.claude-opus-4-8"
SETTINGS = GuidelineSettings("bedrock", PRIMARY, "", timeout_seconds=80, region="ap-northeast-2",
                             fallback_model=FALLBACK)
CDT_ROW = {"task_type": "clock_drawing", "status": "succeeded", "analysis_mode": "model",
           "scoring_system": "nhats_cdt_0_5", "raw_score": 4.0, "max_score": 5.0, "attempt_id": "att_private",
           "metrics": {"class_probabilities": [0.1] * 6}, "model_version": "cdt_ens10_v1",
           "quality_flags": ["research_model_not_diagnostic", "trained_on_paper_scans"]}
SPEECH_ROW = {"task_type": "semantic_fluency", "status": "succeeded", "analysis_mode": "model",
              "scoring_system": "p2_voice_p_mci_or_dementia_0_1", "raw_score": 0.42, "max_score": 1.0,
              "quality_flags": ["positive_class_mci_or_dementia", "threshold_not_calibrated_for_korean"]}
MOCK_ROW = {"task_type": "picture_description", "status": "succeeded", "scoring_system": "demo_only",
            "raw_score": None, "max_score": None, "quality_flags": ["mock_analysis"]}
DOMAIN_ROWS = [{"domain_id": "visuospatial", "status": "evaluated", "level": "demo_example",
                "supporting_tasks": ["clock_drawing"]},
               {"domain_id": "language", "status": "evaluated", "level": "demo_example",
                "supporting_tasks": ["picture_description"]}]


def result(**extra):
    return {"analysis_id": "a1", "session_id": "sess_private",
            "task_results": [CDT_ROW, MOCK_ROW, SPEECH_ROW], "domains": DOMAIN_ROWS, **extra}


def good_output(snapshot):
    def task_text(t):
        if t["status"] != "succeeded" or t["source"] == "not_submitted":
            return "이번에는 하지 않아 미평가예요."
        if t["source"] == "mock":
            return "고정 예시 결과예요."
        if "score" in t:
            return f"{t['max_score']}점 만점에 {t['score']}점인 참고 결과예요."
        return "연구용 모델의 참고 결과예요."

    def domain_text(d):
        if d["status"] != "evaluated":
            return "미평가 영역이에요."
        return "예시 결과예요." if d["basis"] == "mock" else "참고 결과예요."

    return {"overall_summary": "선별 참고용 안내예요. 예시 결과도 섞여 있어요.",
            "domain_guidance": [{"domain_id": d["domain_id"], "text": domain_text(d)} for d in snapshot["domains"]],
            "task_notes": [{"task_type": t["task_type"], "text": task_text(t)} for t in snapshot["tasks"]],
            "next_steps": ["편안할 때 인지 건강 프로그램을 해 보세요."]}


def test_snapshot_sends_point_scale_scores_and_fixed_notes_only():
    snapshot = approved_snapshot(result())
    tasks = {t["task_type"]: t for t in snapshot["tasks"]}
    assert tasks["clock_drawing"] == {"task_type": "clock_drawing", "status": "succeeded", "source": "model",
                                      "score": 4, "max_score": 5,
                                      "notes": ["연구용 모델의 참고 결과", "종이에 그린 시계 그림으로 학습한 모델"]}
    assert "score" not in tasks["semantic_fluency"]  # 확률형 출력은 숫자를 보내지 않는다
    assert tasks["semantic_fluency"]["notes"] == ["한국어 기준값은 아직 맞추지 않음"]
    assert tasks["picture_description"] == {"task_type": "picture_description", "status": "succeeded",
                                            "source": "mock"}
    assert tasks["trail_making_b"] == {"task_type": "trail_making_b", "status": "not_evaluated",
                                       "source": "not_submitted"}
    domains = {d["domain_id"]: d for d in snapshot["domains"]}
    assert domains["visuospatial"]["basis"] == "model" and domains["language"]["basis"] == "mock"
    assert domains["attention"] == {"domain_id": "attention", "status": "not_evaluated"}
    assert snapshot["analysis_mode"] == "mixed" and snapshot["scores_available"] is True
    text = json.dumps(snapshot, ensure_ascii=False)
    for private in ("sess_private", "att_private", "0.42", "class_probabilities", "cdt_ens10_v1",
                    "positive_class", "demo_example", "mock_analysis"):
        assert private not in text


def test_snapshot_paired_tmt_recall_sends_follow_up_flag_without_numbers():
    snapshot = approved_snapshot(result(q5_result={"status": "ok", "task": "Overall", "score": 0.73,
                                                   "threshold": 0.5, "positive": True}))
    assert snapshot["paired_tmt_recall"] == {"status": "evaluated", "follow_up_suggested": True}
    assert "0.73" not in json.dumps(snapshot)
    missing = approved_snapshot(result(q5_result={"status": "not_evaluated", "reason": "missing_task"}))
    assert missing["paired_tmt_recall"] == {"status": "not_evaluated"}


def test_validate_allows_data_scores_only_and_requires_labels():
    snapshot = approved_snapshot(result())
    assert validate_output(good_output(snapshot), snapshot)["task_notes"][0]["text"] == \
        "5점 만점에 4점인 참고 결과예요."
    cases = [
        (("task_notes", 0), "5점 만점에 3점이에요.", "LLM_UNSAFE_OUTPUT"),   # 데이터에 없는 숫자
        (("task_notes", 1), "그림 설명을 잘했어요.", "LLM_FACT_MISMATCH"),    # 예시인데 '예시' 없음
        (("task_notes", 3), "선 잇기를 했어요.", "LLM_FACT_MISMATCH"),        # 하지 않은 검사인데 '미평가' 없음
        (("task_notes", 0), "정상 범위의 참고 결과예요.", "LLM_UNSAFE_OUTPUT"),
        (("domain_guidance", 1), "언어 능력이 좋아요.", "LLM_FACT_MISMATCH"),
    ]
    for (key, index), text, code in cases:
        payload = good_output(snapshot)
        payload[key][index]["text"] = text
        with pytest.raises(GuidelineFailure, match=code):
            validate_output(payload, snapshot)
    payload = good_output(snapshot)
    payload["next_steps"] = ["하루 10분씩 해 보세요."]
    with pytest.raises(GuidelineFailure, match="LLM_UNSAFE_OUTPUT"):
        validate_output(payload, snapshot)


class FakeMessages:
    def __init__(self, plan):
        self.plan, self.calls = list(plan), []

    async def create(self, **kwargs):
        self.calls.append(kwargs)
        step = self.plan.pop(0)
        if isinstance(step, Exception):
            raise step
        return step


class FakeClient:
    def __init__(self, plan):
        self.messages = FakeMessages(plan)


def message(payload=None, stop="end_turn"):
    content = [SimpleNamespace(type="thinking", thinking="")]
    if payload is not None:
        content.append(SimpleNamespace(type="text", text=json.dumps(payload, ensure_ascii=False)))
    return SimpleNamespace(stop_reason=stop, content=content)


def status_error(cls, code):
    request = httpx2.Request("POST", "https://bedrock-mantle.ap-northeast-2.api.aws/anthropic/v1/messages")
    return cls("private-message", response=httpx2.Response(code, request=request),
               body={"message": "private-message"})


def provider(plan):
    return BedrockGuidelineProvider(SETTINGS, client=FakeClient(plan))


def test_bedrock_request_uses_system_prompt_schema_and_snapshot_only():
    snapshot = approved_snapshot(result())
    p = provider([message(good_output(snapshot))])
    payload = asyncio.run(p.generate(snapshot))
    assert payload.pop("_model") == PRIMARY and payload == good_output(snapshot)
    call = p.client().messages.calls[0]
    assert call["model"] == PRIMARY and call["system"] == SYSTEM_PROMPT
    assert call["output_config"] == {"effort": "low", "format": {"type": "json_schema", "schema": OUTPUT_SCHEMA}}
    sent = call["messages"][0]["content"]
    assert json.dumps(snapshot, ensure_ascii=False) in sent and "sess_private" not in sent


@pytest.mark.parametrize("first", [
    message(stop="refusal"),
    status_error(anthropic.NotFoundError, 404),
    status_error(anthropic.PermissionDeniedError, 403),
])
def test_bedrock_falls_back_to_second_model(first):
    snapshot = approved_snapshot(result())
    p = provider([first, message(good_output(snapshot))])
    assert asyncio.run(p.generate(snapshot))["_model"] == FALLBACK
    assert [c["model"] for c in p.client().messages.calls] == [PRIMARY, FALLBACK]


@pytest.mark.parametrize("plan,code", [
    ([status_error(anthropic.AuthenticationError, 401)], "LLM_AUTH_ERROR"),
    ([status_error(anthropic.RateLimitError, 429)], "LLM_RATE_LIMIT"),
    ([status_error(anthropic.BadRequestError, 400)], "LLM_REQUEST_ERROR"),
    ([status_error(anthropic.NotFoundError, 404), status_error(anthropic.PermissionDeniedError, 403)],
     "LLM_PERMISSION_ERROR"),
    ([message(stop="refusal"), message(stop="refusal")], "LLM_REFUSED"),
    ([message(stop="max_tokens")], "LLM_INCOMPLETE"),
    ([message()], "LLM_INVALID_OUTPUT"),
    ([anthropic.CredentialsError("private-message")], "LLM_NOT_CONFIGURED"),
])
def test_bedrock_failures_are_safe_codes(plan, code, caplog):
    with pytest.raises(GuidelineFailure, match=code):
        asyncio.run(provider(plan).generate(approved_snapshot(result())))
    assert "private-message" not in caplog.text


def test_service_with_bedrock_records_provider_model_and_mixed_input():
    snapshot = approved_snapshot(result())
    service = GuidelineService(SETTINGS, provider([message(stop="refusal"), message(good_output(snapshot))]))
    out = asyncio.run(service.generate(result()))
    assert out["guideline_status"] == "succeeded", out["guideline_error_code"]
    g = out["guideline"]
    assert (g["provider"], g["model"], g["input_analysis_mode"]) == ("bedrock", FALLBACK, "mixed")
    assert g["limitations"] == LIMITATIONS_MIXED and g["prompt_version"] == PROMPT_VERSION


def test_bedrock_settings_from_env_and_api_flow(monkeypatch):
    monkeypatch.setenv("GUIDELINE_MODE", "bedrock")
    for name in ("BEDROCK_MODEL", "BEDROCK_FALLBACK_MODEL", "AWS_REGION"):
        monkeypatch.delenv(name, raising=False)
    settings = GuidelineSettings.from_env()
    assert (settings.model, settings.fallback_model, settings.region) == (PRIMARY, FALLBACK, "ap-northeast-2")
    assert isinstance(GuidelineService(settings).provider, BedrockGuidelineProvider)
    fake = FakeProvider()
    with TestClient(create_app(GuidelineService(settings, fake))) as api:
        assert api.get("/api/v1/health").json()["guideline_mode"] == "bedrock"
        _, jid, first = start_job(api)
        final = finish(api, jid)
        assert final["guideline_status"] == "succeeded" and fake.calls == 1
        assert final["guideline"]["provider"] == "bedrock"
        assert final["guideline"]["result_revision"] == first["result_revision"]
