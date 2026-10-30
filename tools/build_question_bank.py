"""Build a lossless, paged Flutter pack from every downloaded fixed question.

No translation, answer generation, network access, or upstream edits. Run from
the repository root with backend/.venv/Scripts/python tools/build_question_bank.py.
"""
from __future__ import annotations

import argparse
import hashlib
import importlib.util
import json
import re
import unicodedata
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "cognitive_quizzes_7_domains"
OUT = ROOT / "assets/datasets"
PAGE_SIZE = 500


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def dump(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")


def normalized(value):
    return " ".join(unicodedata.normalize("NFC", value).split()).casefold()


def source_readers():
    spec = importlib.util.spec_from_file_location("native_readers", SOURCE / "tools/read_quizzes.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def fixed_banks():
    reader = source_readers()
    for path in sorted((SOURCE / "sources/analogy_questions/dataset").glob("*/*.jsonl")):
        name, split = path.parent.name, path.stem
        rows = []
        for number, raw in enumerate(reader.read_analogy(path), 1):
            stem = raw["stem"]
            choices = [" : ".join(pair) for pair in raw["choice"]]
            answer = raw["answer"]
            rows.append(make_item(
                f"analogy:{name}:{split}:{number:06d}", " : ".join(stem), choices,
                [answer] if isinstance(answer, int) and 0 <= answer < len(choices) else [],
                number, raw.get("prefix"),
            ))
        yield dict(id=f"analogy_{name}_{split}", kind="analogy", label=f"유추 / {name} / {split}",
                   path=path.relative_to(SOURCE).as_posix(), license="CC-BY-NC-4.0 (dataset card)", rows=rows)
    for path in sorted((SOURCE / "sources/OpenTriviaQA/categories").iterdir()):
        if not path.is_file():
            continue
        rows = []
        for number, raw in enumerate(reader.read_trivia(path), 1):
            choices = [c["text"] for c in raw["choices"]]
            answer = normalized(raw["answer_text"] or "")
            indices = [i for i, choice in enumerate(choices) if normalized(choice) == answer and answer]
            item = make_item(f"trivia:{path.name}:{number:06d}", raw["question"], choices,
                             indices, raw["source_line"], None)
            item["original_answer"] = raw["answer_text"]
            rows.append(item)
        yield dict(id=f"trivia_{path.name}", kind="trivia", label=f"생활 지식 원문 / {path.name}",
                   path=path.relative_to(SOURCE).as_posix(), license="CC-BY-SA-4.0", rows=rows)


def make_item(item_id, prompt, choices, answers, location, group):
    flags = []
    if not prompt or len(choices) < 2 or not answers:
        flags.append("answer_review_required")
    if len({normalized(c) for c in choices}) < len(choices):
        flags.append("duplicate_choices")
    if any(not c.strip() for c in choices):
        flags.append("empty_choice")
    signature = json.dumps([prompt, choices, answers], ensure_ascii=False, separators=(",", ":"))
    return dict(id=item_id, content_id=hashlib.sha256(signature.encode()).hexdigest()[:24],
                prompt=prompt, choices=choices, answers=answers, source_line=location,
                group=group, flags=flags)


def task_inventory():
    """Sources containing algorithms are counted as tasks, never as fixed rows."""
    tasks = {}
    for path in sorted((SOURCE / "domains").glob("*/index.json")):
        domain = read_json(path)
        for resource in domain["resources"]:
            if resource["kind"] != "interactive_task_source":
                continue
            entry = tasks.setdefault(resource["path"], dict(resource, domain_ids=[]))
            entry["domain_ids"].append(domain["domain_code"])
    for entry in tasks.values():
        entry["flutter_status"] = "source_informed_generator; not original runtime equivalence"
    return list(tasks.values())


def overlays(path):
    if not path.exists():
        return {}
    result = {}
    for line in path.read_text(encoding="utf-8-sig").splitlines():
        if line.strip():
            row = json.loads(line)
            if row["id"] in result:
                raise ValueError("Duplicate translation id")
            result[row["id"]] = row
    return result


def build(output=OUT, translation_file=None):
    output = Path(output)
    translations = overlays(translation_file or ROOT / "content/translations/ko.jsonl")
    seen = set()
    manifest = dict(schema_version="1.0", pack_version="source_bank_v1", page_size=PAGE_SIZE,
                    original_language="en", banks=[], fixed_rows=0, playable_rows=0,
                    translated_rows=0, review_rows=0, sources=read_json(SOURCE / "reports/sources.json"))
    counts, flag_counts = Counter(), Counter()
    for bank in fixed_banks():
        rows = bank.pop("rows")
        for row in rows:
            if row["id"] in seen:
                raise ValueError("Duplicate question id")
            seen.add(row["id"])
            translated = translations.get(row["id"])
            if translated:
                if translated.get("source_content_id") != row["content_id"]:
                    raise ValueError("Translation is stale")
                if (not translated.get("prompt") or len(translated["choices"]) != len(row["choices"])
                        or translated.get("status") not in {"machine", "reviewed"}
                        or any(not c.strip() for c in translated["choices"])):
                    raise ValueError("Invalid translation overlay")
                row["ko"] = translated
                manifest["translated_rows"] += 1
            row["playable"] = bool(row["answers"]) and len(row["choices"]) >= 2 and "empty_choice" not in row["flags"]
            flag_counts.update(row["flags"])
        bank.update(count=len(rows), playable=sum(r["playable"] for r in rows), shards=[])
        for start in range(0, len(rows), PAGE_SIZE):
            name = f"{bank['kind']}/{bank['id']}_{start // PAGE_SIZE:03d}.json"
            dump(output / name, rows[start:start + PAGE_SIZE])
            bank["shards"].append(f"assets/datasets/{name}")
        manifest["banks"].append(bank)
        manifest["fixed_rows"] += bank["count"]
        manifest["playable_rows"] += bank["playable"]
        counts[bank["kind"]] += bank["count"]
    unknown = translations.keys() - seen
    if unknown:
        raise ValueError("Unknown translation IDs")
    manifest["review_rows"] = manifest["fixed_rows"] - manifest["playable_rows"]
    manifest["counts"] = dict(counts)
    manifest["flags"] = dict(flag_counts)
    manifest["interactive_tasks"] = task_inventory()
    dump(output / "manifest.json", manifest)
    dump(output / "drm_lists.json", read_json(SOURCE / "stimuli/episodic_memory/drm_word_lists.json"))
    dump(output / "lexical.json", {
        "words": (SOURCE / "sources/pebl/battery/lexicaldecision/words.txt").read_text().split(),
        "nonwords": (SOURCE / "sources/pebl/battery/lexicaldecision/nonwords.txt").read_text().split(),
        "license": "GPL-2.0 baseline; see bundled PEBL_COPYING.txt",
    })
    notices = output / "notices"
    notices.mkdir(parents=True, exist_ok=True)
    for name, source in {
        "OpenTriviaQA_LICENSE.txt": "sources/OpenTriviaQA/LICENSE",
        "Analogy_DATASET_CARD.md": "sources/analogy_questions/README.md",
        "jsPsych_LICENSE.txt": "sources/jspsych-timelines/LICENSE",
        "PEBL_COPYING.txt": "sources/pebl/COPYING",
    }.items():
        (notices / name).write_bytes((SOURCE / source).read_bytes())
    print(json.dumps({k: manifest[k] for k in ("fixed_rows", "playable_rows", "review_rows", "translated_rows", "counts", "flags")}, ensure_ascii=False))
    return manifest


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=OUT)
    parser.add_argument("--translations", type=Path)
    args = parser.parse_args()
    build(args.output, args.translations)
