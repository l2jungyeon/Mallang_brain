"""Verify captured app coverage and read-only local server boundaries."""
import hashlib
from http.server import ThreadingHTTPServer
import json
from pathlib import Path
import tempfile
import threading
import unittest
from unittest.mock import patch
from urllib.error import HTTPError
from urllib.request import Request, urlopen

import serve_quiz_review as review


class QuizReviewTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.document = json.loads((review.WEB / 'app_trials.json').read_text(encoding='utf-8'))
        cls.server = ThreadingHTTPServer(('127.0.0.1', 0), review.ReviewHandler)
        cls.thread = threading.Thread(target=cls.server.serve_forever, daemon=True)
        cls.thread.start()
        cls.base = f'http://127.0.0.1:{cls.server.server_port}'

    @classmethod
    def tearDownClass(cls):
        cls.server.shutdown()
        cls.server.server_close()
        cls.thread.join(timeout=2)

    def test_all_catalog_entries_and_29_real_app_kinds_are_present(self):
        catalog = json.loads((review.DATA_ROOT / 'bundled/catalog.json').read_text(encoding='utf-8'))
        selected = [r for r in self.document['entries'] if r['origin'] == 'catalog']
        self.assertEqual({r['id'] for r in selected}, {r['id'] for r in catalog})
        self.assertEqual(len(selected), 300)
        self.assertEqual(len({r['kind'] for r in self.document['entries']}), 29)
        self.assertEqual(len(self.document['entries']) - len(selected), 11)
        for row in self.document['entries']:
            self.assertTrue(row['variants'])
            for variant in row['variants']:
                trial = variant['trial']
                self.assertLessEqual(trial['level'], row['max_level'])
                if row['origin'] == 'catalog' and row['preview_basis'] == 'matching_catalog_item':
                    self.assertTrue(trial['id'].startswith(row['id'] + ':'))
                if trial['choices']:
                    self.assertIn(trial['answer'], range(len(trial['choices'])))

    def test_stale_exports_are_rejected(self):
        review.validate_export()
        with tempfile.TemporaryDirectory() as directory:
            altered = dict(self.document, catalog_sha256='stale')
            Path(directory, 'app_trials.json').write_text(json.dumps(altered), encoding='utf-8')
            with patch.object(review, 'WEB', Path(directory)):
                with self.assertRaisesRegex(ValueError, 'stale'):
                    review.validate_export()

    def test_site_and_real_data_and_images_are_served(self):
        for route in ['/', '/app.js', '/style.css', '/data/catalog.json', '/data/review.json', '/data/concepts.json', '/data/notice.txt']:
            with self.subTest(route=route), urlopen(self.base + route) as response:
                self.assertEqual(response.status, 200)
                self.assertEqual(response.headers['Cache-Control'], 'no-store')
                self.assertIn("script-src 'self'", response.headers['Content-Security-Policy'])
        with urlopen(self.base + '/images/MP_69.png') as response:
            image = response.read()
            actual = (review.DATA_ROOT / 'bundled/images/MP_69.png').read_bytes()
            self.assertEqual(hashlib.sha256(image).digest(), hashlib.sha256(actual).digest())

    def test_workspace_raw_material_and_traversal_are_not_exposed(self):
        for route in ['/raw/multipic.csv', '/.env', '/backend/.env', '/references/sources/pebl/COPYING', '/images/../raw/multipic.csv', '/images/%2e%2e%2fraw%2fmultipic.csv', '/data/../../backend/.env']:
            with self.subTest(route=route), self.assertRaises(HTTPError) as caught:
                urlopen(self.base + route)
            self.assertEqual(caught.exception.code, 404)
            caught.exception.close()
        with self.assertRaises(HTTPError) as caught:
            urlopen(Request(self.base + '/data/catalog.json', data=b'{}', method='POST'))
        self.assertEqual(caught.exception.code, 501)
        caught.exception.close()


if __name__ == '__main__':
    unittest.main()
