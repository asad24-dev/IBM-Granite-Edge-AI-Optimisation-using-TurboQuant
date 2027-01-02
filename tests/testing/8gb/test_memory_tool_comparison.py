"""Model-free checks for the comparison with other memory estimates."""
import csv
import json
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'experiments/scripts/8gb-windows-laptop'))
import capture_memory_tools as capture  # noqa: E402
import compare_memory_tools as tools  # noqa: E402

PROTOCOLS = ROOT / 'experiments/protocols/8gb-windows-laptop'
RESULTS = ROOT / 'experiments/processed-results/8gb-windows-laptop'
Q3 = 'granite-4.0-h-micro-Q3_K_M.gguf'
Q3_BYTES = 1555472032


def models(path):
    return json.loads(path.read_text(encoding='utf-8'))['models']


class FormulaTests(unittest.TestCase):
    def setUp(self):
        self.facts = {m['filename']: m['facts'] for m in models(PROTOCOLS / 'memory-tool-facts.json')}

    def test_app_matches_the_estimator_audit(self):
        # native-estimator-comparison: 1527.918 weights, 320 cache, 128 compute, 64 backend.
        self.assertAlmostEqual(tools.app(Q3, Q3_BYTES, self.facts[Q3]), 2039.918, places=2)

    def test_app_has_no_estimate_outside_its_catalogue(self):
        name = 'granite-4.0-h-1b-Q4_K_M.gguf'
        self.assertIsNone(tools.app(name, 901162208, self.facts[name]))

    def test_llmfit_counts_every_layer_and_has_a_default(self):
        facts = dict(attention_layers=4, recurrent_layers=36, kv_heads=8, head_dimension=64)
        parameters = 1000 * 1024 ** 2
        self.assertAlmostEqual(tools.llmfit(facts, parameters, 'Q2_K'), 370 + 320 + 512)
        self.assertAlmostEqual(tools.llmfit(facts, parameters, 'Q4_1'), 580 + 320 + 512)

    def test_ramp_uses_file_size_only(self):
        self.assertAlmostEqual(tools.ramp(1000 * 1024 ** 2), 1500)


class SummaryTests(unittest.TestCase):
    def test_errors_and_wrong_order(self):
        rows = [dict(measured=100.0, x=90.0), dict(measured=200.0, x=80.0),
                dict(measured=None, x=5.0), dict(measured=300.0, x=None)]
        self.assertEqual(tools.summarise(rows, 'x'),
                         dict(files=2, lowest=-120.0, highest=-10.0, pairs=1, wrong_order=1))


    def test_a_tie_is_not_the_wrong_order(self):
        rows = [dict(measured=100.0, x=90.0), dict(measured=200.0, x=90.0)]
        self.assertEqual(tools.summarise(rows, 'x')['wrong_order'], 0)


class CaptureTests(unittest.TestCase):
    def test_register_names_cannot_reach_other_folders(self):
        capture.check_names([dict(filename=Q3)])
        for name in ('C:/models/' + Q3, '../' + Q3, 'models/' + Q3):
            with self.assertRaises(ValueError):
                capture.check_names([dict(filename=name)])

    def test_fit_projection_and_the_part_it_leaves_out(self):
        log = ('CPU compute buffer size =    29.50 MiB\n'
               '|   - Host               |                  340 =   223 +      87 +      29 |\n'
               '|   - CPU_REPACK         |                  632 =   632 +       0 +       0 |\n'
               'projected to use 340 MiB of host memory vs. 16003 MiB of total host memory\n')
        self.assertEqual(capture.read_fit(log), dict(counted_mib=340.0, compute_mib=29.5, left_out_mib=632.0))

    def test_parser_must_come_from_a_clean_checkout(self):
        build = b'vcs.revision=' + b'a1' * 20 + b' vcs.modified='
        self.assertEqual(capture.build_commit(build + b'false'), 'a1' * 20)
        with self.assertRaises(ValueError):
            capture.build_commit(build + b'true')

    def test_missing_lines_are_not_zero(self):
        self.assertEqual(set(capture.read_fit('').values()), {None})


class PublishedResultTests(unittest.TestCase):
    def test_table_can_be_rebuilt_from_the_saved_inputs(self):
        rows = tools.compare(
            models(PROTOCOLS / 'memory-tool-files.json'),
            {m['filename']: m['facts'] for m in models(PROTOCOLS / 'memory-tool-facts.json')},
            {m['filename']: m['settings'] for m in models(RESULTS / 'native-tool-comparison/tool-estimates.json')},
            tools.measured_runs(RESULTS / 'native-memory-formula-check/sessions.csv'))
        with open(RESULTS / 'native-tool-comparison/comparison.csv', newline='', encoding='utf-8') as stream:
            published = list(csv.DictReader(stream))
        rebuilt = [{k: '' if v is None else str(round(v, 1) if isinstance(v, float) else v)
                    for k, v in row.items()} for row in rows]
        self.assertEqual(rebuilt, published)
        summary = json.loads((RESULTS / 'native-tool-comparison/summary.json').read_text(encoding='utf-8'))
        self.assertEqual(tools.build_summary(rows), summary)

    def test_e6_table_has_the_saved_estimates_and_the_measured_values(self):
        def table(name):
            with open(RESULTS / 'native-tool-comparison' / name, newline='', encoding='utf-8') as stream:
                return list(csv.DictReader(stream))

        saved = {row['file']: row for row in table('comparison.csv') if row['sessions'] == '0'}
        results = table('e6-results.csv')
        self.assertEqual({row['file'] for row in results}, set(saved))
        for row in results:
            path, = (ROOT / 'experiments/manifests/8gb-windows-laptop/runs').glob(
                f"NATIVE-8GB-E6-*-{row['run']}.run-manifest.json")
            run = json.loads(path.read_text(encoding='utf-8'))
            self.assertEqual((run['model_file'], run['repack_mode']), (row['file'], 'on'))
            measured = dict(measured='afterLoadWorkingSetBytes', private_measured='afterLoadPrivateBytes')
            for column, value in row.items():
                if column in measured:
                    self.assertEqual(float(value), round(run['observations'][measured[column]] / 1024 ** 2, 1))
                elif column != 'run':
                    self.assertEqual(value, saved[row['file']][column])


if __name__ == '__main__':
    unittest.main()
