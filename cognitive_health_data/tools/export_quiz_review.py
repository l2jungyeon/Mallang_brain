"""Capture actual Flutter content factories once; reviewing needs only Python/browser."""
from __future__ import annotations

import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess

DATA_ROOT = Path(__file__).resolve().parents[1]
ROOT = DATA_ROOT.parent
SOURCE_PATHS = [
    'lib/features/programs/adaptive_content.dart',
    'lib/features/programs/adaptive_program.dart',
    'lib/features/programs/training_catalog.dart',
    'lib/features/programs/training_catalog.g.dart',
    'lib/features/programs/preview/quiz_preview_content.dart',
    'lib/features/programs/preview/quiz_preview_trials.dart',
    'lib/features/programs/korean_content_bank.dart',
    'lib/features/programs/program_content.dart',
    'test/export_quiz_review_test.dart',
]


def current_sources() -> dict[str, str]:
    # Git may check source code out with CRLF on Windows; line endings do not
    # change the content factory and should not invalidate the captured examples.
    return {p: hashlib.sha256((ROOT / p).read_bytes().replace(b'\r\n', b'\n')).hexdigest() for p in SOURCE_PATHS}


def review_revision(catalog_sha256: str, sources: dict[str, str]) -> str:
    return hashlib.sha256(json.dumps({'catalog': catalog_sha256, 'sources': sources}, sort_keys=True).encode()).hexdigest()


def main() -> None:
    flutter = shutil.which('flutter')
    if not flutter:
        raise SystemExit('Flutter SDK is needed only when regenerating app examples.')
    env = dict(os.environ, EXPORT_QUIZ_REVIEW='1')
    subprocess.run([flutter, 'test', '--no-pub', 'test/export_quiz_review_test.dart',
                    '--reporter', 'expanded'], cwd=ROOT, env=env, check=True)
    captured = ROOT / 'build/quiz_review/app_trials.json'
    document = json.loads(captured.read_text(encoding='utf-8'))
    document['source_sha256'] = current_sources()
    document['review_revision'] = review_revision(document['catalog_sha256'], document['source_sha256'])
    destination = DATA_ROOT / 'review/app_trials.json'
    destination.parent.mkdir(parents=True, exist_ok=True)
    destination.write_text(json.dumps(document, ensure_ascii=False, separators=(',', ':')) + '\n', encoding='utf-8')
    print(f"Exported {document['catalog_count']} catalog entries / {document['activity_count']} activity types.")


if __name__ == '__main__':
    main()
