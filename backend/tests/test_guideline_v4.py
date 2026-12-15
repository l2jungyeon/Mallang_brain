"""LLM 입력 v4: 선 잇기·회상 수치와 시계 그림. 합성 데이터만 사용."""
import asyncio
import base64

import pytest

from backend.app.guidelines import (GuidelineFailure, GuidelineService, approved_snapshot, revision,
                                    validate_output)
from backend.tests.test_guideline_results import (FALLBACK, PRIMARY, SETTINGS, good_output, message,
                                                  provider, result)

MEASURES = {
    "trail_making_b": {"tmt_b_status": "completed", "tmt_b_elapsed_ms": 125_400,
                       "tmt_b_commission_errors": 2, "tmt_b_omission_errors": 0},
    "delayed_recall": {"recall_status": "completed", "immediate_recall_correct": 7, "delayed_recall_correct": 6},
}
PNG = b"\x89PNG\r\n\x1a\n" + b"synthetic"


def test_snapshot_carries_tmt_and_recall_measures_as_plain_values():
    snapshot = approved_snapshot(result(measures=MEASURES))
    tasks = {t["task_type"]: t for t in snapshot["tasks"]}
    assert tasks["trail_making_b"] == {
        "task_type": "trail_making_b", "status": "measured", "source": "measured",
        "measures": {"status": "completed", "limit_text": "5분", "time_text": "2분 5초",
                     "order_errors": 2, "missed_circles": 0}}
    assert tasks["delayed_recall"]["measures"] == {
        "status": "completed", "words_shown": 10, "immediate_correct": 7, "delayed_correct": 6}
    # 결과 버전은 수치를 포함한다(같은 사실이면 같은 버전).
    assert revision(snapshot) != revision(approved_snapshot(result()))


def test_measured_numbers_may_appear_but_others_may_not():
    snapshot = approved_snapshot(result(measures=MEASURES))
    out = good_output(snapshot)
    notes = {t["task_type"]: t for t in out["task_notes"]}
    notes["trail_making_b"]["text"] = "선 잇기를 2분 5초 만에 마쳤고, 순서를 2번 바꿔 눌렀어요."
    notes["delayed_recall"]["text"] = "단어 10개 중 7개를 바로, 6개를 나중에 떠올렸어요."
    assert validate_output(out, snapshot)
    notes["delayed_recall"]["text"] = "단어 10개 중 9개를 떠올렸어요."
    with pytest.raises(GuidelineFailure, match="LLM_UNSAFE_OUTPUT"):
        validate_output(out, snapshot)


@pytest.mark.parametrize(("status", "elapsed", "missed", "text"), [
    ("completed", 55_000, 0, "선을 잇는 데 55초가 걸렸어요. 순서 실수는 2번, 잇지 못한 동그라미는 0개였어요."),
    ("timed_out", 300_000, 4, "5분 안에 선을 다 잇지 못했어요. 순서 실수는 2번, 잇지 못한 동그라미는 4개였어요."),
    ("aborted", None, None, "선 잇기를 도중에 중단했어요."),
])
def test_tmt_measurement_note_matches_status(status, elapsed, missed, text):
    measures = {"trail_making_b": {"tmt_b_status": status, "tmt_b_elapsed_ms": elapsed,
                                  "tmt_b_commission_errors": 2, "tmt_b_omission_errors": missed}}
    snapshot = approved_snapshot(result(measures=measures))
    output = good_output(snapshot)
    note = next(note for note in output["task_notes"] if note["task_type"] == "trail_making_b")
    note["text"] = text
    assert validate_output(output, snapshot)
    note["text"] = "미평가 검사입니다."
    with pytest.raises(GuidelineFailure, match="LLM_FACT_MISMATCH"):
        validate_output(output, snapshot)


def test_drawing_note_is_kept_only_when_a_drawing_was_sent():
    snapshot = approved_snapshot(result())
    out = dict(good_output(snapshot), drawing_note="둥근 테두리와 12개의 숫자를 모두 넣으셨어요. 바늘은 11과 2 쪽을 가리켜요.")
    assert validate_output(out, snapshot, drawing=True)["drawing_note"].startswith("둥근")
    assert validate_output(out, snapshot)["drawing_note"] == ""
    out["drawing_note"] = "치매 신호가 보여요."
    with pytest.raises(GuidelineFailure, match="LLM_UNSAFE_OUTPUT"):
        validate_output(out, snapshot, drawing=True)


def test_provider_sends_the_clock_png_as_an_image_block():
    snapshot = approved_snapshot(result())
    out = dict(good_output(snapshot), drawing_note="숫자를 둘레에 고르게 쓰셨어요.")
    p = provider([message(out)])
    payload = asyncio.run(p.generate({**snapshot, "drawing_attached": True}, image=PNG))
    assert payload["drawing_note"] == "숫자를 둘레에 고르게 쓰셨어요."
    content = p.client().messages.calls[0]["messages"][0]["content"]
    assert content[0] == {"type": "image", "source": {"type": "base64", "media_type": "image/png",
                                                      "data": base64.b64encode(PNG).decode()}}
    assert '"drawing_attached": true' in content[1]["text"]


def test_service_keeps_result_revision_independent_of_the_image():
    data = result(measures=MEASURES)
    snapshot = approved_snapshot(data)
    out = dict(good_output(snapshot), drawing_note="바늘 두 개를 그리셨어요.")
    next(note for note in out["task_notes"] if note["task_type"] == "trail_making_b")["text"] = (
        "선 잇기를 2분 5초 만에 마쳤어요."
    )
    service = GuidelineService(SETTINGS, provider([message(out)]))
    body = asyncio.run(service.generate(data, image=PNG))
    assert body["guideline_status"] == "succeeded", body["guideline_error_code"]
    assert body["result_revision"] == revision(snapshot)
    assert body["guideline"]["drawing_note"] == "바늘 두 개를 그리셨어요."
    assert body["guideline"]["model"] in (PRIMARY, FALLBACK)


def test_safe_negations_pass_but_claims_do_not():
    snapshot = approved_snapshot(result())
    out = good_output(snapshot)
    out["overall_summary"] = "이번 결과는 선별 참고용이며 진단이 아니에요. 평가하지 않은 영역은 정상으로 보지 않아요."
    assert validate_output(out, snapshot)
    out["overall_summary"] = "참고 결과로 보면 정상이에요."
    with pytest.raises(GuidelineFailure, match="LLM_UNSAFE_OUTPUT"):
        validate_output(out, snapshot)


def test_connection_and_server_errors_fall_back():
    import anthropic
    import httpx2
    from backend.tests.test_guideline_results import status_error
    snapshot = approved_snapshot(result())
    request = httpx2.Request("POST", "https://gateway.example/v1/messages")
    for first in (anthropic.APIConnectionError(request=request), status_error(anthropic.InternalServerError, 500)):
        p = provider([first, message(good_output(snapshot))])
        assert asyncio.run(p.generate(snapshot))["_model"] == FALLBACK


@pytest.mark.parametrize("phrase", ["진단 결과가 아니에요", "진단을 내리는 것이 아니에요", "의료 진단과는 달라요",
                                    "정상이라는 뜻은 아니에요", "정상 여부를 판단하지 않아요"])
def test_more_negation_phrasings_pass(phrase):
    snapshot = approved_snapshot(result())
    out = good_output(snapshot)
    out["overall_summary"] = f"선별 참고용 안내예요. {phrase}."
    assert validate_output(out, snapshot)
