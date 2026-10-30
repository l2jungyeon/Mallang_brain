"""Build a bounded, attributed Korean training pack from pinned public sources.

No API keys, translation models, personal records, or runtime downloads.
Run fetch_training_sources.py first; the normal build is fully offline.
"""
from __future__ import annotations

import csv
import hashlib
import html
import itertools
import json
import random
import re
import zipfile
from collections import Counter
from pathlib import Path

DATA_ROOT = Path(__file__).resolve().parents[1]
ROOT = DATA_ROOT.parent
RAW = DATA_ROOT / "raw"
OUT = DATA_ROOT / "bundled"
CURATION = DATA_ROOT / "curation/training_curations.json"
VERSION = "ko_training_2026_10_v1"


def dump(path: Path, data: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def write_reference_docs() -> None:
    """Keep retained reference indexes from advertising deleted English banks."""
    base = DATA_ROOT / "references"
    index = json.loads((base / "domain_index.json").read_text(encoding="utf-8"))
    readme = """# 기존 과제 참조 자료 — 선별 후 유지 범위

2026-10-30: 앱에서 사용하는 새 콘텐츠는 [데이터 안내](../README.md)와
[선별 목록](../bundled/manifest.json)을 기준으로 한다. 이 폴더는 기존 과제의
규칙·출처 확인용이며 전체 원문 문제 은행이 아니다.

유지: PEBL의 기존 14개 과제, jsPsych의 기존 5개 구현 참조와 각각의 라이선스,
자체 한국어 demo, 7영역별 참조 목록. PEBL은 GPL 조건과 개별 자극 조건을 확인해야 하며
그 소스/자극을 Flutter 앱에 통째로 포함하지 않는다. Flutter 실행기는 별도 작성했다.

폐기: Analogy Questions·OpenTriviaQA 영문 전체 은행, 옛 DRM 단어 파일,
불필요한 reports/tools, 중복 assets/datasets 및 build_question_bank.py.
단어 관계·어법·문화권 지식 의존과 번역/권리 검토 부담 때문에 전체 번역하지 않았다.
기존 자체 한국어 문제와 비언어 과제 실행기는 재사용한다.

새 카탈로그는 300개 콘텐츠/검증 단위이며 고정 132개·학습 세트 72개·생성 검증 사례 96개다.
원자료 행 수나 과제 소스 수를 앱의 고정 문항 수와 합산하지 않는다.
앱에서 원자료를 다운로드하거나 번역하지 않는다. 개인 기록은 저장하지 않는다.

각 영역의 index.json 경로 중 cognitive_health_data/는 프로젝트 루트 기준이고 sources/는 이 폴더 기준이다.
영역 분류는 개발용 활동 설계 매핑이며 임상 진단/개선 효과를 뜻하지 않는다.
"""
    (base / "README_ko.md").write_text(readme, encoding="utf-8")
    for domain in index["domains"]:
        folder = base / "domains" / domain["domain_code"]
        current = dict(domain)
        current["notes"] = "선별 한국어 콘텐츠와 남겨 둔 과제 규칙 참조. 임상 규준과 앱 난이도는 별개다."
        dump(folder / "index.json", current)
        lines = [f"# {domain['domain_name_ko']} — 유지 자료", "",
                 "현재 앱 콘텐츠는 [선별 콘텐츠 안내](../../../README.md)를 따른다.", "",
                 "| 자료 | 참조 위치 | 이용 조건 |", "|---|---|---|"]
        for resource in domain["resources"]:
            lines.append(f"| {resource['title']} | `{resource['path']}` | {resource['license']} |")
        lines.extend(["", current["notes"], ""])
        (folder / "README_ko.md").write_text("\n".join(lines), encoding="utf-8")


def rotate(mask: int) -> int:
    return ((mask << 1) & 15) | (mask >> 3)


def net_valid(tiles: list[int], size: int) -> bool:
    seen = {0}
    stack = [0]
    edges = 0
    for i, tile in enumerate(tiles):
        for bit, dx, dy, opposite in [(1, 0, -1, 4), (2, 1, 0, 8), (4, 0, 1, 1), (8, -1, 0, 2)]:
            if not tile & bit:
                continue
            x, y = i % size + dx, i // size + dy
            if not (0 <= x < size and 0 <= y < size) or not tiles[y * size + x] & opposite:
                return False
            edges += 1
    while stack:
        i = stack.pop()
        for bit, offset in [(1, -size), (2, 1), (4, size), (8, -1)]:
            if tiles[i] & bit and i + offset not in seen:
                seen.add(i + offset)
                stack.append(i + offset)
    return len(seen) == len(tiles) and edges // 2 == len(tiles) - 1


def net_case(seed: int, level: int) -> dict:
    rng = random.Random(seed)
    size = 2 if level == 0 else 3
    tiles = [0] * (size * size)
    seen = {0}

    def visit(i: int) -> None:
        neighbors = [(1, 0, -1, 4), (2, 1, 0, 8), (4, 0, 1, 1), (8, -1, 0, 2)]
        rng.shuffle(neighbors)
        for bit, dx, dy, opposite in neighbors:
            x, y = i % size + dx, i // size + dy
            j = y * size + x
            if 0 <= x < size and 0 <= y < size and j not in seen:
                seen.add(j)
                tiles[i] |= bit
                tiles[j] |= opposite
                visit(j)

    visit(0)
    movable = rng.sample(range(len(tiles)), level + 1)
    fixed = [i for i in range(len(tiles)) if i not in movable]
    initial = list(tiles)
    for i in movable:
        initial[i] = rotate(initial[i])
    solutions = 0
    for turns in itertools.product(range(4), repeat=len(movable)):
        candidate = list(tiles)
        for i, count in zip(movable, turns):
            for _ in range(count):
                candidate[i] = rotate(candidate[i])
        solutions += net_valid(candidate, size)
    assert net_valid(tiles, size) and solutions > 0
    return {"matrix_size": size, "tiles": initial, "fixed_tiles": fixed,
            "solution": tiles, "valid_orientation_assignments": solutions}


def build() -> None:
    c = json.loads(CURATION.read_text(encoding="utf-8"))
    meta = json.loads((RAW / "multipic_metadata.json").read_text(encoding="utf-8"))
    if meta["version"] != 9 or meta["license"]["name"] != "CC BY 4.0":
        raise ValueError("Review changed source version/license")
    rows = {r["Code"]: r for r in csv.DictReader((RAW / "multipic.csv").read_text(encoding="utf-8-sig").splitlines(), delimiter=";") if r["Language"] == "Korean"}
    concepts = []
    with zipfile.ZipFile(RAW / "multipic.zip") as archive:
        for category, codes in c["pictures"].items():
            for code in codes:
                row = rows[str(code)]
                member = next(n for n in archive.namelist() if n.endswith(f"/PICTURE_{code}.png") and not n.startswith("__MACOSX"))
                asset = f"cognitive_health_data/bundled/images/MP_{code}.png"
                target = ROOT / asset
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_bytes(archive.read(member))
                measurements = []
                for field in ("Number of Responses", "Modal Response Percentage", "Familiarity", "H Statistic"):
                    raw = row[field]
                    measurements.append({"raw_column": field, "raw_value": raw,
                                         "value": float(raw.replace(",", ".")),
                                         "population": "Korean respondents", "age_group": "unconfirmed",
                                         "source_version": "9", "source_item_id": str(code)})
                concepts.append({"concept_id": f"MP:{code}", "source_item_id": str(code),
                                 "name": row["Modal Response"], "category": category,
                                 "accepted_names": [row["Modal Response"], *c["accepted_names"].get(row["Modal Response"], [])],
                                 "category_basis": "app_authored_not_source_norm", "image_asset": asset,
                                 "sha256": hashlib.sha256(target.read_bytes()).hexdigest(),
                                 "source_measurements": measurements})
    assert len(concepts) == 60 and len({x["name"] for x in concepts}) == 60
    by_code = {x["source_item_id"]: x for x in concepts}
    entries = []

    def add(kind: str, domain: str, payload: dict, source: str = "APP", units: str = "fixed_item", code: str | None = None) -> None:
        source_url = "https://doi.org/10.6084/m9.figshare.19328939.v9" if source == "MP" else None
        metrics = []
        if source == "MP" and code is not None:
            metrics = by_code[code]["source_measurements"]
        item = {"id": f"train_{kind}_{sum(e['activity_type'] == kind for e in entries) + 1:03}",
                "source_id": source, "activity_type": kind, "domains": {"primary": domain},
                "skills": [kind], "language": "ko-KR", "usage_scope": "training_only",
                "unit_type": units, "source_item_id": code,
                "stimulus": payload, "difficulty_parameters": {"basis": "developer_proposed", "clinical_validation": False},
                "source_url": source_url, "license": "CC-BY-4.0" if source == "MP" else "MIT",
                "attribution": "Duñabeitia et al., MultiPic v9; questions/category assignment by Mallang Brain" if source == "MP" else "Mallang Brain app-authored training content",
                "version": VERSION, "translation_status": "original_korean" if source == "APP" else "source_korean_with_app_authored_question",
                "review_status": "developer_reviewed_not_elderly_validated",
                "source_measurements": metrics,
                "app_estimates": {"difficulty": None, "success_rate": None, "attempt_count": 0}}
        item["checksum"] = hashlib.sha256(json.dumps(payload, sort_keys=True, ensure_ascii=False).encode()).hexdigest()
        entries.append(item)

    # Distribute selections across categories rather than taking the first block.
    groups = [[x for x in concepts if x["category"] == cat] for cat in c["pictures"]]
    spread = [group[i] for i in range(max(map(len, groups))) for group in groups if i < len(group)]
    for i, item in enumerate(spread[:24]):
        add("pictureNaming", "language", {"text": "그림의 이름을 말한 뒤 정답을 확인해 주세요.", "image_asset": item["image_asset"], "answer_text": item["name"], "self_check": True}, "MP", code=item["source_item_id"])
    for i, item in enumerate(spread[24:48]):
        distractors = [x["name"] for x in spread if x["concept_id"] != item["concept_id"]]
        random.Random(i).shuffle(distractors)
        add("pictureChoice", "language", {"text": "그림에 맞는 이름을 골라 주세요.", "image_asset": item["image_asset"], "choices": [item["name"], *distractors[:3]], "answer": 0}, "MP", code=item["source_item_id"])
    for i in range(24):
        a, b, third = [c["people"][(i + j) % 12] for j in range(3)]
        gift = c["gifts"][i % 12]
        particle = "을" if (ord(gift[-1]) - 0xAC00) % 28 else "를"
        text = f"{a} 씨가 {b} 씨에게 {gift}{particle} 건넸습니다."
        if i < 12:
            question, answer, choices = "받은 사람은 누구인가요?", 1, [a, b]
        else:
            text += f" {b} 씨는 다시 {third} 씨에게 건넸습니다."
            question, answer, choices = "마지막에 받은 사람은 누구인가요?", 2, [a, b, third]
        add("sentenceRoles", "language", {"text": text + "\n" + question, "choices": choices, "answer": answer})
    cats = list(c["pictures"])
    for item in spread[:24]:
        category = item["category"]
        choices = [category, *[x for x in cats if x != category][:3]]
        add("categoryChoice", "semantic_memory", {"text": "그림을 생활에서 쓰는 분류로 나누면 어디에 속할까요?", "image_asset": item["image_asset"], "choices": choices, "answer": 0}, "MP", code=item["source_item_id"])
    functions = list(c["functions"].values())
    for code, purpose in c["functions"].items():
        other = [x for x in functions if x != purpose]
        add("trivia", "semantic_memory", {"text": "그림 속 물건은 주로 언제 사용하나요?", "image_asset": by_code[code]["image_asset"], "choices": [purpose, *other[:3]], "answer": 0}, "MP", code=code)
    for text, answer, *other in c["analogies"]:
        add("analogy", "semantic_memory", {"text": text, "choices": [answer, *other], "answer": 0})
    story_sources = {}
    for sid, context, question, answer, *other in c["story_episodes"]:
        raw = (RAW / f"story_{sid}.html").read_text(encoding="utf-8")
        if "https://creativecommons.org/licenses/by/3.0/" not in raw:
            raise ValueError("Story license not approved")
        authors = [html.unescape(re.sub(r"<[^>]+>", "", x)).strip() for x in re.findall(r"<h3[^>]*>(.*?)</h3>", raw, re.S)[:3]]
        title_match = re.search(r'<h1[^>]*>.*?<span class="def">(.*?)</span>', raw, re.S)
        story_sources[sid] = {"id": sid, "title": html.unescape(title_match.group(1)) if title_match else sid, "url": f"https://www.storybookscanada.ca/stories/ko/{sid}/", "license": "CC-BY-3.0", "credits": authors, "sha256": hashlib.sha256(raw.encode()).hexdigest()}
        add("storyRecall", "episodic_memory", {"learning": [context], "text": question, "choices": [answer, *other], "answer": 0, "manual_learning": True}, "SBC", "learning_episode", sid)
        entries[-1].update(source_url=story_sources[sid]["url"], license="CC-BY-3.0", attribution="; ".join(authors), translation_status="korean_excerpt_paraphrased_and_shortened", changes="Korean text shortened/paraphrased; memory questions and distractors authored for this app; illustrations/audio not included")
    for i in range(24):
        pool = [spread[(i * 2 + j) % len(spread)]["name"] for j in range(6)]
        add("pairedRecall", "episodic_memory", {"words": pool}, "MP", "learning_episode")
    for i in range(12):
        pool = [spread[(i * 5 + j) % len(spread)]["name"] for j in range(5)]
        add("freeRecall", "episodic_memory", {"words": pool}, "MP", "learning_episode")
    for i in range(12):
        group = groups[i % len(groups)]
        offset = 3 if i >= len(groups) else 0
        group = group[offset:] + group[:offset]
        study = [x["name"] for x in group[:3]]
        lure = group[3]["name"]
        assert lure not in study
        add("recognition", "episodic_memory", {"learning": study, "lure": lure, "words": [x["name"] for x in group]}, "MP", "learning_episode")
    for kind, domain in [("gridCopy", "visuospatial"), ("netPuzzle", "visuospatial"), ("tower", "executive_function"), ("ruleSwitch", "executive_function"), ("visualSearch", "attention"), ("flanker", "attention"), ("digitSymbol", "processing_speed"), ("choiceReaction", "processing_speed")]:
        for i in range(12):
            level, seed = i % 3, 100 + i
            payload = {"seed": seed, "level": level, "generator_version": "app_rules_v1"}
            if kind == "netPuzzle": payload.update(net_case(seed, level))
            add(kind, domain, payload, "APP", "generator_qa_case")
    assert len(entries) == 300 and len({x["id"] for x in entries}) == 300
    # All choices are unambiguous by identity; review status does not imply norms.
    for entry in entries:
        p = entry["stimulus"]
        if entry["source_id"] == "MP" and "words" in p:
            by_name = {x["name"]: x["concept_id"] for x in concepts}
            p["concept_pool_ids"] = [by_name[w] for w in p["words"]]
            entry["checksum"] = hashlib.sha256(json.dumps(p, sort_keys=True, ensure_ascii=False).encode()).hexdigest()
        if "choices" in p:
            assert len(set(p["choices"])) == len(p["choices"])
            assert 0 <= p["answer"] < len(p["choices"])
        entry["domains"].update(secondary=[], mapping_basis="Development task-demand mapping", mapping_limitations=["Not a clinical diagnosis or proof of cognitive improvement"])
        entry["response_type"] = "spoken_self_check" if p.get("self_check") else "choice" if "choices" in p else "rule_based"
        entry["estimated_duration"] = {"seconds": 45, "basis": "developer_budget", "hard_limit": False}
        entry["source_url"] = entry["source_url"] or "app://mallang-brain/cognitive_health_data/curation/training_curations.json"
        expression = entry["license"]
        entry["license"] = {"spdx": expression, "url": {"CC-BY-4.0": "https://creativecommons.org/licenses/by/4.0/", "CC-BY-3.0": "https://creativecommons.org/licenses/by/3.0/", "MIT": "app://mallang-brain/LICENSE"}[expression], "commercial_status": "allowed_with_conditions", "conditions": ["attribution", "retain_notice", "indicate_changes"]}
        entry["translation_status"] = {"status": entry["translation_status"], "answer_collisions_checked": True}
        entry["review_status"] = {"source_verified": True, "license_verified": True, "korean_review": "developer_reviewed", "older_adult_pilot": "not_started", "clinical_validity_for_modified_app": "not_established", "release": "development_demo_only"}
        if "choices" in p:
            entry["answer"] = {"choice_index": p["answer"]}
        elif p.get("self_check"):
            entry["answer"] = {"canonical": p["answer_text"], "automatic_scoring": False}
        else:
            entry["scoring_rule"] = {"version": "app_rules_v1", "kind": entry["activity_type"]}
    OUT.mkdir(parents=True, exist_ok=True)
    dump(OUT / "catalog.json", entries)
    dump(OUT / "concepts.json", concepts)
    dump(OUT / "sources.json", {"MP": {"metadata": meta, "selected_concepts": len(concepts)}, "SBC": story_sources,
         "APP": {"license": "MIT", "author": "Mallang Brain", "changes": "Original Korean questions and independently written task generators"},
         "deferred": {"KRD": "bulk download exceeded 80 MB development cap; no entries imported", "KN14": "CC-BY-NC; permission required for commercial use", "KN15": "CC-BY-NC; permission required for commercial use", "CNT": "not needed for first bounded image pack", "KLP": "download/license unconfirmed", "HR": "asset permission unconfirmed", "ARA": "noncommercial conditions; not bundled"}})
    manifest = {"version": VERSION, "training_only": True, "entry_count": len(entries),
                "unit_counts": dict(Counter(e["unit_type"] for e in entries)), "domain_counts": dict(Counter(e["domains"]["primary"] for e in entries)),
                "activity_counts": dict(Counter(e["activity_type"] for e in entries)), "source_works": {"multipic_concepts": 60, "story_works": len(story_sources)},
                "screening_pool_policy": "Training IDs are not imported by screening; recheck concept overlap when team screening lists arrive",
                "validation": "Developer content/solver checks; not Korean elderly norms or clinical validation",
                "catalog_sha256": hashlib.sha256((OUT / "catalog.json").read_bytes()).hexdigest()}
    dump(OUT / "manifest.json", manifest)
    # Generated Dart embeds the same curated JSON; runtime has no I/O dependency.
    compact = json.dumps(entries, ensure_ascii=False, separators=(",", ":"))
    dart = "// GENERATED by cognitive_health_data/tools/build_training_pack.py; edit cognitive_health_data/curation/training_curations.json.\nconst trainingCatalogJson = r'''" + compact + "''';\n"
    aliases = {alias: canonical for canonical, variants in c["accepted_names"].items() for alias in variants}
    dart += "const trainingAliasesJson = r'''" + json.dumps(aliases, ensure_ascii=False) + "''';\n"
    dart += "const trainingConceptIdsJson = r'''" + json.dumps({x["name"]: x["concept_id"] for x in concepts}, ensure_ascii=False) + "''';\n"
    notice = "# Training content notices\n\nMultiPic v9: Duñabeitia et al., https://doi.org/10.6084/m9.figshare.19328939.v9, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Selected original PNGs unchanged; categories, questions and episodes created by Mallang Brain. Korean measurements retain original columns and values; age-specific validation unconfirmed.\n\n"
    for sid, source in story_sources.items():
        notice += f"Storybooks Canada {sid} ({source['title']}): {'; '.join(source['credits'])}. {source['url']} CC BY 3.0 (https://creativecommons.org/licenses/by/3.0/). Korean text shortened/paraphrased; questions added. No illustrations or audio copied.\n\n"
    notice += "All other questions/generators are app-authored under the project MIT license. Rules reference retained PEBL/jsPsych documentation and Simon Tatham Net design; no new GPL/C code port included. Source measurement values are not app scores, difficulty ratings, or efficacy evidence.\n"
    (OUT / "NOTICE.md").write_text(notice, encoding="utf-8")
    dart += "const trainingNotice = r'''" + notice + "''';\n"
    (ROOT / "lib/features/programs/training_catalog.g.dart").write_text(dart, encoding="utf-8")
    # Retain only references that remain part of the curated development pack.
    index_file = DATA_ROOT / "references/domain_index.json"
    index = json.loads(index_file.read_text(encoding="utf-8"))
    index["curation_version"] = VERSION
    index["full_english_banks_retained"] = False
    for domain in index["domains"]:
        domain["resources"] = [r for r in domain["resources"] if r["source"] != "training_pack" and not r["path"].startswith(("sources/analogy_questions", "sources/OpenTriviaQA", "assets/training/"))]
        domain["resources"].append({"source": "training_pack", "title": "Selected Korean training pack", "path": "cognitive_health_data/bundled/catalog.json", "kind": "curated_content_and_generator_cases", "license": "Per-item CC-BY-4.0 / CC-BY-3.0 / MIT", "fixed_question_count": None})
    dump(index_file, index)
    write_reference_docs()
    print(json.dumps(manifest, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    build()
