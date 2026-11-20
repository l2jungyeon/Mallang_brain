"""검사별 실제 모델 연결 지점.

각 담당자는 자기 파일만 고친다. main.py 는 이 등록부만 호출한다.

    cdt.py         clock_drawing                         김지웅
    speech.py      picture_description, semantic_fluency 이정연
    tmt_recall.py  trail_making_b, delayed_recall        이희상 (models.py TaskType 추가 후 연결)

각 모듈 계약:
    TASK_TYPES: tuple[str, ...]
    MODEL_VERSION: str
    analyze(inp: AnalyzerInput) -> dict | None
        TaskResult 필드 중 바꿀 것만 dict 로 돌려준다
        (status, scoring_system, raw_score, max_score, metrics, quality_flags, model_version).
        아직 준비가 안 됐으면 None → 그 검사는 기존 Mock 결과를 그대로 쓴다.

실제 호출은 REAL_ANALYZERS 환경변수에 적힌 모듈만 한다 (예: REAL_ANALYZERS=cdt,speech).
비어 있으면 전부 Mock 이므로 기존 테스트·앱 동작이 바뀌지 않는다.
업로드 원본(bytes)은 REAL_ANALYZERS 가 켜진 검사에 한해 세션 메모리에만 두고 세션 삭제·만료 시 함께 지운다.
"""
from __future__ import annotations

import importlib
import logging
import os
from dataclasses import dataclass, field

log = logging.getLogger("mallang.analyzers")

MODULES = ("cdt", "speech", "tmt_recall")
RESULT_KEYS = {"status", "scoring_system", "raw_score", "max_score", "metrics", "quality_flags", "model_version"}


@dataclass(frozen=True)
class AnalyzerInput:
    task_type: str
    protocol_id: str
    metadata: dict            # 업로드 metadata (검증 통과한 JSON)
    received: dict            # validation.py 가 확인한 사실 (길이·WAV header 등)
    parts: dict = field(repr=False)  # {"image": bytes, "strokes": bytes} 또는 {"audio": bytes}


def enabled_modules() -> list[str]:
    raw = os.getenv("REAL_ANALYZERS", "")
    names = [n.strip() for n in raw.split(",") if n.strip()]
    if names == ["all"]:
        return list(MODULES)
    return [n for n in names if n in MODULES]


def _load(name):
    return importlib.import_module(f"{__name__}.{name}")


def for_task(task_type: str):
    """REAL_ANALYZERS 로 켜진 모듈 중 이 검사를 맡은 모듈. 없으면 None."""
    for name in enabled_modules():
        module = _load(name)
        if task_type in getattr(module, "TASK_TYPES", ()):
            return module
    return None


def run(module, inp: AnalyzerInput) -> dict | None:
    """모듈 analyze 를 감싸서 예외·잘못된 키를 막는다. 원본 데이터나 예외 문구는 응답에 넣지 않는다."""
    try:
        update = module.analyze(inp)
    except Exception:  # noqa: BLE001 — 모델 오류는 검사 실패로만 표시한다
        log.exception("analyzer %s failed for %s", module.__name__, inp.task_type)
        return {"status": "failed", "raw_score": None, "max_score": None, "metrics": {},
                "quality_flags": ["analyzer_error"], "model_version": getattr(module, "MODEL_VERSION", "unknown")}
    if update is None:
        return None
    unknown = set(update) - RESULT_KEYS
    if unknown:
        log.error("analyzer %s returned unknown keys %s", module.__name__, sorted(unknown))
        update = {k: v for k, v in update.items() if k in RESULT_KEYS}
    update.setdefault("model_version", getattr(module, "MODEL_VERSION", "unknown"))
    return update


def import_enabled():
    """서버 시작 시 켜진 모듈을 미리 import (모듈이 스스로 모델을 미리 올릴 수 있게)."""
    for name in enabled_modules():
        try:
            _load(name)
        except Exception:  # noqa: BLE001
            log.exception("analyzer %s import failed", name)


import_enabled()
