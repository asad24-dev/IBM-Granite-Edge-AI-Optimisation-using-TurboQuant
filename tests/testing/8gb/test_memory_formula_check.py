"""Model-free checks for the comparison with saved runs."""
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'experiments/scripts/8gb-windows-laptop'))
import check_memory_formulas as check  # noqa: E402


def request(before, tokens):
    return f'n_before_user={before}\ntask.n_tokens = {tokens}\n'


def saved(count, position):
    return f'created context checkpoint {count} of 32 (n_tokens = {position})\n'


class ReplayTests(unittest.TestCase):
    start = 'context checkpoints enabled, max = 32\n'

    def test_first_and_spaced_positions(self):
        log = self.start + request(6, 3277) + saved(1, 6) + saved(2, 3149)
        self.assertEqual(check.replay_checkpoints(log, 128, 128), ([6, 3149], [6, 3149]))

    def test_batch_limits_the_gap_before_the_end(self):
        # Runs 075 and 077 read the same input and saved at 3148 and 3208.
        log = self.start + request(38, 3276)
        self.assertEqual(check.replay_checkpoints(log, 128, 128)[1], [38, 3148])
        self.assertEqual(check.replay_checkpoints(log, 128, 64)[1], [38, 3208])

    def test_step_of_256_is_not_enough(self):
        log = self.start + request(100, 200) + request(356, 358)
        self.assertEqual(check.replay_checkpoints(log, 128, 128)[1], [100])
        log = self.start + request(100, 200) + request(357, 400)
        self.assertEqual(check.replay_checkpoints(log, 128, 128)[1], [100, 357])

    def test_invalidated_checkpoint_is_forgotten(self):
        erased = 'erased invalidated context checkpoint (n_tokens = 1000)\n'
        log = self.start + request(1000, 1100) + request(500, 600) + erased
        self.assertEqual(check.replay_checkpoints(log, 128, 128)[1], [1000, 500])

    def test_disabled_and_missing(self):
        self.assertEqual(check.replay_checkpoints(request(100, 900), 128, 128), ([], []))
        self.assertIsNone(check.replay_checkpoints(self.start, 128, 128))


class GrowthTests(unittest.TestCase):
    def test_checkpoints_plus_work_buffer(self):
        log = (saved(1, 6) + saved(2, 3149) + 'prompt eval time = 1.0 ms / 3276 tokens\n'
               + 'stop processing: n_tokens = 3300\n')
        growth = check.growth_after_load(log, {'heads': 32}, 4096, 128, 73.79)
        self.assertAlmostEqual(growth, 2 * 73.79 + 26)
        growth = check.growth_after_load(log, {'heads': 32}, 4096, 128, 73.79, flash=True)
        self.assertAlmostEqual(growth, 2 * 73.79)

    def test_spread_is_calculated_minus_measured(self):
        rows = [dict(x_calculated=3.0, x_measured=1.0), dict(x_calculated=1.0, x_measured=None),
                dict(x_calculated=1.0, x_measured=2.0)]
        self.assertEqual(check.spread(rows, 'x'), dict(sessions=2, lowest=-1.0, median=0.5, highest=2.0))

    def test_spread_leaves_out_rows_without_a_rule(self):
        self.assertEqual(check.spread([dict(x_calculated=None, x_measured=1.0)], 'x'), dict(sessions=0))


class PublishedResultTests(unittest.TestCase):
    def test_results_can_be_rebuilt_from_the_saved_logs(self):
        published = ROOT / 'experiments/processed-results/8gb-windows-laptop/native-memory-formula-check'
        self.rebuild(published, '--through-run', '84')
        self.rebuild(published / 'runs-085-122', '--from-run', '85', '--through-run', '122')

    def rebuild(self, published, *runs):
        with tempfile.TemporaryDirectory() as folder:
            output = Path(folder) / 'new'
            subprocess.run([sys.executable, check.__file__, '--output', output, *runs, '--facts',
                            ROOT / 'experiments/protocols/8gb-windows-laptop/memory-check-facts.json'],
                           check=True, capture_output=True)
            for name in ('sessions.csv', 'summary.json'):
                self.assertEqual((output / name).read_text(encoding='utf-8'),
                                 (published / name).read_text(encoding='utf-8'))
            # The generator changed, so compare the archived inputs independently of its hash.
            original = json.loads((published / 'provenance.json').read_text(encoding='utf-8'))
            rebuilt = json.loads((output / 'provenance.json').read_text(encoding='utf-8'))
            self.assertEqual(rebuilt['inputs'], original['inputs'])


if __name__ == '__main__':
    unittest.main()
