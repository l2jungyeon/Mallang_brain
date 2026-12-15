"""CDT(시계 그리기) 실제 채점 — 담당: 김지웅.

모델: NHATS 인간 코더 점수(0–5)를 예측하는 ViT + CORAL 10개 앙상블(ENS10).
      각 모델의 클래스 확률을 평균하고, 검증셋으로 맞춘 경계값으로 점수를 정한다.
      (VGI exp_a: test 정확도 0.6711 → 보정 후 0.7347, quadratic κ 0.869, 종이 스캔 기준)
입력: inp.parts["image"] = 앱의 640×640 PNG, inp.parts["strokes"] = stroke JSON
출력: raw_score 0–5, metrics 에 클래스 확률·그리기 과정 지표.
가중치: 저장소 밖 CDT_MODEL_DIR (기본 /home/ubuntu/models/cdt/ENS10, manifest.json 포함).

주의: 학습 데이터는 종이에 펜으로 그린 스캔이다. 스마트폰 손가락 그림에서의 정확도는 검증되지 않았다
      (스마트폰 모사 평가에서 단일 모델 −3.1%p). 결과는 선별용 점수이며 진단이 아니다.
"""
from __future__ import annotations

import io
import json
import os
import threading
from pathlib import Path

from PIL import Image

from . import AnalyzerInput

TASK_TYPES = ("clock_drawing",)
MODEL_DIR = Path(os.getenv("CDT_MODEL_DIR", "/home/ubuntu/models/cdt/ENS10"))
MODEL_VERSION = "cdt_ens10_v1"
SCORING_SYSTEM = "nhats_cdt_0_5"

_lock = threading.Lock()
_state = None  # (manifest, device, [(model, img_size)])


def _manifest():
    return json.loads((MODEL_DIR / "manifest.json").read_text(encoding="utf-8"))


def load():
    """10개 모델을 한 번만 GPU(없으면 CPU)에 올린다. 서버 시작 직후 미리 호출해도 된다."""
    global _state
    with _lock:
        if _state is not None:
            return _state
        import torch

        from .cdt_model import CDTModel

        man = _manifest()
        device = "cuda" if torch.cuda.is_available() else "cpu"
        models = []
        for m in man["members"]:
            model = CDTModel(m["backbone"], man["num_classes"], img_size=m["img_size"])
            ck = torch.load(MODEL_DIR / m["checkpoint"], map_location="cpu", weights_only=False)
            model.load_state_dict(ck["model"])
            model.eval().to(device)
            if device == "cuda":
                model.half()
            models.append((model, m["img_size"]))
        _state = (man, device, models)
        return _state


def crop_clock(png: bytes) -> Image.Image | None:
    """학습 전처리(preprocess_crops.py)와 같은 규칙: 잉크 영역 + 5% 여백 → 흰 정사각형 → 384px."""
    import numpy as np

    with Image.open(io.BytesIO(png)) as im:
        g = im.convert("L")
    ink = np.asarray(g) < 200
    if not ink.any():
        return None
    ys, xs = np.nonzero(ink)
    x0, x1, y0, y1 = int(xs.min()), int(xs.max()) + 1, int(ys.min()), int(ys.max()) + 1
    m = int(0.05 * max(x1 - x0, y1 - y0))
    W, H = g.size
    c = g.crop((max(0, x0 - m), max(0, y0 - m), min(W, x1 + m), min(H, y1 + m)))
    side = max(c.size)
    sq = Image.new("L", (side, side), 255)
    sq.paste(c, ((side - c.size[0]) // 2, (side - c.size[1]) // 2))
    return sq.resize((384, 384), Image.LANCZOS).convert("RGB")


def stroke_metrics(raw: bytes) -> dict:
    """그리는 과정 지표 (6주차 계획: 획 수·전체 시간·획 사이 멈춤). 채점에는 쓰지 않는다."""
    data = json.loads(raw)
    return _process(data)


def _process(data: dict) -> dict:
    done = [s for s in data.get("strokes", []) if s.get("status") == "completed" and s.get("points")]
    gaps = [b["points"][0]["elapsed_ms"] - a["points"][-1]["elapsed_ms"] for a, b in zip(done, done[1:])]
    gaps = [g for g in gaps if g >= 0]
    return {"n_strokes": len(done), "duration_ms": data.get("duration_ms"),
            "total_pause_ms": int(sum(gaps)), "max_pause_ms": int(max(gaps, default=0))}


def score(img: Image.Image) -> tuple[int, list[float]]:
    import numpy as np
    import torch
    from torchvision.transforms import functional as TF

    man, device, models = load()
    probs = []
    with _lock, torch.no_grad():
        for model, size in models:
            x = TF.resize(img, [size, size], interpolation=TF.InterpolationMode.BICUBIC)
            x = TF.normalize(TF.to_tensor(x), [0.5] * 3, [0.5] * 3).unsqueeze(0).to(device)
            if device == "cuda":
                x = x.half()
            probs.append(model.class_probs(model(x)["logits"])[0].cpu().numpy())
    p = np.mean(probs, axis=0)                       # 앙상블: 클래스 확률 평균 (ensemble.py)
    cum = np.cumsum(p[::-1])[::-1][1:]               # P(y > k), k = 0..K-2
    pred = int((cum > np.asarray(man["thresholds"])).sum())
    return pred, [round(float(v), 4) for v in p]


if os.getenv("CDT_PRELOAD") == "1":  # mserve 가 켠다: 서버 시작과 동시에 모델 10개 로딩(약 25초)
    threading.Thread(target=load, daemon=True, name="cdt-preload").start()


def analyze(inp: AnalyzerInput) -> dict | None:
    data = json.loads(inp.parts["strokes"])
    process = _process(data)
    client = {f for f in data.get("quality_flags", []) if isinstance(f, str)}
    motor = data.get("motor_check")
    if isinstance(motor, dict):
        process["motor_check"] = {k: motor.get(k) for k in ("status", "attempts", "smoothing")}
    if "motor_check_failed" in client:
        # 10주차 CDT 흐름: 조작 연습이 보정 후에도 어려우면 판정 보류. 인지 저하로 해석하지 않도록 점수를 내지 않는다.
        return {"status": "insufficient_data", "scoring_system": SCORING_SYSTEM, "raw_score": None, "max_score": 5,
                "metrics": {"process": process}, "quality_flags": ["motor_check_failed"], "model_version": MODEL_VERSION}
    img = crop_clock(inp.parts["image"])
    if img is None:
        return {"status": "failed", "scoring_system": SCORING_SYSTEM, "raw_score": None, "max_score": 5,
                "metrics": {"process": process}, "quality_flags": ["blank_drawing"], "model_version": MODEL_VERSION}
    pred, probs = score(img)
    return {"status": "succeeded", "scoring_system": SCORING_SYSTEM, "raw_score": pred, "max_score": 5,
            "metrics": {"class_probabilities": probs, "process": process},
            "quality_flags": ["research_model_not_diagnostic", "trained_on_paper_scans",
                              *(["smoothing_applied"] if "smoothing_applied" in client else [])],
            "model_version": MODEL_VERSION}
