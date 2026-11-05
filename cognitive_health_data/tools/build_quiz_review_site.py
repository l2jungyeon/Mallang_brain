"""Build only the public quiz review files for GitHub Pages. No Flutter/network."""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import re
import shutil

from serve_quiz_review import DATA_ROOT, WEB, validate_export

ROOT = DATA_ROOT.parent
DEFAULT_OUTPUT = ROOT / 'build/quiz_review_site'


def build_site(output: Path) -> set[str]:
    # Fail before writing anything when the captured Flutter examples are stale.
    validate_export()
    sources = {
        'index.html': WEB / 'index.html',
        'app.js': WEB / 'app.js',
        'style.css': WEB / 'style.css',
        'data/review.json': WEB / 'app_trials.json',
        'data/catalog.json': DATA_ROOT / 'bundled/catalog.json',
        'data/concepts.json': DATA_ROOT / 'bundled/concepts.json',
        'data/notice.txt': DATA_ROOT / 'bundled/NOTICE.md',
        'data/sources.json': DATA_ROOT / 'bundled/sources.json',
        'LICENSE': ROOT / 'LICENSE',
    }
    for image in sorted((DATA_ROOT / 'bundled/images').glob('MP_*.png')):
        if re.fullmatch(r'MP_[0-9]+\.png', image.name):
            sources[f'images/{image.name}'] = image
    document = json.loads(sources['data/review.json'].read_text(encoding='utf-8'))
    for row in document['entries']:
        for variant in row['variants']:
            asset = variant['trial'].get('image_asset')
            if asset and f'images/{Path(asset).name}' not in sources:
                raise ValueError('Missing review image: ' + asset)
    for source in sources.values():
        if not source.is_file() or source.is_symlink():
            raise ValueError('Missing or linked public source: ' + str(source))

    output = output.resolve()
    # Never overwrite inputs, follow output links, delete directories, or
    # accidentally publish pre-existing unrelated files in an output directory.
    if any(source.resolve().is_relative_to(output) for source in sources.values()):
        raise ValueError('Output must not contain the source files')
    expected = set(sources) | {'.nojekyll'}
    if output.exists():
        for path in output.rglob('*'):
            if path.is_symlink() or (path.is_file() and path.relative_to(output).as_posix() not in expected):
                raise ValueError('Output contains unrelated files; choose a new empty folder')
    for relative, source in sources.items():
        target = output / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, target)
    (output / '.nojekyll').write_text('', encoding='utf-8')
    return expected


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, default=DEFAULT_OUTPUT)
    args = parser.parse_args()
    try:
        files = build_site(args.output)
    except (ValueError, OSError) as error:
        raise SystemExit(str(error)) from error
    print(f'Quiz review site: {args.output.resolve()} ({len(files)} public files)')


if __name__ == '__main__':
    main()
