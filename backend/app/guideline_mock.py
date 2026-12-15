"""Local, deterministic guidance from the same approved facts used by the result service."""

from .guidelines import LIMITATIONS_MIXED, early_tmt_note
from .models import TMT_EARLY_TERMINATED


def mock_guideline(fixture, snapshot):
    notes = []
    for task in snapshot["tasks"]:
        if task["source"] == "not_submitted":
            continue
        if task["task_type"] == "trail_making_b" and task.get("measures"):
            measures = task["measures"]
            text = (early_tmt_note(measures, snapshot.get("paired_tmt_recall") or {})
                    if measures["status"] == TMT_EARLY_TERMINATED else tmt_measurement_note(measures))
        elif task["task_type"] == "delayed_recall" and task.get("measures"):
            measures = task["measures"]
            if "recall_detail" in task:
                text = recall_measurement_note(task["recall_detail"])
            elif "immediate_correct" in measures and "delayed_correct" in measures:
                text = (f"바로 떠올린 단어는 {measures['immediate_correct']}개, "
                        f"나중에 떠올린 단어는 {measures['delayed_correct']}개예요.")
            else:
                continue
        elif task["source"] == "model":
            if task["status"] == "succeeded":
                text = "실제 모델의 참고 결과가 나왔어요. 검사 결과 화면에서 확인할 수 있어요."
            elif task["status"] == "insufficient_data":
                text = "입력 내용이 충분하지 않아 참고 점수를 내기 어려웠어요."
            else:
                text = "모델 분석을 완료하지 못했어요."
        else:
            continue
        notes.append({"task_type": task["task_type"], "text": text})

    guide = {**fixture, "task_notes": notes}
    if snapshot["analysis_mode"] == "mixed":
        guide.update(
            overall_summary="아래 안내는 검사 결과와 측정값을 쉽게 읽을 수 있도록 정리한 테스트용 설명이에요.",
            limitations=LIMITATIONS_MIXED,
            input_analysis_mode="mixed",
        )
    return guide


def recall_measurement_note(detail):
    def with_particle(word, consonant, vowel):
        has_final_consonant = (ord(word[-1]) - ord("가")) % 28 != 0
        return word + (consonant if has_final_consonant else vowel)

    def topic(words):
        last = with_particle(words[-1], "은", "는")
        if len(words) == 1:
            return last
        previous = with_particle(words[-2], "과", "와")
        return ", ".join([*words[:-2], f"{previous} {last}"])

    sentences = []
    if retained := detail["retained"]:
        sentences.append(f"{topic(retained)} 즉시 회상과 지연 회상에서 모두 기억했어요.")
    only = [
        f"{topic(words)} {stage} 회상에서만"
        for key, stage in (("immediate_only", "즉시"), ("delayed_only", "지연"))
        if (words := detail[key])
    ]
    if only:
        sentences.append(", ".join(only) + " 떠올렸어요.")
    return " ".join(sentences) or "즉시 회상과 지연 회상에서 떠올린 제시 단어가 없었어요."


def tmt_measurement_note(measures):
    status = measures["status"]
    if status == "aborted":
        return "선 잇기를 도중에 중단했어요."
    if status == "timed_out":
        note = f"정해진 {measures['limit_text']} 안에 선을 다 잇지 못했어요."
    elif time_text := measures.get("time_text"):
        particle = "이" if time_text.endswith("분") else "가"
        note = f"선을 잇는 데 {time_text}{particle} 걸렸어요."
    else:
        note = "선 잇기를 마쳤어요."
    counts = []
    if "order_errors" in measures:
        counts.append(f"순서 실수는 {measures['order_errors']}번")
    if "missed_circles" in measures:
        counts.append(f"잇지 못한 동그라미는 {measures['missed_circles']}개")
    if not counts:
        return note
    ending = "예요" if counts[-1].endswith("개") else "이에요"
    return f"{note} {', '.join(counts)}{ending}."
