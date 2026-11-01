"""Read-only, loopback-only review site. No FastAPI, Flutter runtime or paid APIs."""
from __future__ import annotations

import argparse
import hashlib
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
from pathlib import Path
import re
from urllib.parse import unquote, urlsplit
import webbrowser

from export_quiz_review import current_sources, DATA_ROOT, review_revision

WEB = DATA_ROOT / 'review'


def validate_export() -> None:
    captured = WEB / 'app_trials.json'
    if not captured.exists():
        raise ValueError('Review examples missing. Run cognitive_health_data/tools/export_quiz_review.py')
    document = json.loads(captured.read_text(encoding='utf-8'))
    actual = hashlib.sha256((DATA_ROOT / 'bundled/catalog.json').read_bytes()).hexdigest()
    if (document['catalog_sha256'] != actual or document['source_sha256'] != current_sources()
            or document.get('review_revision') != review_revision(actual, document['source_sha256'])):
        raise ValueError('Review examples are stale. Run cognitive_health_data/tools/export_quiz_review.py')


class ReviewHandler(BaseHTTPRequestHandler):
    def log_message(self, fmt: str, *args: object) -> None:
        pass  # Do not log review notes, input or raw payloads.

    def do_GET(self) -> None:
        path = unquote(urlsplit(self.path).path)
        routes = {
            '/': (WEB / 'index.html', 'text/html'),
            '/index.html': (WEB / 'index.html', 'text/html'),
            '/app.js': (WEB / 'app.js', 'text/javascript'),
            '/style.css': (WEB / 'style.css', 'text/css'),
            '/data/review.json': (WEB / 'app_trials.json', 'application/json'),
            '/data/catalog.json': (DATA_ROOT / 'bundled/catalog.json', 'application/json'),
            '/data/concepts.json': (DATA_ROOT / 'bundled/concepts.json', 'application/json'),
            '/data/notice.txt': (DATA_ROOT / 'bundled/NOTICE.md', 'text/plain'),
            '/test/browser-smoke.html': (WEB / 'tests/browser-smoke.html', 'text/html'),
            '/test/browser-smoke.js': (WEB / 'tests/browser-smoke.js', 'text/javascript'),
        }
        if re.fullmatch(r'/images/MP_[0-9]+\.png', path):
            candidate, mime = DATA_ROOT / 'bundled/images' / path.rsplit('/', 1)[-1], 'image/png'
        elif path in routes:
            candidate, mime = routes[path]
        else:
            self.send_error(404)
            return
        if not candidate.is_file():
            self.send_error(404)
            return
        data = candidate.read_bytes()
        self.send_response(200)
        self.send_header('Content-Type', mime + ('; charset=utf-8' if mime.startswith(('text/', 'application/json')) else ''))
        self.send_header('Content-Length', str(len(data)))
        self.send_header('Cache-Control', 'no-store')
        self.send_header('X-Content-Type-Options', 'nosniff')
        self.send_header('Content-Security-Policy', "default-src 'self'; img-src 'self'; style-src 'self' 'unsafe-inline'; script-src 'self'; connect-src 'self'; frame-src 'self'; object-src 'none'; base-uri 'none'")
        self.end_headers()
        self.wfile.write(data)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--port', type=int, default=8765)
    parser.add_argument('--open', action='store_true', help='Open the review site in your browser')
    args = parser.parse_args()
    try:
        validate_export()
        server = ThreadingHTTPServer(('127.0.0.1', args.port), ReviewHandler)
    except ValueError as error:
        raise SystemExit(str(error)) from error
    except OSError as error:
        raise SystemExit(f'Cannot start local review on port {args.port}. Check an existing server or use --port 8766. ({error})') from error
    url = f'http://127.0.0.1:{server.server_port}/'
    print(f'Quiz review: {url} (Ctrl+C to stop)', flush=True)
    if args.open:
        webbrowser.open(url)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()


if __name__ == '__main__':
    main()
