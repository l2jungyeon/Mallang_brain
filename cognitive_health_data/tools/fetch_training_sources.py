"""Download public research sources during development only; never called by Flutter."""
from __future__ import annotations

import hashlib
import json
import urllib.request
from pathlib import Path

DATA_ROOT = Path(__file__).resolve().parents[1]
OUT = DATA_ROOT / "raw"


def fetch(name: str, url: str, limit: int = 80_000_000) -> Path:
    OUT.mkdir(parents=True, exist_ok=True)
    target = OUT / name
    if target.exists():
        return target
    request = urllib.request.Request(url, headers={"User-Agent": "MallangBrain-ContentImport/1.0"})
    with urllib.request.urlopen(request, timeout=90) as response:
        data = response.read(limit + 1)
    if len(data) > limit:
        raise ValueError(f"Download exceeds development cap: {name}")
    target.write_bytes(data)
    return target


def main() -> None:
    meta = fetch("multipic_metadata.json", "https://api.figshare.com/v2/articles/19328939")
    article = json.loads(meta.read_text(encoding="utf-8"))
    if article["license"]["name"] != "CC BY 4.0" or article["version"] != 9:
        raise ValueError("Review changed MultiPic version/license")
    for file in article["files"]:
        if file["id"] in {34462376, 61770304}:
            name = "multipic.zip" if file["id"] == 34462376 else "multipic.csv"
            target = fetch(name, file["download_url"])
            if hashlib.md5(target.read_bytes()).hexdigest() != file["computed_md5"]:
                raise ValueError("Source checksum mismatch")
            print(name, target.stat().st_size)
    # Only the three reviewed CC-BY stories are needed to reproduce this pack.
    # NC candidates and the unused large dictionary export are not downloaded.
    for story in ("0294", "0001", "0087"):
        try:
            target = fetch(f"story_{story}.html", f"https://www.storybookscanada.ca/stories/ko/{story}/")
            print(target.name, target.stat().st_size)
        except Exception as error:
            print("source_unavailable", story, type(error).__name__)


if __name__ == "__main__":
    main()
