"""Single-process, in-memory development Mock API. Never stores raw uploads."""
import asyncio
import copy
import hashlib
import json
import struct
import time
import uuid
from contextlib import asynccontextmanager
from pathlib import Path
from typing import Annotated

from fastapi import FastAPI, File, Form, Header, HTTPException, Request, UploadFile
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse, Response
from starlette.exceptions import HTTPException as StarletteHTTPException

from .models import (AnalysisCreate, AnalysisReceipt, AnalysisSnapshot, AssetReceipt,
                     AttemptCreate, AttemptReceipt, SessionCreate, SessionReceipt,
                     ProgramSummary, Health)
from .validation import MAX_FILE, parse_json, validate_asset
from .guidelines import GuidelineService, approved_snapshot, revision

ROOT = Path(__file__).resolve().parents[2]
FIXTURES = ROOT / "assets" / "mock"
Key = Annotated[str, Header(alias="Idempotency-Key", min_length=1, max_length=240)]


def fail(status, code):
    raise HTTPException(status, detail=code)


def identity(prefix):
    return prefix + "_" + uuid.uuid4().hex


class BodyLimit:
    """Bound upload bytes even without Content-Length, before multipart spooling."""
    def __init__(self, app):
        self.app = app

    async def __call__(self, scope, receive, send):
        if scope["type"] != "http" or scope["method"] not in ("POST", "PUT"):
            return await self.app(scope, receive, send)
        limit = 13 * 1024 * 1024 if scope["path"].endswith("/assets") else 128 * 1024
        chunks, total = [], 0
        while True:
            message = await receive()
            if message["type"] == "http.disconnect":
                return
            body = message.get("body", b"")
            total += len(body)
            if total > limit:
                return await JSONResponse({"error": {"code": "FILE_TOO_LARGE", "retryable": False}}, 413)(scope, receive, send)
            chunks.append(body)
            if not message.get("more_body", False):
                break
        delivered = False

        async def bounded_receive():
            nonlocal delivered
            if not delivered:
                delivered = True
                return {"type": "http.request", "body": b"".join(chunks), "more_body": False}
            return await receive()

        await self.app(scope, bounded_receive, send)


class Store:
    def __init__(self):
        self.lock = asyncio.Lock()
        self.sessions, self.attempts, self.assets, self.jobs, self.keys = {}, {}, {}, {}, {}

    def delete(self, sid):
        self.sessions.pop(sid, None)
        for table in (self.attempts, self.assets, self.jobs):
            for key in [k for k, v in table.items() if v["session_id"] == sid]:
                task = table[key].get("guideline_task")
                if task is not None:
                    task.cancel()
                del table[key]
        for key in [k for k, (_, response) in self.keys.items() if response.get("session_id") == sid]:
            del self.keys[key]

    def prune(self):
        for sid in [k for k, v in self.sessions.items() if time.monotonic() - v["created"] > 600]:
            self.delete(sid)

    def session(self, sid):
        self.prune()
        if sid not in self.sessions:
            fail(404, "SESSION_NOT_FOUND")
        return self.sessions[sid]

    def memo(self, route, key, payload, create):
        fingerprint = hashlib.sha256(json.dumps(payload, sort_keys=True, allow_nan=False).encode()).hexdigest()
        cache_key = (route, key)
        if cache_key in self.keys:
            previous, response = self.keys[cache_key]
            if previous != fingerprint:
                fail(409, "IDEMPOTENCY_CONFLICT")
            return copy.deepcopy(response)
        response = create()
        self.keys[cache_key] = (fingerprint, copy.deepcopy(response))
        return response


def create_app(guideline_service=None):
    @asynccontextmanager
    async def lifespan(app):
        yield
        tasks = [job["guideline_task"] for job in store.jobs.values() if job.get("guideline_task")]
        for task in tasks:
            task.cancel()
        await asyncio.gather(*tasks, return_exceptions=True)

    app = FastAPI(title="Mallang Brain development Mock API", version="1.0.0", lifespan=lifespan)
    app.add_middleware(BodyLimit)
    store = app.state.store = Store()
    service = app.state.guideline_service = guideline_service or GuidelineService()

    def generate_guideline(job_id, job):
        job["guideline_attempts"] = job.get("guideline_attempts", 0) + 1
        job["result"].update(guideline_status="pending", guideline=None, guideline_error_code=None)
        approved = copy.deepcopy(job["result"])

        async def generate():
            update = await service.generate(approved)
            if store.jobs.get(job_id) is job and not job["cancelled"]:
                job["result"].update(update)

        job["guideline_task"] = asyncio.create_task(generate())

    @app.exception_handler(RequestValidationError)
    async def validation_error(request, error):
        # Do not echo Pydantic's input/error context (may contain raw user input).
        return JSONResponse({"error": {"code": "VALIDATION_ERROR", "retryable": False}}, 422)

    @app.exception_handler(StarletteHTTPException)
    async def http_error(request, error):
        code = error.detail if isinstance(error.detail, str) else "INVALID_REQUEST"
        if error.status_code not in (403, 404, 409, 413, 415, 422, 429, 503):
            code = "INVALID_REQUEST"
        return JSONResponse({"error": {"code": code, "retryable": error.status_code == 503}}, error.status_code)

    @app.get("/api/v1/health", response_model=Health)
    async def health():
        store.prune()
        return {"status": "ok", "api_version": "1.0", "analysis_mode": "mock", "guideline_mode": service.settings.mode}

    @app.post("/api/v1/sessions", status_code=201, response_model=SessionReceipt)
    async def create_session(body: SessionCreate, key: Key):
        if not body.consent.upload_allowed:
            fail(403, "UPLOAD_CONSENT_REQUIRED")
        async with store.lock:
            store.prune()

            def create():
                if len(store.sessions) >= 32:
                    fail(503, "DEVELOPMENT_CAPACITY")
                sid = identity("session")
                store.sessions[sid] = {**body.model_dump(), "created": time.monotonic()}
                return {"session_id": sid, "client_session_id": body.client_session_id}

            return store.memo("sessions", key, body.model_dump(), create)

    @app.post("/api/v1/sessions/{sid}/attempts", status_code=201, response_model=AttemptReceipt)
    async def create_attempt(sid: str, body: AttemptCreate, key: Key):
        async with store.lock:
            session = store.session(sid)
            if body.task_type not in session["expected_task_types"]:
                fail(422, "UNEXPECTED_TASK")

            def create():
                # A client attempt's immutable meaning cannot change under a new key.
                if any(a["session_id"] == sid and a["client_attempt_id"] == body.client_attempt_id for a in store.attempts.values()):
                    fail(409, "ATTEMPT_ALREADY_EXISTS")
                aid = identity("attempt")
                store.attempts[aid] = {**body.model_dump(), "session_id": sid}
                return {"session_id": sid, "attempt_id": aid, "client_attempt_id": body.client_attempt_id}

            return store.memo(f"{sid}/attempts", key, body.model_dump(), create)

    @app.post("/api/v1/sessions/{sid}/attempts/{aid}/assets", status_code=201, response_model=AssetReceipt)
    async def upload(sid: str, aid: str, key: Key, request: Request,
                     metadata: Annotated[str, Form(max_length=128000)],
                     image: Annotated[UploadFile | None, File()] = None,
                     strokes: Annotated[UploadFile | None, File()] = None,
                     audio: Annotated[UploadFile | None, File()] = None):
        uploads = {k: v for k, v in dict(image=image, strokes=strokes, audio=audio).items() if v is not None}
        try:
            session = store.session(sid)
            attempt = store.attempts.get(aid)
            if attempt is None or attempt["session_id"] != sid:
                fail(404, "ATTEMPT_NOT_FOUND")
            form = await request.form()
            names = [name for name, _ in form.multi_items()]
            if len(names) != len(set(names)) or set(names) - {"metadata", "image", "strokes", "audio"}:
                fail(422, "INVALID_MULTIPART_FIELDS")
            types = {"image": "image/png", "strokes": "application/json", "audio": "audio/wav"}
            parts = {}
            for name, file in uploads.items():
                if file.content_type != types[name]:
                    fail(415, "UNSUPPORTED_MEDIA")
                maximum = 2 * 1024 * 1024 if name == "strokes" else MAX_FILE
                parts[name] = await file.read(maximum + 1)
                if len(parts[name]) > maximum:
                    fail(413, "FILE_TOO_LARGE")
            try:
                meta = parse_json(metadata)
                received = validate_asset(meta, parts, session, attempt)
            except (ValueError, KeyError, TypeError, IndexError, OSError, OverflowError, struct.error):
                fail(422, "INPUT_ASSET_MISMATCH")
            fingerprint = {"metadata": meta, "sha256": {k: hashlib.sha256(v).hexdigest() for k, v in parts.items()}}
            async with store.lock:
                store.session(sid)  # Cancellation/deletion may race with upload validation.

                def create():
                    asset_id = identity("asset")
                    receipt = {"session_id": sid, "attempt_id": aid, "asset_id": asset_id, "received": received}
                    store.assets[asset_id] = receipt
                    return receipt

                return store.memo(f"{sid}/{aid}/assets", key, fingerprint, create)
        finally:
            for file in uploads.values():
                await file.close()

    @app.post("/api/v1/sessions/{sid}/analyze", status_code=202, response_model=AnalysisReceipt)
    async def analyze(sid: str, body: AnalysisCreate, key: Key):
        async with store.lock:
            session = store.session(sid)
            if [row.task_type for row in body.attempts] != session["expected_task_types"]:
                fail(422, "TASK_PLAN_MISMATCH")
            for row in body.attempts:
                attempt, asset = store.attempts.get(row.attempt_id), store.assets.get(row.asset_id)
                if not attempt or not asset or attempt["session_id"] != sid or asset["session_id"] != sid or asset["attempt_id"] != row.attempt_id or attempt["task_type"] != row.task_type:
                    fail(422, "ASSET_OWNERSHIP_MISMATCH")

            def create():
                job_id = identity("analysis")
                store.jobs[job_id] = {"session_id": sid, "inputs": body.model_dump()["attempts"], "polls": 0, "cancelled": False}
                return {"session_id": sid, "analysis_id": job_id, "status": "queued"}

            return store.memo(f"{sid}/analyze", key, body.model_dump(), create)

    @app.get("/api/v1/analyses/{job_id}", response_model=AnalysisSnapshot)
    async def status(job_id: str):
        store.prune()
        job = store.jobs.get(job_id)
        if job is None:
            fail(404, "ANALYSIS_NOT_FOUND")
        session = store.session(job["session_id"])
        base = dict(session_id=job["session_id"], analysis_id=job_id, protocol_id=session["plan_id"], expected_task_types=session["expected_task_types"])
        if job["cancelled"]:
            return {**base, "status": "cancelled"}
        job["polls"] += 1
        scenario = session["scenario"]
        if scenario == "error" and job["polls"] == 1:
            fail(503, "DEMO_TRANSIENT_FAILURE")
        if scenario == "failed":
            return {**base, "status": "failed", "guideline_status": "failed"}
        if job["polls"] == 1:
            return {**base, "status": "processing"}
        if "result" in job:
            return copy.deepcopy(job["result"])
        fixture = "partial" if scenario == "partial" else "completed"
        result = json.loads((FIXTURES / f"screening_{fixture}.json").read_text(encoding="utf-8"))
        result.update(base)
        by_type = {store.attempts[row["attempt_id"]]["task_type"]: row["attempt_id"] for row in job["inputs"]}
        rows = [row for row in result["task_results"] if row["task_type"] in by_type]
        rows.sort(key=lambda row: session["expected_task_types"].index(row["task_type"]))
        for row in rows:
            row["attempt_id"] = by_type[row["task_type"]]
            row["client_attempt_id"] = store.attempts[row["attempt_id"]]["client_attempt_id"]
        result["task_results"] = rows
        succeeded = {row["task_type"] for row in rows if row["status"] == "succeeded"}
        for domain in result["domains"]:
            if not succeeded.intersection(domain["supporting_tasks"]):
                domain.update(status="not_evaluated", level=None)
        if scenario == "guideline_error":
            result.update(guideline_status="failed", guideline=None)
        result["result_revision"] = revision(approved_snapshot(result))
        job["result"] = result
        if service.settings.mode == "openai" and scenario != "guideline_error":
            generate_guideline(job_id, job)
        return copy.deepcopy(job["result"])

    @app.post("/api/v1/analyses/{job_id}/guideline/retry")
    async def retry_guideline(job_id: str, key: Key):
        async with store.lock:
            store.prune()
            job = store.jobs.get(job_id)
            if job is None:
                fail(404, "ANALYSIS_NOT_FOUND")
            result = job.get("result")
            if job["cancelled"] or result is None or service.settings.mode != "openai":
                fail(409, "GUIDELINE_UNAVAILABLE")
            def retry():
                if result["guideline_status"] == "failed":
                    if job.get("guideline_attempts", 0) >= 3:
                        fail(429, "GUIDELINE_RETRY_LIMIT")
                    generate_guideline(job_id, job)
                return {"analysis_id": job_id, "result_revision": result["result_revision"],
                        "guideline_status": result["guideline_status"]}
            return store.memo(f"{job_id}/guideline/retry", key,
                              {"result_revision": result["result_revision"]}, retry)

    @app.post("/api/v1/analyses/{job_id}/cancel")
    async def cancel(job_id: str):
        async with store.lock:
            if job_id not in store.jobs:
                fail(404, "ANALYSIS_NOT_FOUND")
            store.jobs[job_id]["cancelled"] = True
            task = store.jobs[job_id].get("guideline_task")
            if task is not None:
                task.cancel()
            return {"analysis_id": job_id, "status": "cancelled"}

    @app.delete("/api/v1/sessions/{sid}", status_code=204)
    async def delete(sid: str):
        async with store.lock:
            store.delete(sid)
        return Response(status_code=204)

    @app.get("/api/v1/programs", response_model=list[ProgramSummary])
    async def programs(domain_id: str | None = None):
        rows = json.loads((FIXTURES / "programs.json").read_text(encoding="utf-8"))
        return [row for row in rows if domain_id is None or domain_id in row["domain_ids"]]

    @app.get("/api/v1/programs/{program_id}", response_model=ProgramSummary)
    async def program(program_id: str):
        for row in await programs():
            if row["id"] == program_id:
                return row
        fail(404, "PROGRAM_NOT_FOUND")

    return app


app = create_app()
