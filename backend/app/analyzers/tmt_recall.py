"""Run a paired TMT-B and recall prediction in the Q5 Python environment."""

import asyncio
import json
import os
import time
from pathlib import Path

from ..models import Q5Prediction, TMT_EARLY_TERMINATED

TASK_TYPES = ("trail_making_b", "delayed_recall")
MODEL_VERSION = "q5_v1"
REQUIRED_MEASUREMENTS = (
    "tmt_b_elapsed_ms",
    "tmt_b_commission_errors",
    "tmt_b_omission_errors",
    "immediate_recall_correct",
    "delayed_recall_correct",
)
_Q5_ROOT = Path("/home/ubuntu/models/tmt_recall/q5_v1")
COMMAND = (str(_Q5_ROOT / ".venv/bin/python"), "-E", "-s", "-B", str(_Q5_ROOT / "q5_adapter.py"))
TIMEOUT_SECONDS = 25
MAX_OUTPUT_BYTES = 4096
_SLOT = asyncio.Semaphore(1)


def enabled():
    # The legacy 'all' setting already lists this module, previously a stub.
    # Starting the paired model requires an explicit opt-in.
    return "tmt_recall" in {name.strip() for name in os.getenv("REAL_ANALYZERS", "").split(",")}


def not_evaluated_reason(payload):
    """Check completeness of the measurements already validated at upload."""
    if payload["tmt_b_status"] == "aborted":
        return "tmt_b_aborted"
    if payload["recall_status"] == "aborted":
        return "recall_aborted"
    if any(payload.get(field) is None for field in REQUIRED_MEASUREMENTS):
        return "missing_required_field"
    return None


def elapsed_ms(start):
    return round((time.monotonic() - start) * 1000)


async def exchange(payload):
    spawn = asyncio.create_task(asyncio.create_subprocess_exec(
        *COMMAND, stdin=asyncio.subprocess.PIPE, stdout=asyncio.subprocess.PIPE,
        stderr=asyncio.subprocess.DEVNULL,
    ))
    process = None
    try:
        process = await asyncio.shield(spawn)
        process.stdin.write(json.dumps(payload, allow_nan=False).encode())
        await process.stdin.drain()
        process.stdin.close()
        output = await process.stdout.readexactly(MAX_OUTPUT_BYTES + 1)
        raise ValueError("Adapter stdout exceeds its limit")
    except asyncio.IncompleteReadError as error:
        return await process.wait(), error.partial
    finally:
        if process is None:
            try:
                process = await spawn
            except OSError:
                pass
        if process is not None:
            process.stdin.close()
            if process.returncode is None:
                try:
                    process.kill()
                except ProcessLookupError:
                    pass
                while await process.stdout.read(MAX_OUTPUT_BYTES):
                    pass
                await process.wait()


async def analyze_pair(payload):
    queued = time.monotonic()
    try:
        async with asyncio.timeout(TIMEOUT_SECONDS):
            await _SLOT.acquire()
    except TimeoutError:
        return {"status": "failed", "reason": "queue_timeout", "queue_wait_ms": elapsed_ms(queued)}

    started = time.monotonic()
    timing = {"queue_wait_ms": elapsed_ms(queued)}
    early = payload["tmt_b_status"] == TMT_EARLY_TERMINATED
    adapter_payload = payload
    if early:
        # The existing adapter accepts completed numeric rows and has no early-stop status.
        # Only its request envelope uses that status. The five model values are unchanged.
        adapter_payload = {field: payload[field] for field in REQUIRED_MEASUREMENTS}
        adapter_payload.update(tmt_b_status="completed", recall_status=payload["recall_status"])
    try:
        try:
            async with asyncio.timeout(TIMEOUT_SECONDS):
                returncode, output = await exchange(adapter_payload)
            response = json.loads(output)
            if returncode != 0 or not isinstance(response, dict):
                raise ValueError("Invalid adapter response")
            if response.get("status") == "insufficient_data":
                reason = response.get("reason")
                if reason not in ("missing_required_field", "recall_aborted", "tmt_b_aborted"):
                    raise ValueError("Invalid adapter reason")
                result = {"status": "not_evaluated", "reason": reason}
            else:
                prediction = Q5Prediction.model_validate(response)
                if prediction.tmt_b_status != adapter_payload["tmt_b_status"]:
                    raise ValueError("Adapter returned a mismatched TMT-B status")
                result = prediction.model_dump()
                if early:
                    result.update(tmt_b_status=TMT_EARLY_TERMINATED, quality_flags=[
                        "app_protocol_differs_from_adni", "tmt_b_early_termination_reference_only",
                    ])
        except TimeoutError:
            result = {"status": "failed", "reason": "adapter_timeout"}
        except (OSError, ValueError, RecursionError):
            result = {"status": "failed", "reason": "adapter_error"}
        return {**result, **timing, "execution_ms": elapsed_ms(started)}
    finally:
        _SLOT.release()


def analyze(inp):
    """Q5 is scheduled once per analysis job through analyze_pair."""
    return None
