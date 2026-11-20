"""Single-process, in-memory development Mock API. Never stores raw uploads."""
import asyncio
import copy
import hashlib
import json
import os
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
                     ProgramSummary, Health, Q5_TASK_TYPES, RecallNumbers, TMTNumbers)
from .validation import MAX_FILE, parse_json, validate_asset
from .guidelines import GuidelineService, approved_snapshot, revision
from . import analyzers
from .analyzers import tmt_recall

ROOT = Path(__file__).resolve().parents[2]
FIXTURES = ROOT / "assets" / "mock"
# 그림 설명 자극 이미지(저작권 자료)는 저장소·APK 밖에 두고 서버가 넘겨준다. 없으면 앱은 자체 그림을 쓴다.
STIMULI = {"cookie_theft_bdae_v1": "cookie_theft"}
STIMULUS_MAX = 5 * 1024 * 1024
SESSION_TTL_SECONDS = 600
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
        # Raw upload bytes, kept in memory only for tasks whose real analyzer is enabled (REAL_ANALYZERS).
        self.blobs = {}

    def delete(self, sid):
        self.sessions.pop(sid, None)
        for table in (self.attempts, self.assets, self.jobs, self.blobs):
            for key in [k for k, v in table.items() if v["session_id"] == sid]:
                for name in ("guideline_task", "q5_task"):
                    task = table[key].get(name)
                    if task is not None and not task.cancelling():
                        task.cancel()
                del table[key]
        for key in [k for k, (_, response) in self.keys.items() if response.get("session_id") == sid]:
            del self.keys[key]

    def prune(self):
        for sid in [k for k, v in self.sessions.items() if time.monotonic() - v["created"] > SESSION_TTL_SECONDS]:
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
    q5_enabled = tmt_recall.enabled()
    q5_tasks = set()

    async def run_q5(payload, remaining_session_seconds):
        try:
            async with asyncio.timeout(remaining_session_seconds):
                return await tmt_recall.analyze_pair(payload)
        except TimeoutError:
            return {"status": "not_evaluated", "reason": "session_expired"}

    @asynccontextmanager
    async def lifespan(app):
        yield
        tasks = [job["guideline_task"] for job in store.jobs.values() if job.get("guideline_task")]
        tasks.extend(q5_tasks)
        for task in tasks:
            if not task.cancelling():
                task.cancel()
        await asyncio.gather(*tasks, return_exceptions=True)

    app = FastAPI(title="Mallang Brain development Mock API", version="1.0.0", lifespan=lifespan)
    app.add_middleware(BodyLimit)
    store = app.state.store = Store()
    service = app.state.guideline_service = guideline_service or GuidelineService()

    def present_result(job, base):
        task = job.get("q5_task")
        q5_result = job.get("q5_result")
        if task is not None:
            if not task.done():
                return {**base, "status": "processing"}
            q5_result = task.result()
            job["q5_result"] = q5_result
            del job["q5_task"]
            # LLM 입력(approved_snapshot)에 Q5 결과가 들어가므로 revision 도 Q5 포함 값으로 맞춘다.
            job["result"]["result_revision"] = revision(approved_snapshot({**job["result"], "q5_result": q5_result}))
        result = copy.deepcopy(job["result"])
        if q5_result is not None:
            result["q5_result"] = q5_result
            if q5_result["status"] == "ok":
                result["analysis_mode"] = "mixed"
        return result

    def generate_guideline(job_id, job):
        job["guideline_attempts"] = job.get("guideline_attempts", 0) + 1
        job["result"].update(guideline_status="pending", guideline=None, guideline_error_code=None)
        approved = copy.deepcopy(job["result"])
        q5_task = job.get("q5_task")

        async def generate():
            # TMT-B·회상(Q5) 결과가 아직 계산 중이면 끝난 뒤 LLM 입력에 넣는다.
            if q5_task is not None:
                try:
                    await asyncio.shield(q5_task)
                except Exception:
                    pass
            q5_result = job.get("q5_result")
            if q5_result is None and q5_task is not None and q5_task.done() and not q5_task.cancelled() \
                    and q5_task.exception() is None:
                q5_result = q5_task.result()
            if q5_result is not None:
                approved["q5_result"] = q5_result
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
        mode = "mixed" if q5_enabled or analyzers.enabled_modules() else "mock"
        return {"status": "ok", "api_version": "1.0", "analysis_mode": mode, "guideline_mode": service.settings.mode}

    @app.get("/api/v1/stimuli/{stimulus_id}", response_class=Response,
             responses={200: {"content": {"image/png": {}, "image/jpeg": {}}}})
    async def stimulus(stimulus_id: str):
        base = STIMULI.get(stimulus_id)
        if base is None:
            fail(404, "STIMULUS_NOT_FOUND")
        folder = Path(os.getenv("SPEECH_STIMULUS_DIR", "/home/ubuntu/models/speech/stimuli"))
        for ext, media in ((".png", "image/png"), (".jpg", "image/jpeg"), (".jpeg", "image/jpeg")):
            path = folder / (base + ext)
            if path.is_file() and 0 < path.stat().st_size <= STIMULUS_MAX:
                return Response(path.read_bytes(), media_type=media, headers={"Cache-Control": "no-store"})
        fail(404, "STIMULUS_NOT_AVAILABLE")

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

    @app.post(
        "/api/v1/sessions/{sid}/attempts/{aid}/assets", status_code=201, response_model=AssetReceipt,
        openapi_extra={"x-q5-metadata-schema": {
            "description": (
                "JSON object at metadata.q5_input for a numeric attempt, without file parts. "
                "A supplied timed-out duration must be 300000 ms. All five measurements must be "
                "present and non-null for Q5 to run. A measured zero is valid for counts. "
                "Completed recall requires learning and recall steps."
            ),
            "oneOf": [TMTNumbers.model_json_schema(), RecallNumbers.model_json_schema()],
        }},
    )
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
            q5_input = received.pop("q5_input", None)
            fingerprint = {"metadata": meta, "sha256": {k: hashlib.sha256(v).hexdigest() for k, v in parts.items()}}
            async with store.lock:
                store.session(sid)  # Cancellation/deletion may race with upload validation.

                def create():
                    asset_id = identity("asset")
                    receipt = {"session_id": sid, "attempt_id": aid, "asset_id": asset_id, "received": received}
                    store.assets[asset_id] = receipt
                    if q5_input is not None:
                        store.assets[asset_id] = {**receipt, "q5_input": q5_input}
                    elif analyzers.for_task(attempt["task_type"]) is not None:
                        store.blobs[asset_id] = {"session_id": sid, "parts": parts, "metadata": meta, "received": received}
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
                job = store.jobs[job_id] = {
                    "session_id": sid, "inputs": body.model_dump()["attempts"], "polls": 0, "cancelled": False,
                }
                submitted_q5 = {
                    row.task_type: store.assets[row.asset_id]["q5_input"]
                    for row in body.attempts if row.task_type in Q5_TASK_TYPES
                }
                if submitted_q5:
                    if not q5_enabled:
                        job["q5_result"] = {"status": "not_evaluated", "reason": "disabled"}
                    elif submitted_q5.keys() != Q5_TASK_TYPES:
                        job["q5_result"] = {"status": "not_evaluated", "reason": "missing_task"}
                    elif session["scenario"] != "failed":
                        payload = {**submitted_q5["trail_making_b"], **submitted_q5["delayed_recall"]}
                        skipped = tmt_recall.not_evaluated_reason(payload)
                        if skipped:
                            job["q5_result"] = {"status": "not_evaluated", "reason": skipped}
                        else:
                            remaining = SESSION_TTL_SECONDS - (time.monotonic() - session["created"])
                            task = job["q5_task"] = asyncio.create_task(run_q5(payload, remaining))
                            q5_tasks.add(task)
                            task.add_done_callback(q5_tasks.discard)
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
            return present_result(job, base)
        if job.get("analyzing"):
            return {**base, "status": "processing"}
        fixture = "partial" if scenario == "partial" else "completed"
        result = json.loads((FIXTURES / f"screening_{fixture}.json").read_text(encoding="utf-8"))
        result.update(base)
        by_type = {store.attempts[row["attempt_id"]]["task_type"]: row["attempt_id"] for row in job["inputs"]}
        rows = [row for row in result["task_results"] if row["task_type"] in by_type]
        rows.sort(key=lambda row: session["expected_task_types"].index(row["task_type"]))
        for row in rows:
            row["attempt_id"] = by_type[row["task_type"]]
            row["client_attempt_id"] = store.attempts[row["attempt_id"]]["client_attempt_id"]
        # Real analyzers (backend/app/analyzers/*) replace a Mock row only when enabled and ready.
        assets_by_attempt = {row["attempt_id"]: row["asset_id"] for row in job["inputs"]}
        job["analyzing"] = True
        try:
            for row in rows:
                module = analyzers.for_task(row["task_type"])
                blob = store.blobs.get(assets_by_attempt.get(row["attempt_id"]))
                if module is None or blob is None:
                    continue
                inp = analyzers.AnalyzerInput(
                    task_type=row["task_type"], protocol_id=store.attempts[row["attempt_id"]]["protocol_id"],
                    metadata=blob["metadata"], received=blob["received"], parts=blob["parts"])
                update = await asyncio.to_thread(analyzers.run, module, inp)
                store.prune()
                if store.jobs.get(job_id) is not job:
                    fail(404, "ANALYSIS_NOT_FOUND")
                if job["cancelled"]:
                    return {**base, "status": "cancelled"}
                if update:
                    row.update(update, analysis_mode="model")
        finally:
            job["analyzing"] = False
        if job["cancelled"]:
            return {**base, "status": "cancelled"}
        result["task_results"] = rows
        if any(row.get("analysis_mode") == "model" for row in rows):
            result["analysis_mode"] = "mixed"
        succeeded = {row["task_type"] for row in rows if row["status"] == "succeeded"}
        for domain in result["domains"]:
            if not succeeded.intersection(domain["supporting_tasks"]):
                domain.update(status="not_evaluated", level=None)
        if scenario == "guideline_error":
            result.update(guideline_status="failed", guideline=None)
        result["result_revision"] = revision(approved_snapshot(result))
        job["result"] = result
        if service.settings.mode in ("openai", "bedrock") and scenario != "guideline_error":
            generate_guideline(job_id, job)
        return present_result(job, base)

    @app.post("/api/v1/analyses/{job_id}/guideline/retry")
    async def retry_guideline(job_id: str, key: Key):
        async with store.lock:
            store.prune()
            job = store.jobs.get(job_id)
            if job is None:
                fail(404, "ANALYSIS_NOT_FOUND")
            result = job.get("result")
            if job["cancelled"] or result is None or service.settings.mode not in ("openai", "bedrock"):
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
            for name in ("guideline_task", "q5_task"):
                task = store.jobs[job_id].get(name)
                if task is not None and not task.cancelling():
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
