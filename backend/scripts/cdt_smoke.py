"""CDT 실제 모델 연결 확인 (합성 시계 그림만 사용, NHATS 데이터 없음).

  cd ~/Mallang_brain && backend/.venv/bin/python backend/scripts/cdt_smoke.py

1) 모델 10개 로딩 시간·GPU 메모리  2) 합성 시계 3종 직접 채점  3) API 전체 흐름(REAL_ANALYZERS=cdt)
"""
import io
import json
import math
import os
import sys
import time
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
sys.path[:0] = [str(ROOT), str(ROOT / "backend" / "tests")]
os.environ["REAL_ANALYZERS"] = "cdt"
os.environ.setdefault("GUIDELINE_MODE", "mock")

from backend.app.analyzers import cdt  # noqa: E402


def font(size):
    for path in ("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",):
        if Path(path).exists():
            return ImageFont.truetype(path, size)
    return ImageFont.load_default(size=size)


def clock(kind):
    """앱 내보내기와 같은 640×640 흰 배경·짙은 회색 잉크·6px 선."""
    img = Image.new("RGB", (640, 640), "white")
    d = ImageDraw.Draw(img)
    ink, cx, cy, r = (17, 17, 17), 320, 320, 250
    d.ellipse((cx - r, cy - r, cx + r, cy + r), outline=ink, width=6)
    f = font(44)
    numbers = range(1, 13) if kind != "missing_numbers" else (12, 1, 2, 3)
    for n in numbers:
        a = math.radians(n * 30 - 90)
        if kind == "crowded":  # 숫자를 오른쪽 반원에 몰아 씀 (계획 오류 예시)
            a = math.radians(n * 14 - 90)
        x, y = cx + 0.8 * r * math.cos(a), cy + 0.8 * r * math.sin(a)
        d.text((x, y), str(n), fill=ink, font=f, anchor="mm")
    if kind == "normal":  # 11시 10분
        for deg, length in ((-90 + 335, 0.5), (-90 + 60, 0.75)):
            a = math.radians(deg)
            d.line((cx, cy, cx + length * r * math.cos(a), cy + length * r * math.sin(a)), fill=ink, width=6)
    png = io.BytesIO()
    img.save(png, format="PNG")
    return png.getvalue()


def main():
    import torch

    t0 = time.time()
    man, device, models = cdt.load()
    load_s = time.time() - t0
    mem = torch.cuda.memory_allocated() / 2**30 if device == "cuda" else 0
    print(f"[1] 모델 {len(models)}개 로딩: {load_s:.1f}s, device={device}, GPU 메모리 {mem:.2f} GiB")

    strokes = json.dumps({"duration_ms": 9000, "strokes": [
        {"status": "completed", "points": [{"elapsed_ms": 0}, {"elapsed_ms": 3000}]},
        {"status": "completed", "points": [{"elapsed_ms": 5000}, {"elapsed_ms": 9000}]}]}).encode()
    print("[2] 합성 시계 직접 채점 (점수 0–5, 확률은 0..5 순)")
    for kind in ("normal", "missing_numbers", "crowded"):
        inp = cdt.AnalyzerInput(task_type="clock_drawing", protocol_id="cdt_1110_v1", metadata={}, received={},
                                parts={"image": clock(kind), "strokes": strokes})
        t = time.time()
        out = cdt.analyze(inp)
        print(f"    {kind:16s} score={out['raw_score']}  {time.time() - t:.2f}s  probs={out['metrics']['class_probabilities']}")
    blank = io.BytesIO(); Image.new("RGB", (640, 640), "white").save(blank, format="PNG")
    out = cdt.analyze(cdt.AnalyzerInput("clock_drawing", "cdt_1110_v1", {}, {}, {"image": blank.getvalue(), "strokes": strokes}))
    print(f"    {'blank':16s} status={out['status']} flags={out['quality_flags']}")

    print("[3] API 전체 흐름 (세션 → 업로드 → 분석 → 결과)")
    from fastapi.testclient import TestClient

    import test_api as t_api
    from backend.app.main import create_app

    orig = t_api.input_metadata

    def with_clock(task):
        attempt, meta, files = orig(task)
        if task == "clock_drawing":
            files["image"] = ("input.png", clock("normal"), "image/png")
        return attempt, meta, files

    t_api.input_metadata = with_clock
    with TestClient(create_app()) as api:
        sid, jid, _ = t_api.make_job(api)
        api.get(f"/api/v1/analyses/{jid}")
        result = api.get(f"/api/v1/analyses/{jid}").json()
        rows = {r["task_type"]: r for r in result["task_results"]}
        c = rows["clock_drawing"]
        print(f"    status={result['status']}  clock_drawing: {c['status']} score={c['raw_score']}/{c['max_score']} "
              f"model={c['model_version']}  others={[r['model_version'] for k, r in rows.items() if k != 'clock_drawing']}")
        assert c["model_version"] == cdt.MODEL_VERSION and c["raw_score"] is not None
        assert api.delete(f"/api/v1/sessions/{sid}").status_code == 204 and not api.app.state.store.blobs
    print("OK — CDT 실제 모델이 백엔드에 연결됨")


if __name__ == "__main__":
    main()
