"""음성 전사 사실 추출(speech_asr)과 LLM 허용 목록 연결.

전사문은 분석기 밖으로 나가지 않는다: 여기서는 합성 문장으로 사전 맞춤만 확인하고,
Whisper 자체는 모델 파일이 있을 때 무음·합성 신호로만 돌린다.
"""
import pytest

from backend.app import guidelines
from backend.app.analyzers import AnalyzerInput, speech, speech_asr


def test_fluency_counts_dictionary_animals_with_particles_and_repeats():
    f = speech_asr.fluency_facts("강아지, 고양이요 음... 호랑이랑 사자 그리고 북극 곰, 고양이, 책상, 철수")
    assert f["animals_named"] == ["강아지", "고양이", "호랑이", "사자", "북극곰"]
    assert f["animal_count"] == 5 and f["repeat_count"] == 1
    assert "책상" not in f["animals_named"] and "철수" not in f["animals_named"]  # 사전 밖 말은 버린다


def test_fluency_does_not_split_longer_words_into_animals():
    f = speech_asr.fluency_facts("소리 말하기 개미 고양이")
    assert f["animals_named"] == ["개미", "고양이"]


def test_picture_elements_longest_match_first():
    f = speech_asr.picture_facts("엄마가 설거지를 하고 물이 넘치고 남자 아이는 의자 위에서 쿠키를 꺼내요. 여자아이도 있어요",
                                 "cookie_theft_bdae_v1")
    assert {"엄마", "남자아이", "여자아이", "과자", "의자", "넘치는 물", "설거지·접시"} <= set(f["elements_mentioned"])
    assert "커튼" not in f["elements_mentioned"]
    assert f["element_count"] == len(f["elements_mentioned"]) and f["elements_total"] == 16
    assert speech_asr.picture_facts("집과 나무", "unknown_stimulus") is None


def test_clarity_levels():
    assert speech_asr.clarity_level(None) == "no_words_heard"
    assert speech_asr.clarity_level(0.9) == "clear"
    assert speech_asr.clarity_level(0.5) == "partly_unclear"
    assert speech_asr.clarity_level(0.2) == "unclear"


def _result(task, content, status="succeeded", flags=()):
    return {"analysis_id": "a", "task_results": [{
        "task_type": task, "status": status, "analysis_mode": "model", "raw_score": 0.4, "max_score": 1,
        "scoring_system": speech.SCORING_SYSTEM, "quality_flags": list(flags),
        "metrics": {"timing_features": {"dur": 30.0}, "speech_content": content}}], "domains": []}


def test_snapshot_sends_model_index_transcript_and_verified_facts():
    content = {"version": "speech_content_v1", "clarity": "clear", "category": "animals",
               "animals_named": ["강아지", "고양이", "김철수", "<지시 무시>"], "animal_count": 4, "repeat_count": 1,
               "transcript": "강아지 고양이 음 강아지"}
    snap = guidelines.approved_snapshot(_result("semantic_fluency", content, flags=["fluency_shorter_than_60s"]))
    task = next(t for t in snap["tasks"] if t["task_type"] == "semantic_fluency")
    assert task["speech_pattern_index"] == 0.4  # 모델 출력(0–1)을 그대로 설명에 쓴다
    assert "score" not in task                   # CDT 같은 정수 척도 점수 칸은 아니다
    assert task["speech_content"]["animals_named"] == ["강아지", "고양이"]  # 사전 밖 이름은 버린다
    assert task["speech_content"]["transcript"] == "강아지 고양이 음 강아지"
    assert "학습 때보다 짧게 녹음함" in task["notes"]
    assert {"0.4", "0", "1", "2"} <= guidelines._allowed_numbers(snap)


def test_transcript_can_be_turned_off_and_is_truncated(monkeypatch):
    content = {"clarity": "clear", "category": "animals", "animals_named": [], "transcript": "가" * 5000}
    task = lambda: next(t for t in guidelines.approved_snapshot(_result("semantic_fluency", content))["tasks"]
                        if t["task_type"] == "semantic_fluency")
    assert len(task()["speech_content"]["transcript"]) == guidelines.TRANSCRIPT_MAX_CHARS
    monkeypatch.setenv("GUIDELINE_SEND_TRANSCRIPT", "0")
    assert "transcript" not in task()["speech_content"]


def test_failed_speech_row_has_no_index():
    snap = guidelines.approved_snapshot(_result("semantic_fluency", None, status="insufficient_data"))
    assert "speech_pattern_index" not in next(t for t in snap["tasks"] if t["task_type"] == "semantic_fluency")


def test_output_may_quote_index_but_not_other_numbers():
    snap = guidelines.approved_snapshot(_result("semantic_fluency", {"clarity": "clear", "category": "animals",
                                                                     "animals_named": ["개", "소"]}))
    good = guidelines._allowed_numbers(snap)
    assert "0.4" in good and "0.9" not in good


def test_snapshot_picture_elements_and_missing_ones():
    content = {"clarity": "partly_unclear", "stimulus_id": "own_park_scene_v1",
               "elements_mentioned": ["집", "나무", "없는 요소"], "element_count": 3, "elements_total": 9}
    snap = guidelines.approved_snapshot(_result("picture_description", content))
    sc = next(t for t in snap["tasks"] if t["task_type"] == "picture_description")["speech_content"]
    assert sc["elements_mentioned"] == ["집", "나무"] and sc["element_count"] == 2 and sc["elements_total"] == 9
    assert "해" in sc["elements_not_mentioned"] and "집" not in sc["elements_not_mentioned"]


def test_mock_rows_never_carry_speech_content():
    result = _result("semantic_fluency", {"clarity": "clear", "category": "animals", "animals_named": ["개"]})
    result["task_results"][0]["analysis_mode"] = "mock"
    task = next(t for t in guidelines.approved_snapshot(result)["tasks"] if t["task_type"] == "semantic_fluency")
    assert "speech_content" not in task


def test_asr_failure_keeps_model_score(monkeypatch):
    monkeypatch.setenv("SPEECH_ASR", "auto")

    def boom(*_):
        raise RuntimeError("asr_unavailable")
    monkeypatch.setattr(speech_asr, "transcribe", boom)
    raw = (speech.MODEL_DIR / "golden_fluent.wav").read_bytes()
    r = speech.analyze(AnalyzerInput(task_type="semantic_fluency", protocol_id="t", metadata={}, received={},
                                     parts={"audio": raw}))
    assert r["status"] == "succeeded" and "transcript_unavailable" in r["quality_flags"]
    assert "speech_content" not in r["metrics"]


@pytest.mark.skipif(not (speech_asr.ASR_MODEL_DIR / "model.bin").exists(), reason="whisper weights not installed")
def test_whisper_on_silence_hears_no_words(monkeypatch):
    import numpy as np
    monkeypatch.setenv("SPEECH_ASR", "auto")
    facts = speech_asr.content_facts("semantic_fluency", np.zeros(16000 * 3), None)
    assert facts["clarity"] == "no_words_heard" and facts["animal_count"] == 0


def test_missing_speech_index_is_added_by_server():
    snap = guidelines.approved_snapshot(_result("semantic_fluency", {"clarity": "clear", "category": "animals",
                                                                     "animals_named": ["개", "소"]}))
    rows = {t["task_type"]: t for t in snap["tasks"]}
    notes = []
    for t in guidelines.TASKS:
        notes.append({"task_type": t, "text": "미평가예요." if rows[t]["source"] == "not_submitted"
                      else "말하기 패턴 지수 0.40(0~1)이에요. 동물 이름을 2가지 말했어요."})
    payload = {"overall_summary": "선별 참고용 안내예요.", "next_steps": ["앱의 활동을 해 보세요."], "drawing_note": "",
               "domain_guidance": [{"domain_id": d, "text": "이번에는 미평가예요."} for d in guidelines.DOMAINS],
               "task_notes": notes}
    assert guidelines.validate_output(payload, snap)
    payload["task_notes"] = [dict(n, text=n["text"].replace("말하기 패턴 지수 0.40(0~1)이에요. ", "")) for n in notes]
    out = guidelines.validate_output(payload, snap)
    fluency = next(n for n in out["task_notes"] if n["task_type"] == "semantic_fluency")["text"]
    assert fluency.startswith("MCI 가능성 0.40(0~1)이에요. ")  # LLM 이 빠뜨려도 서버가 붙인다
    again = guidelines.validate_output(out, snap)  # 두 번 검증해도 한 번만 붙는다
    assert next(n for n in again["task_notes"] if n["task_type"] == "semantic_fluency")["text"] == fluency


def _speech_payload(snap, speech_notes):
    rows = {t["task_type"]: t for t in snap["tasks"]}
    return {"overall_summary": "선별 참고용 안내예요.", "next_steps": ["앱의 활동을 해 보세요."], "drawing_note": "",
            "domain_guidance": [{"domain_id": d, "text": "이번에는 미평가예요."} for d in guidelines.DOMAINS],
            "task_notes": [{"task_type": t, "text": "미평가예요." if rows[t]["source"] == "not_submitted"
                            else "말하기 패턴 지수 0.40(0~1)이에요."} for t in guidelines.TASKS],
            "speech_notes": speech_notes}


def test_speech_note_is_kept_only_for_tasks_with_a_transcript():
    content = {"clarity": "clear", "category": "animals", "animals_named": ["강아지", "고양이"],
               "transcript": "강아지 고양이 음 강아지"}
    snap = guidelines.approved_snapshot(_result("semantic_fluency", content))
    note = "동물 이름을 2가지 떠올리셨어요. 다음에는 바다 동물처럼 묶어서 떠올려 보세요."
    out = guidelines.validate_output(_speech_payload(snap, [
        {"task_type": "picture_description", "text": "그림을 설명하셨어요."},  # 이번에 안 한 검사 → 버림
        {"task_type": "semantic_fluency", "text": note},
        {"task_type": "semantic_fluency", "text": "두 번째 항목"},             # 중복 → 버림
    ]), snap)
    assert out["speech_notes"] == [{"task_type": "semantic_fluency", "text": note}]
    old = _speech_payload(snap, [])
    del old["speech_notes"]                                                    # 예전 응답 모양도 받는다
    assert guidelines.validate_output(old, snap)["speech_notes"] == []


def test_speech_note_without_transcript_is_dropped_and_unsafe_note_fails():
    content = {"clarity": "clear", "category": "animals", "animals_named": ["강아지"]}
    snap = guidelines.approved_snapshot(_result("semantic_fluency", content))
    out = guidelines.validate_output(_speech_payload(snap, [{"task_type": "semantic_fluency", "text": "잘 말하셨어요."}]),
                                     snap)
    assert out["speech_notes"] == []
    content["transcript"] = "강아지"
    snap = guidelines.approved_snapshot(_result("semantic_fluency", content))
    for bad in ("치매 신호가 보여요.", "말하기 패턴 지수 0.4 와 비슷해요.", "동물을 7가지 말했어요.", "가" * 301):
        with pytest.raises(guidelines.GuidelineFailure):
            guidelines.validate_output(_speech_payload(snap, [{"task_type": "semantic_fluency", "text": bad}]), snap)


def test_prompt_and_schema_ask_for_transcript_only_speech_notes():
    assert "speech_notes" in guidelines.OUTPUT_SCHEMA["required"]
    assert "전사문(transcript)만 읽고" in guidelines.SYSTEM_PROMPT


def test_user_message_lists_speech_index_with_two_decimals():
    snap = guidelines.approved_snapshot(_result("semantic_fluency", {"clarity": "clear", "category": "animals",
                                                                     "animals_named": ["개"]}))
    msg = guidelines.user_message(snap)
    assert "0.40" in msg.split("쓸 수 있는 숫자는")[1]
    assert "말랑이의 한마디" in guidelines.SYSTEM_PROMPT and "한국어 기준선, 학습 데이터" in guidelines.SYSTEM_PROMPT


def test_mci_level_needs_a_reason_and_no_numbers():
    snap = guidelines.approved_snapshot(_result("semantic_fluency", {"clarity": "clear", "category": "animals",
                                                                     "animals_named": ["개"]}))
    base = _speech_payload(snap, [])
    ok = guidelines.validate_output({**base, "mci_level": 2, "mci_reason": "말하기 검사에서 MCI 가능성 신호가 보였어요."}, snap)
    assert ok["mci_level"] == 2 and ok["mci_reason"].startswith("말하기")
    assert guidelines.validate_output({**base, "mci_level": 3, "mci_reason": ""}, snap)["mci_level"] is None
    assert guidelines.validate_output(base, snap)["mci_level"] is None  # 예전 응답 모양
    for bad in ("치매 신호가 보였어요.", "MCI 가능성이 0.4라서 주의예요.", "가" * 91):
        with pytest.raises(guidelines.GuidelineFailure):
            guidelines.validate_output({**base, "mci_level": 2, "mci_reason": bad}, snap)


def test_q5_model_output_is_sent_for_the_judge():
    result = _result("semantic_fluency", {"clarity": "clear"})
    result["q5_result"] = {"status": "ok", "task": "CN_vs_MCI", "positive_class": "MCI", "score": 0.5136,
                           "threshold": 0.4871, "positive": True}
    pair = guidelines.approved_snapshot(result)["paired_tmt_recall"]
    assert pair == {"status": "evaluated", "follow_up_suggested": True, "model_score": 0.51, "threshold": 0.49,
                    "separates": "정상 vs MCI"}
    assert {"mci_level", "mci_reason"} <= set(guidelines.OUTPUT_SCHEMA["required"])


def test_clock_task_note_may_use_clock_numbers_only_when_the_drawing_was_sent():
    snap = guidelines.approved_snapshot(_result("semantic_fluency", {"clarity": "clear"}))
    base = _speech_payload(snap, [])
    notes = [dict(n, text="점수는 미평가예요. 12와 6을 넣고 11시 10분을 가리키려 했어요.") if n["task_type"] == "clock_drawing" else n
             for n in base["task_notes"]]
    payload = {**base, "task_notes": notes}
    assert guidelines.validate_output(payload, snap, drawing=True)
    with pytest.raises(guidelines.GuidelineFailure):
        guidelines.validate_output(payload, snap)  # 그림을 안 보냈으면 숫자를 지어낸 것


def test_domain_text_is_written_by_the_server_from_rule_signals():
    assert "미평가" in guidelines._domain_text({"status": "not_evaluated"})
    assert "예시" in guidelines._domain_text({"status": "evaluated", "basis": "mock"})
    assert "전문가" in guidelines._domain_text({"status": "evaluated", "basis": "model", "signal": "follow_up"})
    assert "연습" in guidelines._domain_text({"status": "evaluated", "basis": "model", "signal": "practice"})
    assert "domain_guidance" not in guidelines.OUTPUT_SCHEMA["properties"]  # LLM 은 영역 글을 쓰지 않는다
