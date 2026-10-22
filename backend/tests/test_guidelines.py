import asyncio
import copy
import json
import time

import httpx
import pytest
from fastapi.testclient import TestClient

from backend.app.guidelines import (DOMAINS, TASKS, GeneratedGuideline, GuidelineFailure,
    GuidelineService, GuidelineSettings, OpenAIGuidelineProvider, approved_snapshot, validate_output)
from backend.app.main import create_app
from backend.tests.test_api import make_job


def safe_output(snapshot):
    return dict(overall_summary="데모 결과를 살펴보는 안내입니다.",
        domain_guidance=[dict(domain_id=d["domain_id"], text="데모 활동 예시입니다." if d["status"] == "evaluated" else "미평가 영역입니다.") for d in snapshot["domains"]],
        task_notes=[dict(task_type=t["task_type"], text="데모 입력 예시입니다." if t["status"] == "succeeded" else "미평가 검사입니다.") for t in snapshot["tasks"]],
        next_steps=["편안한 곳에서 활동을 연습해보세요."])


class FakeProvider:
    def __init__(self, fail=False, delay=0):
        self.calls = 0
        self.fail, self.delay = fail, delay
        self.cancelled = False

    async def generate(self, snapshot):
        self.calls += 1
        try:
            await asyncio.sleep(self.delay)
        except asyncio.CancelledError:
            self.cancelled = True
            raise
        if self.fail:
            raise GuidelineFailure("LLM_TIMEOUT")
        return safe_output(snapshot)


def start_job(api):
    sid, jid, _ = make_job(api)
    api.get(f"/api/v1/analyses/{jid}")
    first = api.get(f"/api/v1/analyses/{jid}").json()
    assert first["status"] == "succeeded"
    assert first["guideline_status"] == "pending"
    return sid, jid, first


def finish(api, jid):
    for _ in range(100):
        value = api.get(f"/api/v1/analyses/{jid}").json()
        if value["guideline_status"] != "pending":
            return value
        time.sleep(.005)
    raise AssertionError("guideline did not settle")


def test_generate_once_preserves_mock_scores_and_adds_server_provenance():
    provider = FakeProvider()
    service = GuidelineService(GuidelineSettings("openai", "test-model"), provider)
    with TestClient(create_app(service)) as api:
        sid, jid, first = start_job(api)
        final = finish(api, jid)
        assert final["task_results"] == first["task_results"]
        assert final["domains"] == first["domains"]
        assert final["recommendations"] == first["recommendations"]
        assert final["analysis_mode"] == "mock"
        assert final["guideline"]["provenance"] == "llm"
        assert final["guideline"]["analysis_id"] == jid
        assert final["guideline"]["result_revision"] == first["result_revision"]
        assert final["guideline"]["input_analysis_mode"] == "mock"
        assert len(final["guideline"]["task_notes"]) == 5
        for _ in range(3):
            api.get(f"/api/v1/analyses/{jid}")
        assert provider.calls == 1


def test_failure_retry_deduplicates_without_rerunning_screening():
    provider = FakeProvider(fail=True)
    service = GuidelineService(GuidelineSettings("openai", "test-model"), provider)
    with TestClient(create_app(service)) as api:
        _, jid, first = start_job(api)
        failed = finish(api, jid)
        assert failed["status"] == "succeeded" and failed["guideline"] is None
        assert failed["guideline_error_code"] == "LLM_TIMEOUT"
        provider.fail = False
        path = f"/api/v1/analyses/{jid}/guideline/retry"
        response = api.post(path, headers={"Idempotency-Key": "retry_1"})
        assert response.status_code == 200
        assert api.post(path, headers={"Idempotency-Key": "retry_1"}).json() == response.json()
        final = finish(api, jid)
        assert final["guideline_status"] == "succeeded" and provider.calls == 2
        assert final["task_results"] == first["task_results"]


def test_cancel_and_delete_discard_late_generation():
    provider = FakeProvider(delay=10)
    service = GuidelineService(GuidelineSettings("openai", "test-model"), provider)
    with TestClient(create_app(service)) as api:
        sid, jid, _ = start_job(api)
        api.post(f"/api/v1/analyses/{jid}/cancel")
        assert api.get(f"/api/v1/analyses/{jid}").json()["status"] == "cancelled"
        assert api.post(f"/api/v1/analyses/{jid}/guideline/retry", headers={"Idempotency-Key": "x"}).status_code == 409
        api.delete(f"/api/v1/sessions/{sid}")
        assert api.get(f"/api/v1/analyses/{jid}").status_code == 404


def test_retry_budget_and_pending_retry_do_not_duplicate_provider_calls():
    provider = FakeProvider(fail=True, delay=.01)
    service = GuidelineService(GuidelineSettings("openai", "test-model"), provider)
    with TestClient(create_app(service)) as api:
        _, jid, _ = start_job(api)
        path = f"/api/v1/analyses/{jid}/guideline/retry"
        finish(api, jid)
        for i in range(2):
            assert api.post(path, headers={"Idempotency-Key": f"retry_{i}"}).status_code == 200
            api.post(path, headers={"Idempotency-Key": f"pending_{i}"})
            finish(api, jid)
        assert api.post(path, headers={"Idempotency-Key": "over_limit"}).status_code == 429
        assert provider.calls == 3


@pytest.mark.parametrize("code,status", [("LLM_AUTH_ERROR", 401), ("LLM_RATE_LIMIT", 429), ("LLM_PROVIDER_ERROR", 500)])
def test_openai_errors_do_not_echo_response_or_key(code, status):
    provider = OpenAIGuidelineProvider(GuidelineSettings("openai", "test-model", "synthetic-key"),
        httpx.MockTransport(lambda r: httpx.Response(status, text="sensitive upstream error")))
    with pytest.raises(GuidelineFailure) as failure:
        asyncio.run(provider.generate({}))
    assert str(failure.value) == code


@pytest.mark.parametrize("status,error,expected", [
    (429, {"code": "insufficient_quota"}, "LLM_QUOTA_EXHAUSTED"),
    (429, {"code": "credit_balance_exhausted"}, "LLM_QUOTA_EXHAUSTED"),
    (429, {"code": "project_spend_limit_exceeded"}, "LLM_QUOTA_EXHAUSTED"),
    (429, {"type": "insufficient_quota"}, "LLM_QUOTA_EXHAUSTED"),
    (429, {"code": "rate_limit_exceeded"}, "LLM_RATE_LIMIT"),
    (403, {}, "LLM_PERMISSION_ERROR"),
    (404, {"code": "model_not_found"}, "LLM_MODEL_UNAVAILABLE"),
    (400, {"code": "invalid_json_schema"}, "LLM_REQUEST_ERROR"),
])
def test_provider_failure_classification_is_safe(status, error, expected):
    provider = OpenAIGuidelineProvider(GuidelineSettings("openai", "test-model", "synthetic-key"),
        httpx.MockTransport(lambda r: httpx.Response(status, json={"error": {
            **error, "message": "must never appear in failure"}})))
    with pytest.raises(GuidelineFailure) as failure:
        asyncio.run(provider.generate({}))
    assert str(failure.value) == expected


@pytest.mark.parametrize("error,diagnostic", [
    ({"code": "invalid_json_schema", "param": "text.format.schema"},
     "code=invalid_json_schema param=text.format.schema"),
    ({"code": "unsupported_parameter", "param": "store"},
     "code=unsupported_parameter param=store"),
    ({"code": "private-code", "param": "private-param"}, "code=other param=other"),
    ({"code": {"private": "value"}, "param": ["private"]}, "code=other param=other"),
])
def test_provider_diagnostics_allowlist_only(error, diagnostic, caplog):
    provider = OpenAIGuidelineProvider(GuidelineSettings("openai", "test-model", "synthetic-key"),
        httpx.MockTransport(lambda r: httpx.Response(400, json={"error": {
            **error, "message": "private-message"}})))
    with pytest.raises(GuidelineFailure, match="LLM_REQUEST_ERROR"):
        asyncio.run(provider.generate({"private-input": "private-content"}))
    assert "guideline_provider_rejected http_status=400 " + diagnostic in caplog.text
    for secret in ("private-code", "private-param", "private-message", "private-input",
                   "private-content", "synthetic-key"):
        assert secret not in caplog.text


@pytest.mark.parametrize("body,reason", [
    ({"error": {"code": None, "param": None, "message": "Invalid schema: private-name"}}, "schema_rejected"),
    ({"error": {"message": "Your organization must be verified. private-name"}}, "organization_verification"),
    ({"error": {"message": "Unsupported parameter: private-name"}}, "unsupported_parameter"),
    ({"error": {"message": "This model does not support private-name"}}, "unsupported_value"),
    ({"error": {"message": "Country not supported private-name"}}, "region_restriction"),
    ({"error": {"message": "The model does not exist private-name"}}, "model_access"),
    ({"error": {"message": "private-name"}}, "unclassified"),
    ({"error": {"message": ["private-name"]}}, "no_message"),
    ({"detail": "private-name"}, "unexpected_json"),
    ("private-name", "non_json"),
])
def test_provider_message_hints_never_echo_message(body, reason, caplog):
    response = httpx.Response(400, text=body) if isinstance(body, str) else httpx.Response(400, json=body)
    provider = OpenAIGuidelineProvider(GuidelineSettings("openai", "test-model", "synthetic-key"),
        httpx.MockTransport(lambda r: response))
    with pytest.raises(GuidelineFailure, match="LLM_REQUEST_ERROR"):
        asyncio.run(provider.generate({}))
    assert "reason=" + reason in caplog.text
    assert "private-name" not in caplog.text and "synthetic-key" not in caplog.text


def test_diagnostic_command_uses_synthetic_facts_and_prints_no_output(capsys):
    from backend.check_guideline import check
    provider = FakeProvider()
    service = GuidelineService(GuidelineSettings("openai", "test-model"), provider)
    assert asyncio.run(check(service)) == 0
    assert capsys.readouterr().out == "guideline_check status=succeeded code=none\n"
    assert provider.calls == 1


def test_diagnostic_command_missing_key_never_calls_provider(monkeypatch, capsys):
    from backend.check_guideline import main
    monkeypatch.delenv("OPENAI_API_KEY", raising=False)
    monkeypatch.setenv("GUIDELINE_MODE", "openai")
    assert main([]) == 1
    assert capsys.readouterr().out == "guideline_check status=failed code=LLM_NOT_CONFIGURED\n"


def test_network_check_never_sends_key_or_echoes_proxy_or_body(monkeypatch, capsys):
    from backend.check_guideline import check_network
    monkeypatch.setenv("OPENAI_API_KEY", "private-key")
    monkeypatch.setenv("HTTPS_PROXY", "http://private-user:private-pass@private-host")
    calls = []
    def respond(request):
        assert "authorization" not in request.headers
        assert "private-key" not in str(request.headers)
        calls.append((request.method, request.url.path))
        return httpx.Response(400, text="private-body", headers={"x-request-id": "private-id"})
    assert asyncio.run(check_network(httpx.MockTransport(respond))) == 0
    assert calls == [("GET", "/v1/models"), ("POST", "/v1/responses")]
    output = capsys.readouterr().out
    assert "HTTPS_PROXY_SET=true" in output
    assert "status=400 format=non_json request_id_present=true" in output
    assert "private-" not in output


def test_network_check_connection_exception_does_not_echo_message(capsys):
    from backend.check_guideline import check_network
    def respond(request):
        raise httpx.ConnectError("private-proxy-password")
    asyncio.run(check_network(httpx.MockTransport(respond)))
    output = capsys.readouterr().out
    assert output.count("failure=connection_error") == 2
    assert "private" not in output


@pytest.mark.parametrize("status,body,kind", [(200, {"data": []}, "json"),
    (401, {"error": {"message": "private-body"}}, "json"), (400, "private-body", "non_json")])
def test_auth_probe_is_read_only_and_hides_key_response(status, body, kind, capsys):
    from backend.check_guideline import check_auth
    calls = []
    def respond(request):
        calls.append(request)
        assert request.method == "GET" and request.url.path == "/v1/models"
        assert request.headers["Authorization"] == "Bearer private-key"
        return httpx.Response(status, text=body) if isinstance(body, str) else httpx.Response(status, json=body)
    assert asyncio.run(check_auth("private-key", httpx.MockTransport(respond))) == (0 if status == 200 else 1)
    output = capsys.readouterr().out
    assert len(calls) == 1
    assert "auth_probe status=" + str(status) + " format=" + kind in output
    assert "private" not in output


@pytest.mark.parametrize("key", ["", "private\nkey", "한글키", "Bearer private-key"])
def test_auth_probe_rejects_missing_or_malformed_key_without_request(key, capsys):
    from backend.check_guideline import check_auth
    def reject(request):
        raise AssertionError("must not send malformed key")
    assert asyncio.run(check_auth(key, httpx.MockTransport(reject))) == 1
    output = capsys.readouterr().out
    assert "failure=" in output and "private" not in output and "한글" not in output


def test_responses_request_uses_strict_schema_and_minimal_snapshot():
    source = {"task_results": [{"task_type": "clock_drawing", "status": "succeeded", "metrics": {"secret": "do not send"}}],
              "domains": [], "session_id": "not-sent", "raw_audio": "not-sent"}
    snapshot = approved_snapshot(source)
    def respond(request):
        body = json.loads(request.content)
        assert request.url == "https://api.openai.com/v1/responses"
        assert body["store"] is False
        assert body["text"]["format"]["strict"] is True
        assert body["text"]["format"]["schema"] == GeneratedGuideline.model_json_schema()
        assert json.loads(body["input"]) == snapshot
        assert "not-sent" not in body["input"] and "secret" not in body["input"]
        return httpx.Response(200, json={"status": "completed", "output": [{"type": "message", "content": [
            {"type": "output_text", "text": json.dumps(safe_output(snapshot))}]}]})
    provider = OpenAIGuidelineProvider(GuidelineSettings("openai", "test-model", "synthetic-key"), httpx.MockTransport(respond))
    assert asyncio.run(provider.generate(snapshot)) == safe_output(snapshot)


@pytest.mark.parametrize("payload,code", [
    ({"status": "incomplete", "output": []}, "LLM_INCOMPLETE"),
    ({"status": "completed", "output": [{"type": "message", "content": [{"type": "refusal"}]}]}, "LLM_REFUSED"),
    ({"status": "completed", "output": []}, "LLM_INVALID_OUTPUT"),
])
def test_refusal_and_incomplete_are_failures(payload, code):
    provider = OpenAIGuidelineProvider(GuidelineSettings("openai", "test-model", "synthetic-key"),
        httpx.MockTransport(lambda r: httpx.Response(200, json=payload)))
    with pytest.raises(GuidelineFailure, match=code):
        asyncio.run(provider.generate({}))


@pytest.mark.parametrize("bad", ["정상입니다", "점수 90점", "치매입니다", "저하 위험", "치료를 보장합니다"])
def test_unsafe_output_is_not_displayed(bad):
    snapshot = approved_snapshot({"task_results": [], "domains": []})
    payload = safe_output(snapshot)
    payload["overall_summary"] = "데모 " + bad
    with pytest.raises(GuidelineFailure):
        validate_output(payload, snapshot)


def test_fact_mismatch_unassessed_and_missing_configuration():
    snapshot = approved_snapshot({"task_results": [], "domains": []})
    payload = safe_output(snapshot)
    payload["domain_guidance"][0]["text"] = "활동을 살펴보세요."
    with pytest.raises(GuidelineFailure):
        validate_output(payload, snapshot)
    payload = safe_output(snapshot)
    payload["task_notes"][0]["task_type"] = "invented"
    with pytest.raises(GuidelineFailure):
        validate_output(payload, snapshot)
    service = GuidelineService(GuidelineSettings("openai"))
    result = asyncio.run(service.generate({"analysis_id": "a", "task_results": [], "domains": []}))
    assert result["guideline_error_code"] == "LLM_NOT_CONFIGURED" and result["guideline"] is None
