"""Bounded structural validation only. No content scoring or raw-data logging."""
import io
import json
import math
import struct

from PIL import Image

from .models import Q5_TASK_TYPES, RecallDetailInput, RecallNumbers, TMTNumbers
from .recall_detail import analyze_recall_detail

MAX_FILE = 10 * 1024 * 1024


class InvalidAsset(ValueError):
    pass


def require(condition):
    if not condition:
        raise InvalidAsset("Input and asset mismatch")


def parse_json(value):
    def reject(_):
        raise InvalidAsset("Non-finite JSON")

    return json.loads(value, parse_constant=reject)


def wav_facts(raw):
    require(44 < len(raw) <= MAX_FILE)
    require(raw[:4] == b"RIFF" and raw[8:12] == b"WAVE")
    require(struct.unpack_from("<I", raw, 4)[0] + 8 == len(raw))
    offset, fmt, samples = 12, None, None
    while offset + 8 <= len(raw):
        kind, length = struct.unpack_from("<4sI", raw, offset)
        body = offset + 8
        require(body + length <= len(raw))
        if kind == b"fmt ":
            require(fmt is None and length >= 16)
            fmt = struct.unpack_from("<HHIIHH", raw, body)
        if kind == b"data":
            require(samples is None and length > 0)
            samples = length
        offset = body + length + length % 2
    require(offset == len(raw) and fmt is not None and samples is not None)
    tag, channels, rate, byte_rate, alignment, bits = fmt
    require(tag == 1 and bits == 16 and rate == 16000 and channels == 1)
    require(alignment == channels * 2 and byte_rate == rate * alignment)
    require(samples % alignment == 0)
    duration = samples * 1000 // byte_rate
    require(duration > 0)
    return dict(codec="pcm_s16le", container="wav", sample_rate_hz=rate,
                channels=channels, duration_ms=duration,
                verification="verified_from_file_header")


def validate_audio(meta, raw, session, attempt):
    facts = wav_facts(raw)
    task = attempt["task_type"]
    require(meta["session_id"] == session["client_session_id"])
    require(meta["attempt_id"] == attempt["client_attempt_id"])
    require(meta["task_type"] == task and meta["protocol_id"] == attempt["protocol_id"])
    step = attempt["steps"][0]
    require(meta["step_id"] == step["step_id"] and meta["phase"] == step["phase"])
    require(meta["locale"] == "ko-KR" and meta["protocol_version"] == "1")
    require(meta["byte_length"] == len(raw) and meta["file_verified"] == facts)
    maximum = meta["demo_maximum_recording_ms"]
    resource_max = 120000 if task == "picture_description" else 60000  # 유창성: speech 모델 학습 60초
    require(type(maximum) is int and 0 < maximum <= resource_max)
    require(facts["duration_ms"] <= maximum + 2000)
    start, end = meta["started_session_elapsed_ms"], meta["stopped_session_elapsed_ms"]
    require(type(start) is int and type(end) is int and 0 <= start < end)
    require(step["started_elapsed_ms"] <= start < end <= step["ended_elapsed_ms"])
    require(meta["capture_elapsed_ms"] == end - start)
    require(meta["timestamp_origin"] == "session_start_monotonic_ms")
    require(meta["duration_source"] == "wav_header_frames")
    requested = meta["requested"]
    require(all(requested[k] == facts[k] for k in ("codec", "container", "sample_rate_hz", "channels")))
    require(meta["stop_reason"] in ("manual", "time_limit", "maximum"))
    if task == "picture_description":
        require(meta["stimulus_id"] in ("own_park_scene_v1", "cookie_theft_bdae_v1") and meta["stimulus_version"] == "1")
    else:
        require(meta["category_id"] == "demo_animals_v1")
    # Recorder-reported values may remain null: the file header is authoritative.
    require(isinstance(meta["recorder_reported"], dict))
    return {"kind": "audio", "byte_length": len(raw), "file_verified": facts}


def validate_cdt(meta, image, stroke_bytes, attempt):
    require(0 < len(image) <= MAX_FILE and 0 < len(stroke_bytes) <= 2 * 1024 * 1024)
    strokes = parse_json(stroke_bytes)
    require(isinstance(strokes, dict))
    require({k: v for k, v in strokes.items() if k != "strokes"} == meta)
    require(meta["attempt_id"] == attempt["client_attempt_id"])
    require(meta["task_type"] == "clock_drawing" and meta["protocol_id"] == attempt["protocol_id"])
    require(meta["coordinate_space"] == "normalized_0_1")
    canvas = meta["canvas"]
    require(canvas["logical_width"] == 320 and canvas["logical_height"] == 320)
    require(canvas["export_width"] == 640 and canvas["export_height"] == 640)
    duration = meta["duration_ms"]
    require(type(duration) is int and duration >= 0)
    require(isinstance(strokes["strokes"], list) and 0 < len(strokes["strokes"]) <= 20000)
    seen, drawing, previous = set(), False, -1
    for stroke in strokes["strokes"]:
        require(stroke["stroke_id"] not in seen)
        seen.add(stroke["stroke_id"])
        require(stroke["status"] in ("completed", "cancelled"))
        points = stroke["points"]
        require(isinstance(points, list) and 0 < len(points) <= 100000)
        require(points[0]["event"] == "down")
        require(points[-1]["event"] == ("up" if stroke["status"] == "completed" else "cancel"))
        for index, p in enumerate(points):
            require(all(type(p[k]) in (int, float) and math.isfinite(p[k]) and 0 <= p[k] <= 1 for k in ("x", "y")))
            t = p["elapsed_ms"]
            require(type(t) is int and previous <= t <= duration)
            previous = t
            if 0 < index < len(points) - 1:
                require(p["event"] == "move")
            if "pressure" in p:
                require(type(p["pressure"]) in (int, float) and math.isfinite(p["pressure"]) and 0 <= p["pressure"] <= 1)
        drawing |= stroke["status"] == "completed"
    require(drawing)
    try:
        with Image.open(io.BytesIO(image)) as png:
            require(png.format == "PNG" and png.size == (640, 640))
            png.verify()
    except Image.DecompressionBombError:
        raise InvalidAsset("Invalid local PNG") from None
    return {"kind": "image_strokes", "byte_length": len(image), "stroke_byte_length": len(stroke_bytes),
            "export_width": 640, "export_height": 640}


def validate_asset(meta, parts, session, attempt):
    require(meta["client_session_id"] == session["client_session_id"] and meta["plan_id"] == session["plan_id"])
    require(meta["attempt_id"] == attempt["client_attempt_id"])
    require(meta["task_type"] == attempt["task_type"] and meta["protocol_id"] == attempt["protocol_id"])
    require(meta["input_status"] == "completed" and meta["steps"] == attempt["steps"])
    task_type = attempt["task_type"]
    has_recall_detail = "recall_detail" in meta
    require(not has_recall_detail or task_type == "delayed_recall")
    if attempt["task_type"] in Q5_TASK_TYPES:
        require(not parts and "cdt_metadata" not in meta and "audio_metadata" not in meta)
        if task_type == "trail_making_b":
            numbers = TMTNumbers.model_validate(meta["q5_input"])
            return {"kind": "numeric", "q5_input": numbers.model_dump()}
        numbers = RecallNumbers.model_validate(meta["q5_input"])
        require(numbers.recall_status == "aborted" or len(attempt["steps"]) == 2)
        received = {"kind": "numeric", "q5_input": numbers.model_dump()}
        if has_recall_detail:
            require(numbers.recall_status == "completed" and len(attempt["steps"]) == 2)
            responses = RecallDetailInput.model_validate(meta["recall_detail"])
            detail = analyze_recall_detail(attempt["protocol_id"], responses.immediate_response, responses.delayed_response)
            if (len(detail.immediate.correct_words) == numbers.immediate_recall_correct
                    and len(detail.delayed.correct_words) == numbers.delayed_recall_correct):
                received["recall_detail"] = detail
        return received
    if attempt["task_type"] == "clock_drawing":
        require(set(parts) == {"image", "strokes"} and "audio_metadata" not in meta)
        return validate_cdt(meta["cdt_metadata"], parts["image"], parts["strokes"], attempt)
    require(set(parts) == {"audio"} and "cdt_metadata" not in meta)
    return validate_audio(meta["audio_metadata"], parts["audio"], session, attempt)
