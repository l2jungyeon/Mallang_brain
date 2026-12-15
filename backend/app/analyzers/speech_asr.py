"""음성 검사 전사(ASR)와 내용 사실 추출 — 담당: 이정연.

- 전사: faster-whisper large-v3-turbo 를 **이 서버 안에서만** 돌린다(음성·전사문은 외부로 나가지 않는다).
  가중치는 저장소 밖 SPEECH_ASR_MODEL_DIR (기본 /home/ubuntu/models/speech/whisper/large-v3-turbo).
- 전사문(transcript, 최대 1500자)은 결과 설명 LLM 입력용으로 metrics.speech_content 에 담는다
  (담당자 결정 2026-11-25; 로그·파일에는 남기지 않는다. SPEECH_ASR_KEEP_TRANSCRIPT=0 이면 빼고 사실만).
  함께 서버가 고정 사전과 맞춰 본 사실:
    의미 유창성 → 동물 사전에 있는 이름(중복 제거, 말한 순서)과 개수·반복 횟수
    그림 설명   → 그림별 고정 요소 목록 중 언급된 요소와 개수
    공통        → 전사가 얼마나 또렷했는지 3단계(clear / partly_unclear / unclear)
- 사전·요소 목록·또렷함 기준은 개발용(검증 전) 값이다. 한국어 표준 채점 기준이 아니다.

설정: SPEECH_ASR=auto(기본, GPU 있으면 GPU) | cpu | off.
"""
from __future__ import annotations

import ctypes
import glob
import logging
import math
import os
import re
import threading
from pathlib import Path

log = logging.getLogger("mallang.analyzers.speech_asr")

ASR_MODEL_DIR = Path(os.getenv("SPEECH_ASR_MODEL_DIR", "/home/ubuntu/models/speech/whisper/large-v3-turbo"))
ASR_MODEL_NAME = "whisper-large-v3-turbo"
CONTENT_VERSION = "speech_content_v1"

_lock = threading.Lock()
_model = None
_disabled_reason = None


def mode() -> str:
    return os.getenv("SPEECH_ASR", "auto").strip().lower()


def _preload_cuda_libs():
    """ctranslate2 는 CUDA 12 cuBLAS·cuDNN 을 시스템 경로에서 찾는다. 이 서버는 torch(cu128)가 설치한
    nvidia-* 패키지에만 있으므로 먼저 전역으로 올려 둔다. 없으면 조용히 넘어간다(CPU 로 대체)."""
    try:
        import nvidia
    except ImportError:
        return
    base = Path(next(iter(nvidia.__path__)))
    for pattern in ("cublas/lib/libcublasLt.so.12", "cublas/lib/libcublas.so.12", "cudnn/lib/libcudnn*.so.9"):
        for path in sorted(glob.glob(str(base / pattern))):
            try:
                ctypes.CDLL(path, mode=ctypes.RTLD_GLOBAL)
            except OSError:
                pass


def load():
    """모델을 한 번만 올린다. 실패하면 None (전사 없이 모델 점수만 낸다)."""
    global _model, _disabled_reason
    with _lock:
        if _model is not None or _disabled_reason is not None:
            return _model
        m = mode()
        if m == "off":
            _disabled_reason = "off"
            return None
        if not (ASR_MODEL_DIR / "model.bin").exists():
            _disabled_reason = "model_missing"
            log.warning("speech_asr_disabled reason=model_missing")
            return None
        from faster_whisper import WhisperModel

        attempts = [("cpu", "int8")] if m == "cpu" else [("cuda", "int8_float16"), ("cpu", "int8")]
        for device, compute in attempts:
            try:
                if device == "cuda":
                    _preload_cuda_libs()
                model = WhisperModel(str(ASR_MODEL_DIR), device=device, compute_type=compute)
                if device == "cuda":
                    # cuBLAS 가 실제 계산에서야 실패하는 경우가 있어 짧은 무음으로 한 번 돌려 본다.
                    import numpy as np
                    list(model.transcribe(np.zeros(16000, dtype=np.float32), language="ko")[0])
                _model = model
                log.warning("speech_asr_loaded device=%s compute=%s", device, compute)
                return _model
            except Exception as error:
                log.warning("speech_asr_load_failed device=%s class=%s", device, type(error).__name__)
        _disabled_reason = "load_failed"
        return None


# ── 전사 ─────────────────────────────────────────────────────────────────────
# Whisper 가 무음·소음에서 지어내는 문장(유튜브 자막 말투)은 버린다.
_HALLUCINATIONS = re.compile(r"시청해\s*주셔서|구독|좋아요|자막|MBC|KBS|SBS|뉴스\s*김|감사합니다\.?$")


def transcribe(y) -> tuple[str, float | None]:
    """(전사문, 또렷함 0–1). 전사문은 호출한 함수 안에서만 쓰고 버린다."""
    import numpy as np

    model = load()
    if model is None:
        raise RuntimeError("asr_unavailable")
    segments, _ = model.transcribe(np.asarray(y, dtype=np.float32), language="ko", beam_size=5,
                                   vad_filter=True, condition_on_previous_text=False)
    texts, weight, total = [], 0.0, 0.0
    for seg in segments:
        if seg.no_speech_prob > 0.6 and seg.avg_logprob < -1.0:
            continue
        text = seg.text.strip()
        if not text or _HALLUCINATIONS.search(text):
            continue
        dur = max(seg.end - seg.start, 0.01)
        texts.append(text)
        weight += dur * math.exp(seg.avg_logprob)
        total += dur
    return " ".join(texts), (weight / total if total else None)


# 평균 토큰 확신도(exp(avg_logprob)) 3단계. 합성 한국어 TTS 는 0.9 안팎. 개발용 경계값.
def clarity_level(confidence: float | None) -> str:
    if confidence is None:
        return "no_words_heard"
    if confidence >= 0.70:
        return "clear"
    if confidence >= 0.45:
        return "partly_unclear"
    return "unclear"


# ── 의미 유창성: 동물 사전 ───────────────────────────────────────────────────
# 개발용 사전(일상어 위주). 상위어(새·물고기·곤충)도 한 개로 센다. 사전 밖 동물은 세지 못한다(과소 계수).
ANIMALS = tuple(dict.fromkeys("""
개 강아지 고양이 소 송아지 황소 젖소 말 망아지 조랑말 돼지 멧돼지 양 염소 산양 닭 병아리 수탉 암탉 오리 거위 칠면조
토끼 산토끼 쥐 생쥐 들쥐 햄스터 다람쥐 청설모 고슴도치 두더지 박쥐 너구리 여우 늑대 곰 반달곰 북극곰 판다 팬더
호랑이 사자 표범 치타 재규어 퓨마 살쾡이 스라소니 하이에나 코끼리 기린 얼룩말 하마 코뿔소 낙타 사슴 노루 고라니 순록
캥거루 코알라 원숭이 고릴라 침팬지 오랑우탄 나무늘보 개미핥기 아르마딜로 수달 비버 족제비 담비 오소리 미어캣 라마 알파카
물개 바다표범 바다사자 물범 고래 돌고래 범고래 상어 가오리 문어 오징어 낙지 쭈꾸미 주꾸미 꼴뚜기 게 꽃게 가재 새우 랍스터
조개 굴 전복 소라 고둥 해파리 불가사리 성게 해마 거북 거북이 자라 악어 도마뱀 카멜레온 이구아나 뱀 구렁이 독사 코브라 살모사
개구리 두꺼비 올챙이 도롱뇽
물고기 생선 금붕어 잉어 붕어 메기 미꾸라지 송사리 피라미 연어 송어 참치 고등어 꽁치 갈치 명태 동태 대구 광어 우럭 도미 참돔
멸치 장어 뱀장어 복어 아귀 청어 정어리 열대어 구피
새 참새 비둘기 까치 까마귀 제비 독수리 매 솔개 부엉이 올빼미 학 두루미 황새 백로 왜가리 앵무새 잉꼬 카나리아 펭귄 타조
공작 공작새 갈매기 기러기 백조 고니 청둥오리 원앙 꿩 메추리 딱따구리 꾀꼬리 종달새 뻐꾸기 벌새 홍학 플라밍고 펠리컨
곤충 벌레 개미 벌 꿀벌 말벌 나비 나방 잠자리 매미 메뚜기 귀뚜라미 여치 사마귀 무당벌레 반딧불이 반딧불 풍뎅이 사슴벌레
장수풍뎅이 하늘소 파리 모기 바퀴벌레 거미 지네 노래기 전갈 진드기 벼룩 이 빈대 지렁이 달팽이 민달팽이 거머리 애벌레 누에
공룡 용
""".split()))
# '이'(머릿니)와 '용'(전설)은 조사·다른 말과 겹쳐 잘못 셀 수 있어 제외한다.
ANIMALS = tuple(a for a in ANIMALS if a not in ("이", "용"))
_ANIMAL_SET = frozenset(ANIMALS)
_ANIMALS_BY_LENGTH = sorted(ANIMALS, key=len, reverse=True)
# 동물 이름 뒤에 붙는 조사·어미(“고양이요”, “개랑”, “사자도”). 이 밖의 꼬리가 붙으면 동물로 세지 않는다.
_SUFFIXES = ("", "요", "이요", "이", "가", "는", "은", "도", "랑", "이랑", "하고", "나", "이나", "를", "을", "들", "고", "이고",
             "야", "이야", "예요", "이에요", "에요", "죠", "지", "이지", "새끼", "같은", "와", "과", "만", "까지", "한테",
             "님", "들이", "들도", "들요")
_TOKEN = re.compile(r"[가-힣A-Za-z]+")


def _animal_of(token: str) -> str | None:
    if token in _ANIMAL_SET:
        return token
    for name in _ANIMALS_BY_LENGTH:
        if token.startswith(name) and token[len(name):] in _SUFFIXES:
            return name
    return None


def fluency_facts(text: str) -> dict:
    tokens = _TOKEN.findall(text)
    named, repeats, i = [], 0, 0
    while i < len(tokens):
        # 띄어 쓴 합성어("북극 곰", "바다 표범")를 먼저 본다.
        pair = _animal_of(tokens[i] + tokens[i + 1]) if i + 1 < len(tokens) else None
        if pair and pair not in (tokens[i], tokens[i + 1]) and not _animal_of(tokens[i]):
            animal, i = pair, i + 2
        else:
            animal, i = _animal_of(tokens[i]), i + 1
        if animal is None:
            continue
        if animal in named:
            repeats += 1
        else:
            named.append(animal)
    return {"category": "animals", "animals_named": named, "animal_count": len(named), "repeat_count": repeats}


# ── 그림 설명: 그림별 고정 요소 ─────────────────────────────────────────────
# 요소 이름(쉬운 한국어) → 찾을 말 줄기. 띄어쓰기를 지운 전사문에서 긴 줄기부터 찾고, 찾은 자리는 다시 쓰지 않는다
# ("여자아이"를 찾은 자리에서 "여자"를 또 세지 않음). 개발용 목록이며 표준 내용 단위 채점이 아니다.
PICTURE_ELEMENTS = {
    "cookie_theft_bdae_v1": {
        "엄마": ("엄마", "어머니", "아주머니", "아줌마", "부인", "여자분", "여자"),
        "남자아이": ("남자아이", "남자애", "남자어린이", "소년", "아들", "남동생", "오빠", "남자"),
        "여자아이": ("여자아이", "여자애", "여자어린이", "소녀", "여동생", "누나", "언니", "딸"),
        "과자": ("쿠키", "과자"),
        "과자 단지": ("단지", "항아리", "쿠키통", "과자통", "통에서", "통을"),
        "의자": ("의자", "걸상", "발판", "스툴"),
        "넘어지려는 의자": ("넘어지", "넘어져", "넘어질", "쓰러지", "쓰러져", "쓰러질", "기울", "떨어지", "떨어져", "떨어질"),
        "싱크대": ("싱크대", "개수대", "싱크"),
        "넘치는 물": ("넘치", "넘쳐", "넘친", "흘러", "흐르", "쏟아", "물이", "물을", "물은", "물도"),
        "설거지·접시": ("설거지", "접시", "그릇", "컵"),
        "수도꼭지": ("수도꼭지", "꼭지", "수도"),
        "창문": ("창문", "창가", "창밖"),
        "커튼": ("커튼",),
        "찬장": ("찬장", "수납장", "선반", "부엌장", "캐비닛", "서랍"),
        "바깥 정원": ("정원", "마당", "바깥", "잔디"),
        "부엌": ("부엌", "주방"),
    },
    "own_park_scene_v1": {
        "해": ("태양", "햇빛", "햇살", "해님", "해가", "해는", "해도", "해와", "해랑"),
        "하늘": ("하늘",),
        "풀밭": ("잔디", "풀밭", "들판", "초원", "풀이", "풀", "땅"),
        "집": ("집", "주택", "건물"),
        "지붕": ("지붕",),
        "문": ("현관", "출입문", "문"),
        "나무": ("나무",),
        "두 사람": ("사람", "두명", "둘이", "남자", "여자", "아이", "친구", "부부", "가족", "어른"),
        "공원": ("공원",),
    },
}


def picture_facts(text: str, stimulus_id: str | None) -> dict | None:
    elements = PICTURE_ELEMENTS.get(stimulus_id or "")
    if elements is None:
        return None
    flat = re.sub(r"[^가-힣A-Za-z]", "", text)
    used = [False] * len(flat)
    found = set()
    stems = sorted(((stem, name) for name, ss in elements.items() for stem in ss), key=lambda x: -len(x[0]))
    for stem, name in stems:
        start = flat.find(stem)
        while start >= 0:
            end = start + len(stem)
            if not any(used[start:end]):
                used[start:end] = [True] * len(stem)
                found.add(name)
            start = flat.find(stem, end)
    mentioned = [name for name in elements if name in found]
    return {"stimulus_id": stimulus_id, "elements_mentioned": mentioned, "element_count": len(mentioned),
            "elements_total": len(elements)}


def content_facts(task_type: str, y, stimulus_id: str | None) -> dict | None:
    if mode() == "off":
        return None
    text, confidence = transcribe(y)
    facts = {"version": CONTENT_VERSION, "asr_model": ASR_MODEL_NAME, "clarity": clarity_level(confidence)}
    if task_type == "semantic_fluency":
        facts.update(fluency_facts(text))
    else:
        picture = picture_facts(text, stimulus_id)
        if picture is not None:
            facts.update(picture)
    if text and os.getenv("SPEECH_ASR_KEEP_TRANSCRIPT", "1") != "0":
        facts["transcript"] = text[:1500]
    # 집계만 로그에 (전사문·단어 없음).
    log.warning("speech_asr task=%s clarity=%s chars=%d", task_type, facts["clarity"], len(text))
    return facts


# 서버 시작과 함께 Whisper 를 백그라운드로 올려 첫 검사의 대기(약 15초)를 없앤다. 기본은 켬(SPEECH_ASR_PRELOAD=0 으로 끔).
# 이 모듈은 speech 분석기가 켜진 서버(REAL_ANALYZERS 에 speech)에서만 import 된다.
if os.getenv("SPEECH_ASR_PRELOAD", "1") == "1" and mode() != "off" and os.getenv("PYTEST_CURRENT_TEST") is None:
    threading.Thread(target=load, name="speech-asr-preload", daemon=True).start()
