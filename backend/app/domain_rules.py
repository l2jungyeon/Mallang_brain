"""영역 판정 규칙 screening_rules_v1 — 공개 문헌의 보편 기준을 앱 검사에 그대로 적용한 개발용 기준.

선별 참고용이며 진단 기준이 아니다. 앱 측정 방식(스마트폰 입력, 데모 단어 목록)은 원 연구와 달라서
결과마다 한계 문구를 함께 내보낸다. 근거와 한계는
project_resources/development_plan/11_DOMAIN_RULES.md 에 정리했다.

| 검사 | 추가 확인 권장 (follow_up_suggested) | 연습 권장 (practice_suggested) | 근거 |
|---|---|---|---|
| 시계 그리기 0–5 (모델 점수) | 0–1점 | 2–3점 | NHATS 치매 분류의 집행기능 손상 0–1점(평균 −1.5 SD, Kasper 2013) / NHATS 이분 코딩 0–3점 손상 |
| 즉시+지연 10단어 회상 0–20 | 3점 이하 | — | NHATS 치매 분류의 기억 손상 ≤3점(평균 −1.5 SD, Kasper 2013) |
| TMT-B | 300초 안에 마치지 못함 | — | ADNI-2 프로토콜: Part B 최대 300초, 도달 시 중단 |
| Q5 (TMT-B·회상 묶음 모델) | — | 모델이 추가 확인을 권함 | 이희상 Q5 모델 자체 판정 |
| 음성 모델 P(MCI·치매) 0–1 | — | 0.5 이상 | 2026-11-28 이정연 결정: 영어 테스트셋 기준선 0.5 사용(한국어 미보정, flag 로 표시) |

여러 근거가 한 영역을 가리키면 가장 강한 수준을 쓴다(추가 확인 > 연습 > 신호 없음).
"""
from __future__ import annotations

from .models import TMT_EARLY_TERMINATED

RULE_VERSION = "screening_rules_v1"
REFERENCE_VERSION = "model_reference_v1"

FOLLOW_UP = "follow_up_suggested"
PRACTICE = "practice_suggested"
NO_SIGNAL = "no_signal"
REFERENCE = "reference_only"
RULE_LEVELS = (FOLLOW_UP, PRACTICE, NO_SIGNAL)
_RANK = {NO_SIGNAL: 0, PRACTICE: 1, FOLLOW_UP: 2}

CDT_SCALE = "nhats_cdt_0_5"
CDT_FOLLOW_UP_MAX = 1
CDT_PRACTICE_MAX = 3
RECALL_FOLLOW_UP_MAX = 3  # immediate + delayed, 0–20
SPEECH_SCALE = "p2_voice_p_mci_or_dementia_0_1"
SPEECH_PRACTICE_MIN = 0.5  # 음성 모델 기준선(영어 PROCESS-2 테스트셋), 한국어 미보정
SPEECH_DOMAINS = {"picture_description": ("language",), "semantic_fluency": ("language", "semantic_memory")}
TMT_B_LIMIT_MS = 300_000

COMMON_NOTE = "선별 참고용 기준이며 진단이 아닙니다."
REFERENCE_NOTE = "연구용 모델의 참고 결과입니다. 이 검사는 아직 영역 판정 기준을 쓰지 않아 활동 추천에 반영하지 않습니다."
NOTES = {
    "cdt": "시계 그리기 기준: 0–1점 추가 확인 권장, 2–3점 연습 권장 (NHATS 기준, 모델 예측 점수 사용, 손가락 그림은 종이와 다를 수 있음)",
    "recall": "단어 회상 기준: 즉시·지연 합계 3점 이하 추가 확인 권장 (NHATS 기준, 앱 단어 목록은 데모용)",
    "tmt": "선 잇기 기준: 300초 안에 마치지 못하면 추가 확인 권장 (화면 터치는 연구에서 사용한 종이 검사와 다를 수 있음)",
    "speech": "말하기 기준: 음성 모델 값 0.5 이상 연습 권장 (영어 녹음으로 만든 기준선, 한국어 미보정)",
    "q5": "선 잇기 수행시간과 오류 횟수, 즉시·지연 회상 정답 수를 종합한 선별 모델 결과를 바탕으로 추가 확인을 권고했어요.",
}
DOMAIN_TASKS = {
    "visuospatial": ("clock_drawing",),
    "executive_function": ("clock_drawing", "trail_making_b", "semantic_fluency"),
    "language": ("picture_description", "semantic_fluency"),
    "semantic_memory": ("semantic_fluency",),
    "episodic_memory": ("delayed_recall",),
    "processing_speed": ("trail_making_b",),
}
Q5_TASKS = ("trail_making_b", "delayed_recall")


def _cdt_score(rows):
    for row in rows:
        if (row.get("task_type") == "clock_drawing" and row.get("analysis_mode") == "model"
                and row.get("status") == "succeeded" and row.get("scoring_system") == CDT_SCALE):
            score = row.get("raw_score")
            if isinstance(score, (int, float)) and not isinstance(score, bool):
                return score
    return None


def evaluate(rows, measures=None, q5_result=None):
    """Return {domain_id: {"level", "supporting_tasks", "notes"}} for domains with an actual measure.

    rows: task_results (only real-model rows count). measures: Q5 numbers the app submitted, keyed by
    task type. q5_result: the Q5 model result. Mock rows never produce a rule outcome."""
    measures = measures or {}
    found = {}

    def add(domain, level, tasks, note):
        current = found.setdefault(domain, {"level": NO_SIGNAL, "supporting_tasks": [], "notes": []})
        current["supporting_tasks"] = list(dict.fromkeys([*current["supporting_tasks"], *tasks]))
        if _RANK[level] > _RANK[current["level"]]:
            current["level"] = level
        if level != NO_SIGNAL and note not in current["notes"]:
            current["notes"].append(note)

    score = _cdt_score(rows)
    if score is not None:
        level = FOLLOW_UP if score <= CDT_FOLLOW_UP_MAX else PRACTICE if score <= CDT_PRACTICE_MAX else NO_SIGNAL
        for domain in ("visuospatial", "executive_function"):
            add(domain, level, ["clock_drawing"], NOTES["cdt"])

    for row in rows:
        domains = SPEECH_DOMAINS.get(row.get("task_type"))
        raw = row.get("raw_score")
        if (domains and row.get("analysis_mode") == "model" and row.get("status") == "succeeded"
                and row.get("scoring_system") == SPEECH_SCALE
                and isinstance(raw, (int, float)) and not isinstance(raw, bool) and 0 <= raw <= 1):
            level = PRACTICE if raw >= SPEECH_PRACTICE_MIN else NO_SIGNAL
            for domain in domains:
                add(domain, level, [row["task_type"]], NOTES["speech"])

    recall = measures.get("delayed_recall") or {}
    immediate, delayed = recall.get("immediate_recall_correct"), recall.get("delayed_recall_correct")
    if recall.get("recall_status") == "completed" and isinstance(immediate, int) and isinstance(delayed, int):
        level = FOLLOW_UP if immediate + delayed <= RECALL_FOLLOW_UP_MAX else NO_SIGNAL
        add("episodic_memory", level, ["delayed_recall"], NOTES["recall"])

    tmt = measures.get("trail_making_b") or {}
    if tmt.get("tmt_b_status") in ("completed", "timed_out"):
        elapsed = tmt.get("tmt_b_elapsed_ms")
        slow = tmt["tmt_b_status"] == "timed_out" or (isinstance(elapsed, int) and elapsed >= TMT_B_LIMIT_MS)
        for domain in ("executive_function", "processing_speed"):
            add(domain, FOLLOW_UP if slow else NO_SIGNAL, ["trail_making_b"], NOTES["tmt"])

    if (tmt.get("tmt_b_status") != TMT_EARLY_TERMINATED and isinstance(q5_result, dict)
            and q5_result.get("status") == "ok" and q5_result.get("tmt_b_status") != TMT_EARLY_TERMINATED):
        level = PRACTICE if q5_result.get("positive") else NO_SIGNAL
        for domain in ("episodic_memory", "executive_function", "processing_speed"):
            add(domain, level, list(Q5_TASKS), NOTES["q5"])
    return found


def _programs_for(domain, catalogue):
    return [p for p in catalogue if domain in p.get("domain_ids", [])]


def apply(result, measures=None, q5_result=None, catalogue=()):
    """Overwrite domains backed by actual measures; idempotent, so it can run again when Q5 finishes.

    Rule domains get their level; domains backed only by a model without agreed rules (speech) become
    reference_only. Demo recommendations citing a changed domain are dropped and the rule outcome adds
    recommendations: follow-up domains first, then practice domains (ACTIVE: training helps the domain
    that is trained, so flagged domains come first while the app still covers every domain)."""
    rows = result.get("task_results", [])
    outcomes = evaluate(rows, measures, q5_result)
    model_ok = {r["task_type"] for r in rows if r.get("analysis_mode") == "model" and r.get("status") == "succeeded"}
    changed = set()
    for domain in result["domains"]:
        name = domain["domain_id"]
        outcome = outcomes.get(name)
        if outcome:
            domain.update(status="evaluated", level=outcome["level"], supporting_tasks=outcome["supporting_tasks"],
                          mapping_version=RULE_VERSION, limitations=[*outcome["notes"], COMMON_NOTE])
            changed.add(name)
        elif domain["status"] == "evaluated" and model_ok.intersection(domain["supporting_tasks"]):
            domain.update(level=REFERENCE, mapping_version=REFERENCE_VERSION, limitations=[REFERENCE_NOTE])
            changed.add(name)
    if not changed:
        return
    kept = [r for r in result.get("recommendations", []) if not changed.intersection(r["domain_ids"])]
    added, seen = [], {r["program_id"] for r in kept}
    for level, reason in ((FOLLOW_UP, "추가 확인 권장 영역의 연습 활동"), (PRACTICE, "연습 권장 영역의 활동")):
        for domain in result["domains"]:
            if domain["domain_id"] in changed and domain["level"] == level:
                for program in _programs_for(domain["domain_id"], catalogue):
                    if program["id"] not in seen:
                        seen.add(program["id"])
                        added.append({"program_id": program["id"], "domain_ids": [domain["domain_id"]],
                                      "reason": reason})
    result["recommendations"] = added + kept
