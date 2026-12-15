"""Compute recall facts from the app's versioned demo protocol."""
import re
from dataclasses import dataclass

# Keep this list in sync with demoRecallWords in Flutter's q5_input.dart.
_WORD_LISTS = {
    "demo_delayed_recall_v1": ("우산", "사과", "기차", "연필", "거울", "모자", "비누", "바다", "구름", "의자"),
}

# Dart RegExp follows ECMAScript: \s includes BOM and excludes NEL.
_SEPARATORS = re.compile(
    r"[\u0009-\u000d\u0020\u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff,，.。;]+"
)
MAX_RESPONSE_CHARS = 1024
MAX_RESPONSE_BYTES = 2048
MAX_RESPONSE_TOKENS = 250


def tokenize(response):
    return tuple(token for token in _SEPARATORS.split(response) if token)


@dataclass(frozen=True)
class RecallStage:
    correct_words: tuple[str, ...]
    out_of_list_count: int
    duplicate_count: int


@dataclass(frozen=True)
class RecallDetail:
    presented_words: tuple[str, ...]
    immediate: RecallStage
    delayed: RecallStage

    def snapshot(self):
        def stage_facts(stage):
            return {
                "correct_words": list(stage.correct_words),
                "out_of_list_count": stage.out_of_list_count,
                "duplicate_count": stage.duplicate_count,
            }

        immediate = set(self.immediate.correct_words)
        delayed = set(self.delayed.correct_words)
        return {
            "presented_words": list(self.presented_words),
            "immediate": stage_facts(self.immediate),
            "delayed": stage_facts(self.delayed),
            "retained": [word for word in self.presented_words if word in immediate & delayed],
            "immediate_only": [word for word in self.presented_words if word in immediate - delayed],
            "delayed_only": [word for word in self.presented_words if word in delayed - immediate],
        }


def analyze_recall_detail(protocol_id, immediate, delayed):
    words = _WORD_LISTS[protocol_id]
    targets = set(words)

    def stage(response):
        tokens = tokenize(response)
        unique = set(tokens)
        return RecallStage(
            correct_words=tuple(word for word in words if word in unique),
            out_of_list_count=sum(token not in targets for token in tokens),
            duplicate_count=len(tokens) - len(unique),
        )

    return RecallDetail(words, stage(immediate), stage(delayed))
