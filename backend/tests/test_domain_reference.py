"""Domain rules screening_rules_v1: published cut-points applied to actual measures only.

CDT (model score 0-5): 0-1 follow-up, 2-3 practice (NHATS). Recall immediate+delayed <= 3 follow-up
(NHATS). TMT-B not finished within 300 s follow-up (ADNI). Q5 positive -> practice. Speech stays
reference-only. Mock rows never produce a rule outcome.
"""
import copy
import json

import pytest

from backend.app import domain_rules as rules
from backend.app import main
from backend.app.analyzers import cdt
from backend.app.guidelines import approved_snapshot, validate_output
from test_api import api, make_job  # noqa: F401 — reuse the API fixture and synthetic uploads

FIXTURE = json.loads((main.FIXTURES / "screening_completed.json").read_text(encoding="utf-8"))
CATALOGUE = main.program_catalogue()


def cdt_row(score, mode="model"):
    return {"task_type": "clock_drawing", "status": "succeeded", "analysis_mode": mode,
            "scoring_system": "nhats_cdt_0_5", "raw_score": score, "max_score": 5}


def recall(immediate, delayed, status="completed"):
    return {"delayed_recall": {"recall_status": status, "immediate_recall_correct": immediate,
                               "delayed_recall_correct": delayed}}


def tmt(status="completed", elapsed=90_000):
    return {"trail_making_b": {"tmt_b_status": status, "tmt_b_elapsed_ms": elapsed,
                               "tmt_b_commission_errors": 0, "tmt_b_omission_errors": 0}}


def domains(result):
    return {d["domain_id"]: d for d in result["domains"]}


@pytest.mark.parametrize("score,level", [(0, rules.FOLLOW_UP), (1, rules.FOLLOW_UP), (2, rules.PRACTICE),
                                         (3, rules.PRACTICE), (4, rules.NO_SIGNAL), (5, rules.NO_SIGNAL)])
def test_cdt_cut_points(score, level):
    found = rules.evaluate([cdt_row(score)])
    assert found["visuospatial"]["level"] == found["executive_function"]["level"] == level


def test_mock_cdt_row_never_produces_a_rule():
    assert rules.evaluate([cdt_row(0, mode="mock")]) == {}


@pytest.mark.parametrize("immediate,delayed,level", [(2, 1, rules.FOLLOW_UP), (0, 0, rules.FOLLOW_UP),
                                                     (2, 2, rules.NO_SIGNAL), (10, 10, rules.NO_SIGNAL)])
def test_recall_cut_point(immediate, delayed, level):
    assert rules.evaluate([], recall(immediate, delayed))["episodic_memory"]["level"] == level


def test_aborted_or_incomplete_measures_are_not_judged():
    assert rules.evaluate([], {**recall(None, None, "aborted"), **tmt("aborted", None)}) == {}


@pytest.mark.parametrize("measure,level", [(tmt("timed_out", 300_000), rules.FOLLOW_UP),
                                           (tmt("completed", 299_999), rules.NO_SIGNAL)])
def test_tmt_b_time_limit(measure, level):
    found = rules.evaluate([], measure)
    assert found["executive_function"]["level"] == found["processing_speed"]["level"] == level


def test_strongest_signal_wins_and_tasks_merge():
    found = rules.evaluate([cdt_row(4)], {**tmt("timed_out", 300_000), **recall(5, 5)},
                           {"status": "ok", "positive": True})
    executive = found["executive_function"]
    assert executive["level"] == rules.FOLLOW_UP  # TMT-B timeout beats CDT no-signal and Q5 practice
    assert set(executive["supporting_tasks"]) == {"clock_drawing", "trail_making_b", "delayed_recall"}
    assert found["episodic_memory"]["level"] == rules.PRACTICE  # Q5 positive, recall above the cut-point
    assert found["episodic_memory"]["notes"] == [
        "선 잇기 수행시간과 오류 횟수, 즉시·지연 회상 정답 수를 종합한 선별 모델 결과를 바탕으로 추가 확인을 권고했어요."
    ]
    negative = rules.evaluate([], q5_result={"status": "ok", "positive": False})
    assert negative["episodic_memory"]["notes"] == []


def test_apply_sets_levels_reference_and_recommendations():
    result = copy.deepcopy(FIXTURE)
    speech = next(r for r in result["task_results"] if r["task_type"] == "semantic_fluency")
    speech["analysis_mode"] = "model"
    result["task_results"].insert(0, cdt_row(1))
    result["task_results"] = [r for r in result["task_results"] if r["task_type"] != "clock_drawing"
                              or r.get("analysis_mode") == "model"]
    rules.apply(result, recall(5, 5), None, CATALOGUE)
    d = domains(result)
    assert d["visuospatial"]["level"] == rules.FOLLOW_UP
    assert d["visuospatial"]["mapping_version"] == rules.RULE_VERSION
    assert rules.COMMON_NOTE in d["visuospatial"]["limitations"]
    assert d["episodic_memory"]["status"] == "evaluated" and d["episodic_memory"]["level"] == rules.NO_SIGNAL
    assert d["semantic_memory"]["level"] == rules.REFERENCE  # speech model only, no agreed rule
    assert d["language"]["level"] == rules.REFERENCE  # cites semantic fluency (speech model) too
    recommended = [(r["program_id"], r["domain_ids"]) for r in result["recommendations"]]
    assert recommended[0] == ("demo_shape_match_01", ["visuospatial"])  # follow-up domain first
    assert ("demo_rule_switch_01", ["executive_function"]) in recommended
    assert all("데모" not in r["reason"] for r in result["recommendations"])
    once = copy.deepcopy(result)
    rules.apply(result, recall(5, 5), None, CATALOGUE)
    assert result == once  # idempotent: runs again when Q5 finishes


def test_no_actual_measure_keeps_mock_result_unchanged():
    result = copy.deepcopy(FIXTURE)
    rules.apply(result, {}, None, CATALOGUE)
    assert result == FIXTURE


def test_llm_input_carries_signal_and_measured_tasks_without_numbers():
    result = copy.deepcopy(FIXTURE)
    result["task_results"] = [cdt_row(2)]
    rules.apply(result, {**recall(1, 1), **tmt()}, None, CATALOGUE)
    snapshot = approved_snapshot(result)
    by_domain = {d["domain_id"]: d for d in snapshot["domains"]}
    assert by_domain["visuospatial"] == {"domain_id": "visuospatial", "status": "evaluated",
                                         "basis": "model", "signal": "practice"}
    assert by_domain["episodic_memory"]["basis"] == "measured"
    assert by_domain["episodic_memory"]["signal"] == "follow_up"
    tasks = {t["task_type"]: t for t in snapshot["tasks"]}
    assert tasks["delayed_recall"] == {"task_type": "delayed_recall", "status": "measured", "source": "measured"}
    text = json.dumps(snapshot)
    assert "elapsed" not in text and "recall_correct" not in text  # numbers never leave the server
    payload = {
        "overall_summary": "선별 참고 안내예요.",
        "domain_guidance": [{"domain_id": d["domain_id"],
                             "text": "미평가 영역이에요." if d["status"] != "evaluated"
                             else "예시예요." if d["basis"] == "mock" else "참고 결과예요."}
                            for d in snapshot["domains"]],
        "task_notes": [{"task_type": t["task_type"], "text": "참고 결과예요." if t["status"] in ("succeeded", "measured")
                        else "미평가 검사예요."} for t in snapshot["tasks"]],
        "next_steps": ["앱의 활동을 꾸준히 해 보세요."],
    }
    assert validate_output(payload, snapshot)["overall_summary"] == "선별 참고 안내예요."


def test_api_applies_rules_to_a_real_cdt_row(api, monkeypatch):
    monkeypatch.setenv("REAL_ANALYZERS", "cdt")
    monkeypatch.setattr(cdt, "analyze", lambda inp: {
        "status": "succeeded", "scoring_system": "nhats_cdt_0_5", "raw_score": 3, "max_score": 5,
        "metrics": {}, "quality_flags": ["research_model_not_diagnostic"]})
    _, jid, _ = make_job(api)
    assert api.get(f"/api/v1/analyses/{jid}").json()["status"] == "processing"
    body = api.get(f"/api/v1/analyses/{jid}").json()
    d = domains(body)
    assert d["visuospatial"]["level"] == rules.PRACTICE
    assert d["language"]["level"] == "demo_example"
    assert body["recommendations"][0]["program_id"] == "demo_shape_match_01"


def speech_row(task, score):
    return {"task_type": task, "status": "succeeded", "analysis_mode": "model", "raw_score": score, "max_score": 1,
            "scoring_system": rules.SPEECH_SCALE, "quality_flags": [], "metrics": {}}


@pytest.mark.parametrize("score, level", [(0.5, rules.PRACTICE), (0.62, rules.PRACTICE), (0.49, rules.NO_SIGNAL)])
def test_speech_index_uses_the_0_5_cut_off_for_language_domains(score, level):
    result = copy.deepcopy(FIXTURE)
    result["task_results"] = [speech_row("semantic_fluency", score), speech_row("picture_description", 0.1)]
    rules.apply(result, {}, None, CATALOGUE)
    d = domains(result)
    assert d["semantic_memory"]["level"] == level and d["semantic_memory"]["mapping_version"] == rules.RULE_VERSION
    assert d["language"]["level"] == level  # 둘 중 더 강한 단계
    assert d["language"]["supporting_tasks"] == ["semantic_fluency", "picture_description"]
    if level == rules.PRACTICE:
        assert any("language" in r["domain_ids"] or "semantic_memory" in r["domain_ids"]
                   for r in result["recommendations"])  # 이제 활동 추천에 반영된다
