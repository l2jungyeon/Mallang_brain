import asyncio
import copy
import json
import time

import pytest
from fastapi.testclient import TestClient

from backend.app.guidelines import (DOMAINS, TASKS, GuidelineFailure, GuidelineService, GuidelineSettings,
    approved_snapshot, validate_output)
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
    service = GuidelineService(GuidelineSettings("bedrock", "test-model"), provider)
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
    service = GuidelineService(GuidelineSettings("bedrock", "test-model"), provider)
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
    service = GuidelineService(GuidelineSettings("bedrock", "test-model"), provider)
    with TestClient(create_app(service)) as api:
        sid, jid, _ = start_job(api)
        api.post(f"/api/v1/analyses/{jid}/cancel")
        assert api.get(f"/api/v1/analyses/{jid}").json()["status"] == "cancelled"
        assert api.post(f"/api/v1/analyses/{jid}/guideline/retry", headers={"Idempotency-Key": "x"}).status_code == 409
        api.delete(f"/api/v1/sessions/{sid}")
        assert api.get(f"/api/v1/analyses/{jid}").status_code == 404


def test_retry_budget_and_pending_retry_do_not_duplicate_provider_calls():
    provider = FakeProvider(fail=True, delay=.01)
    service = GuidelineService(GuidelineSettings("bedrock", "test-model"), provider)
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


def test_diagnostic_command_uses_synthetic_facts_and_prints_no_output(capsys):
    from backend.check_guideline import check
    provider = FakeProvider()
    service = GuidelineService(GuidelineSettings("bedrock", "test-model"), provider)
    assert asyncio.run(check(service)) == 0
    assert capsys.readouterr().out == "guideline_check status=succeeded code=none model=test-model\n"
    assert provider.calls == 1


@pytest.mark.parametrize("mode", ["mock", "openai"])
def test_diagnostic_command_requires_bedrock_mode_and_never_calls_provider(monkeypatch, capsys, mode):
    from backend.check_guideline import main
    monkeypatch.setenv("GUIDELINE_MODE", mode)
    assert main([]) == 1
    assert "status=failed" in capsys.readouterr().out


def test_diagnostic_command_prints_credential_paths_without_values(monkeypatch, capsys):
    import backend.check_guideline as diagnostic
    monkeypatch.setenv("GUIDELINE_MODE", "bedrock")
    monkeypatch.setenv("AWS_BEARER_TOKEN_BEDROCK", "private-token")

    async def fake_check(service):
        print("guideline_check status=failed code=LLM_PERMISSION_ERROR model=none")
        return 1

    monkeypatch.setattr(diagnostic, "check", fake_check)
    assert diagnostic.main([]) == 1
    output = capsys.readouterr().out
    assert "bearer_token_set=true" in output and "private" not in output


def test_openai_mode_is_removed(monkeypatch):
    monkeypatch.setenv("GUIDELINE_MODE", "openai")
    with pytest.raises(ValueError):
        GuidelineSettings.from_env()
    assert GuidelineService(GuidelineSettings("mock")).provider is None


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
    # 영역 설명은 서버가 쓴다(v11): 평가하지 않은 영역은 항상 '미평가'.
    assert all("미평가" in d["text"] for d in validate_output(payload, snapshot)["domain_guidance"])
    payload = safe_output(snapshot)
    payload["task_notes"][0]["task_type"] = "invented"
    with pytest.raises(GuidelineFailure):
        validate_output(payload, snapshot)
    service = GuidelineService(GuidelineSettings("bedrock"))  # no model configured: no request
    result = asyncio.run(service.generate({"analysis_id": "a", "task_results": [], "domains": []}))
    assert result["guideline_error_code"] == "LLM_NOT_CONFIGURED" and result["guideline"] is None
