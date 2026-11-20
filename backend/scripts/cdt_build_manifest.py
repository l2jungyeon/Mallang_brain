"""ENS10 가중치 폴더에 manifest.json 을 만든다 (구성·임계값·출처). 체크포인트 내용 외 데이터는 읽지 않는다.

  backend/.venv/bin/python backend/scripts/cdt_build_manifest.py /home/ubuntu/models/cdt/ENS10
"""
import json
import sys
from pathlib import Path

import yaml

root = Path(sys.argv[1])
ens = json.loads((root / "ENS10/seed0/ensemble.json").read_text())
members = []
for m in ens["members"]:
    exp, seed = m.split(":")
    cfg = yaml.safe_load((root / exp / f"seed{seed}" / "config.yaml").read_text())
    members.append({"name": m, "checkpoint": f"{exp}/seed{seed}/best.pt",
                    "backbone": cfg["model"]["backbone"], "img_size": cfg["data"]["img_size"]})
manifest = {
    "model_version": "cdt_ens10_v1",
    "task": "NHATS CDT human-coder score 0-5 (not a diagnosis)",
    "num_classes": 6,
    "decoding": "mean class probability over members; score = #{k: P(y>k) > thresholds[k]}",
    "thresholds": [0.2, 0.5, 0.59, 0.6, 0.64],
    "thresholds_source": "VGI exp_a runs/ENS10/calibration_accuracy.json (fit on validation only)",
    "reported_test": {"accuracy_before": 0.6711, "accuracy_after": 0.7347, "kappa_quadratic_after": 0.869,
                      "data": "NHATS R1-R9 paper scans, image-level 81/9/10 split"},
    "preprocess": "ink(<200) bbox + 5% margin -> white square -> 384 LANCZOS -> per-member resize BICUBIC, normalize 0.5/0.5",
    "source": "vgi-master:/data/jiwoong/exp_a (copied 2026-11-18)",
    "members": members,
}
(root / "manifest.json").write_text(json.dumps(manifest, indent=2, ensure_ascii=False))
print(json.dumps({k: manifest[k] for k in ("model_version", "thresholds")}, ensure_ascii=False))
for m in members:
    print(m["name"], m["backbone"], m["img_size"], (root / m["checkpoint"]).stat().st_size)
