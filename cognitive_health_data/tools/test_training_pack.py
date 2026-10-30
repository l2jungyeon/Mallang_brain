"""Offline source/content checks, independent of Flutter and network access."""
import hashlib
import json
import unittest
from pathlib import Path

from build_training_pack import ROOT, net_valid


class TrainingPackTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.entries = json.loads((ROOT / 'cognitive_health_data/bundled/catalog.json').read_text(encoding='utf-8'))
        cls.concepts = json.loads((ROOT / 'cognitive_health_data/bundled/concepts.json').read_text(encoding='utf-8'))

    def test_pack_is_bounded_and_units_not_conflated(self):
        manifest = json.loads((ROOT / 'cognitive_health_data/bundled/manifest.json').read_text(encoding='utf-8'))
        self.assertEqual(len(self.entries), 300)
        self.assertEqual(len({e['id'] for e in self.entries}), 300)
        self.assertEqual(manifest['unit_counts'], {'fixed_item': 132, 'learning_episode': 72, 'generator_qa_case': 96})
        self.assertEqual(manifest['catalog_sha256'], hashlib.sha256((ROOT / 'cognitive_health_data/bundled/catalog.json').read_bytes()).hexdigest())

    def test_images_and_raw_norms_have_source_identity(self):
        self.assertEqual(len(self.concepts), 60)
        for concept in self.concepts:
            data = (ROOT / concept['image_asset']).read_bytes()
            self.assertEqual(data[:8], b'\x89PNG\r\n\x1a\n')
            self.assertEqual(hashlib.sha256(data).hexdigest(), concept['sha256'])
            for measure in concept['source_measurements']:
                self.assertEqual(measure['source_item_id'], concept['source_item_id'])
                self.assertEqual(measure['age_group'], 'unconfirmed')
                self.assertEqual(float(measure['raw_value'].replace(',', '.')), measure['value'])

    def test_training_only_attribution_and_answer_rules(self):
        for e in self.entries:
            self.assertEqual(e['usage_scope'], 'training_only')
            self.assertTrue(e['attribution'])
            self.assertTrue(e['license']['spdx'])
            self.assertFalse(e['estimated_duration']['hard_limit'])
            self.assertIsNone(e['app_estimates']['difficulty'])
            p = e['stimulus']
            expected = hashlib.sha256(json.dumps(p, sort_keys=True, ensure_ascii=False).encode()).hexdigest()
            self.assertEqual(expected, e['checksum'])
            if 'choices' in p:
                self.assertEqual(len(p['choices']), len(set(p['choices'])))
                self.assertIn(p['answer'], range(len(p['choices'])))
            if e['activity_type'] == 'recognition':
                self.assertNotIn(p['lure'], p['learning'])
                self.assertEqual(len(p['concept_pool_ids']), len(set(p['concept_pool_ids'])))
            if e['activity_type'] == 'pictureNaming':
                self.assertFalse(e['answer']['automatic_scoring'])
            if e['activity_type'] == 'storyRecall':
                self.assertEqual(e['license']['spdx'], 'CC-BY-3.0')
                self.assertTrue(p['manual_learning'])

    def test_generator_cases_have_real_solutions(self):
        for e in self.entries:
            if e['activity_type'] != 'netPuzzle':
                continue
            p = e['stimulus']
            self.assertTrue(net_valid(p['solution'], p['matrix_size']))
            self.assertGreater(p['valid_orientation_assignments'], 0)
            for i in p['fixed_tiles']:
                self.assertEqual(p['tiles'][i], p['solution'][i])

    def test_retired_banks_and_bloated_shards_are_gone(self):
        for relative in ['assets/datasets', 'cognitive_health_data/references/sources/analogy_questions', 'cognitive_health_data/references/sources/OpenTriviaQA', 'cognitive_health_data/references/stimuli']:
            self.assertFalse((ROOT / relative).exists(), relative)
        report = json.loads((ROOT / 'cognitive_health_data/curation/legacy_retirement.json').read_text(encoding='utf-8-sig'))
        self.assertEqual(report['status'], 'executed')
        self.assertGreater(sum(row['Bytes'] for row in report['removed']), 50_000_000)
        self.assertTrue((ROOT / 'cognitive_health_data/references/sources/pebl/COPYING').exists())


if __name__ == '__main__':
    unittest.main()
