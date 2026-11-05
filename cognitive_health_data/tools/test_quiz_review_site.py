"""Check the public artifact and project-subdirectory hosting without APIs."""
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import json
from pathlib import Path
import tempfile
import threading
import unittest
from unittest.mock import patch
from urllib.parse import urljoin
from urllib.request import urlopen

import build_quiz_review_site as site


class QuietHandler(SimpleHTTPRequestHandler):
    def log_message(self, *args):
        pass


class QuizReviewSiteTest(unittest.TestCase):
    def test_artifact_allowlist_and_repeat_build_preserve_original_bytes(self):
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory) / 'site'
            expected = site.build_site(output)
            actual = {p.relative_to(output).as_posix() for p in output.rglob('*') if p.is_file()}
            self.assertEqual(actual, expected)
            self.assertEqual(len(list((output / 'images').glob('*.png'))), 60)
            self.assertEqual((output / 'data/review.json').read_bytes(), (site.WEB / 'app_trials.json').read_bytes())
            self.assertEqual((output / 'data/notice.txt').read_bytes(), (site.DATA_ROOT / 'bundled/NOTICE.md').read_bytes())
            self.assertEqual((output / 'LICENSE').read_bytes(), (site.ROOT / 'LICENSE').read_bytes())
            self.assertFalse(any(part in {'raw', 'backend', '.git', 'test', 'tools'} for p in actual for part in p.split('/')))
            self.assertEqual(site.build_site(output), expected)

    def test_reject_stale_examples_before_build(self):
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory) / 'site'
            with patch.object(site, 'validate_export', side_effect=ValueError('stale')):
                with self.assertRaisesRegex(ValueError, 'stale'):
                    site.build_site(output)
            self.assertFalse(output.exists())

    def test_reject_sources_and_unrelated_output_without_deleting(self):
        with self.assertRaisesRegex(ValueError, 'source files'):
            site.build_site(site.ROOT)
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory)
            secret = output / '.env'
            secret.write_text('synthetic sentinel', encoding='utf-8')
            with self.assertRaisesRegex(ValueError, 'unrelated'):
                site.build_site(output)
            self.assertEqual(secret.read_text(encoding='utf-8'), 'synthetic sentinel')
            self.assertFalse((output / 'index.html').exists())

    def test_project_subpath_loads_data_scripts_and_all_referenced_images(self):
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory) / 'Mallang_brain'
            site.build_site(output)
            handler = partial(QuietHandler, directory=directory)
            server = ThreadingHTTPServer(('127.0.0.1', 0), handler)
            thread = threading.Thread(target=server.serve_forever, daemon=True)
            thread.start()
            base = f'http://127.0.0.1:{server.server_port}/Mallang_brain/'
            try:
                for route in ['./', './app.js', './style.css', './data/catalog.json', './data/concepts.json', './data/notice.txt']:
                    with urlopen(urljoin(base, route)) as response:
                        self.assertEqual(response.status, 200)
                with urlopen(urljoin(base, './data/review.json')) as response:
                    document = json.load(response)
                self.assertEqual(document['catalog_count'], 300)
                self.assertEqual(document['activity_count'], 29)
                names = {Path(v['trial']['image_asset']).name for row in document['entries'] for v in row['variants'] if v['trial'].get('image_asset')}
                for name in names:
                    with urlopen(urljoin(base, './images/' + name)) as response:
                        self.assertEqual(response.read(), (site.DATA_ROOT / 'bundled/images' / name).read_bytes())
                html = (output / 'index.html').read_text(encoding='utf-8')
                self.assertIn('href="./style.css"', html)
                self.assertIn('src="./app.js"', html)
            finally:
                server.shutdown()
                server.server_close()
                thread.join(timeout=2)


if __name__ == '__main__':
    unittest.main()
