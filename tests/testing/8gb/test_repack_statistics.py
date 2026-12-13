"""Model-free regression checks for descriptive paired-analysis arithmetic."""
import importlib.util
import pathlib
import unittest

path = pathlib.Path(__file__).resolve().parents[3] / 'experiments/scripts/8gb-windows-laptop/compare_repack_repetitions.py'
spec = importlib.util.spec_from_file_location('repack_comparison', path)
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)


class StatisticsTests(unittest.TestCase):
    def test_signed_pair_differences(self):
        self.assertEqual(module.describe([-353.0, -352.0, -354.0]),
                         dict(n=3, mean=-353.0, minimum=-354.0, maximum=-352.0))

    def test_measured_zero_is_retained(self):
        self.assertEqual(module.describe([0.0])['mean'], 0.0)

    def test_empty_or_nonfinite_observations_rejected(self):
        for values in ([], [float('inf')], [float('nan')]):
            with self.assertRaises(ValueError):
                module.describe(values)


if __name__ == '__main__':
    unittest.main()
