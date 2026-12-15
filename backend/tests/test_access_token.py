"""HTTPS 공개 주소용 앱 접근 토큰(APP_ACCESS_TOKEN / X-App-Token)."""
from fastapi.testclient import TestClient

from backend.app.main import create_app


def client(monkeypatch, token):
    if token is None:
        monkeypatch.delenv("APP_ACCESS_TOKEN", raising=False)
    else:
        monkeypatch.setenv("APP_ACCESS_TOKEN", token)
    return TestClient(create_app())


def test_without_token_setting_everything_stays_open(monkeypatch):
    c = client(monkeypatch, None)
    assert c.get("/api/v1/programs").status_code == 200
    assert c.get("/api/v1/health").status_code == 200


def test_token_required_for_api_but_health_stays_open(monkeypatch):
    c = client(monkeypatch, "demo-token-for-test")
    assert c.get("/api/v1/health").status_code == 200
    for headers in ({}, {"X-App-Token": "wrong"}, {"X-App-Token": ""}):
        r = c.get("/api/v1/programs", headers=headers)
        assert r.status_code == 401
        assert r.json() == {"error": {"code": "UNAUTHORIZED", "retryable": False}}
    ok = c.get("/api/v1/programs", headers={"X-App-Token": "demo-token-for-test"})
    assert ok.status_code == 200


def test_rejects_upload_before_reading_body(monkeypatch):
    c = client(monkeypatch, "demo-token-for-test")
    # 13 MB 한도를 넘는 본문이라도 토큰이 없으면 413 이 아니라 401(본문 버퍼링 전 거절).
    r = c.post("/api/v1/sessions/s/attempts/a/assets", content=b"x" * (14 * 1024 * 1024))
    assert r.status_code == 401
    created = c.post(
        "/api/v1/sessions",
        headers={"X-App-Token": "demo-token-for-test", "Idempotency-Key": "k1"},
        json={},
    )
    assert created.status_code != 401


def test_blank_token_setting_is_treated_as_off(monkeypatch):
    c = client(monkeypatch, "   ")
    assert c.get("/api/v1/programs").status_code == 200
