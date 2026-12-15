"""인지 건강 프로그램 '오늘 활동 완료' 짧은 설명 API(2026-11-30)."""
import asyncio
import json
from types import SimpleNamespace

from fastapi.testclient import TestClient

from backend.app.guidelines import GuidelineService, GuidelineSettings
from backend.app.main import create_app
from backend.app.program_summary import ProgramSummaryRequest, summarize, validate_text

BODY = {"activities": [
    {"title": "글씨 색 고르기", "domain": "계획·집행", "answered": 6, "correct": 5,
     "level_from": "하", "level_to": "중"},
    {"title": "생활 분류", "domain": "의미기억", "answered": 6, "correct": 4,
     "level_from": "중", "level_to": "중"},
]}


def _reply(first, second=None, stop="end_turn"):
    """모델 응답 하나: JSON {first, second}(second 가 None 이면 first 를 글 그대로)."""
    text = first if second is None else json.dumps({"first": first, "second": second}, ensure_ascii=False)
    return SimpleNamespace(stop_reason=stop, content=[SimpleNamespace(type="text", text=text)])


# 생각만 하다 출력 한도에 닿은 응답(본문 없음) — 2026-11-30 점검에서 절반쯤 이랬다.
THINKING_ONLY = SimpleNamespace(stop_reason="max_tokens",
                                content=[SimpleNamespace(type="thinking", thinking="")])


class _Client:
    """Bedrock 대신 정해진 응답을 차례로 돌려주는 가짜 클라이언트(호출 내용도 기록)."""

    def __init__(self, *replies):
        self.replies, self.calls = list(replies), []
        self.messages = self

    async def create(self, **kwargs):
        self.calls.append(kwargs)
        return self.replies[min(len(self.calls), len(self.replies)) - 1]


def _service(*replies):
    client = _Client(*replies)
    provider = SimpleNamespace(client=lambda: client)
    settings = GuidelineSettings("bedrock", "test-model")
    return GuidelineService(settings, provider=provider), client


def test_mock_mode_returns_template_from_the_record():
    with TestClient(create_app(GuidelineService(GuidelineSettings("mock")))) as api:
        response = api.post("/api/v1/program-summaries", json=BODY)
    assert response.status_code == 200
    data = response.json()
    assert data["provenance"] == "template"
    assert data["text"] == "오늘 2가지 활동에서 12문제 중 9문제를 맞혔어요.\n글씨 색 고르기의 난이도가 한 단계 올랐어요."


def test_llm_text_is_used_when_it_passes_checks_and_only_the_record_is_sent():
    service, client = _service(_reply("글씨 색 고르기에서 5문제를 맞히셨어요.", "다음에도 천천히 이어가요."))
    data = asyncio.run(summarize(service, ProgramSummaryRequest.model_validate(BODY)))
    assert data == {"text": "글씨 색 고르기에서 5문제를 맞히셨어요.\n다음에도 천천히 이어가요.",
                    "provenance": "llm"}
    call = client.calls[0]
    sent = call["messages"][0]["content"]
    assert "글씨 색 고르기" in sent and "session" not in sent and "id" not in sent
    # 생각에 한도를 다 쓰지 않도록 넉넉한 한도 + 짧은 생각 + 두 문장 JSON.
    assert call["max_tokens"] >= 4000
    assert call["output_config"]["effort"] == "low"
    assert call["output_config"]["format"]["schema"]["required"] == ["first", "second"]


def test_quotes_around_activity_names_are_removed_not_rejected():
    service, _ = _service(_reply('"글씨 색 고르기"에서 5문제를 맞혔어요.', "‘생활 분류’도 이어서 해 봐요."))
    data = asyncio.run(summarize(service, ProgramSummaryRequest.model_validate(BODY)))
    assert data == {"text": "글씨 색 고르기에서 5문제를 맞혔어요.\n생활 분류도 이어서 해 봐요.",
                    "provenance": "llm"}


def test_thinking_only_or_rejected_reply_is_retried_once():
    good = _reply("글씨 색 고르기 난이도가 올랐어요.", "다음에도 함께해요.")
    for first in (THINKING_ONLY, _reply("치매 위험이 낮아요.", "좋아요.")):
        service, client = _service(first, good)
        data = asyncio.run(summarize(service, ProgramSummaryRequest.model_validate(BODY)))
        assert data["provenance"] == "llm" and len(client.calls) == 2
    # 두 번 다 탈락하면 정해진 문장(더 부르지 않는다).
    service, client = _service(THINKING_ONLY)
    data = asyncio.run(summarize(service, ProgramSummaryRequest.model_validate(BODY)))
    assert data["provenance"] == "template" and len(client.calls) == 2


def test_unsafe_or_long_llm_text_falls_back_to_template():
    request = ProgramSummaryRequest.model_validate(BODY)
    for bad in ("치매 위험이 낮아요.", "정답률 90%예요.", "7문제를 맞혔어요.", "가" * 120,
                "- 목록\n- 형식"):
        assert validate_text(bad, request) is None, bad
        service, _ = _service(_reply(bad, "다음에도 해요."))
        assert asyncio.run(summarize(service, request))["provenance"] == "template"
    # JSON 이 아닌 글도 정해진 문장으로.
    service, _ = _service(_reply("그냥 글이에요."))
    assert asyncio.run(summarize(service, request))["provenance"] == "template"


def test_request_rejects_extra_fields_and_bad_levels():
    with TestClient(create_app(GuidelineService(GuidelineSettings("mock")))) as api:
        bad = {"activities": [{**BODY["activities"][0], "session_id": "x"}]}
        assert api.post("/api/v1/program-summaries", json=bad).status_code in (400, 422)
        bad = {"activities": [{**BODY["activities"][0], "level_to": "최상"}]}
        assert api.post("/api/v1/program-summaries", json=bad).status_code in (400, 422)
        assert api.post("/api/v1/program-summaries", json={"activities": []}).status_code in (400, 422)
