"""Model-free checks for the GGUF memory calculation."""
import json
import struct
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'experiments/scripts/8gb-windows-laptop'))
import predict_gguf_memory as memory  # noqa: E402

PROTOCOLS = ROOT / 'experiments/protocols/8gb-windows-laptop'


def text(value):
    return struct.pack('<Q', len(value)) + value.encode()


def header(tensors):
    blob = b'GGUF' + struct.pack('<IQQ', 3, len(tensors), 1)
    blob += text('general.architecture') + struct.pack('<I', 8) + text('granitehybrid')
    for name, dims, kind, offset in tensors:
        blob += text(name) + struct.pack('<I', len(dims))
        blob += b''.join(struct.pack('<Q', d) for d in dims) + struct.pack('<IQ', kind, offset)
    return blob


class HeaderTests(unittest.TestCase):
    def read(self, blob):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / 'model.gguf'
            path.write_bytes(blob)
            return memory.read_header(path)

    def test_reads_descriptors_without_weights(self):
        metadata, tensors, _ = self.read(header([('blk.0.ffn_down.weight', [256, 8], 12, 0)]))
        self.assertEqual(metadata['general.architecture'], 'granitehybrid')
        self.assertEqual(tensors, [('blk.0.ffn_down.weight', [256, 8], 'Q4_K', 1152, 0)])

    def test_rejects_cut_header_and_unknown_type(self):
        blob = header([('a', [256, 8], 12, 0)])
        for bad in (blob[:-1], header([('a', [256, 8], 99, 0)]), b'NOPE' + blob[4:]):
            with self.assertRaises(ValueError):
                self.read(bad)

    def test_repack_rule(self):
        self.assertTrue(memory.is_repacked('blk.0.ffn_down.weight', [256, 8], 'Q4_K'))
        self.assertFalse(memory.is_repacked('blk.0.ffn_down.weight', [256, 7], 'Q4_K'))
        self.assertFalse(memory.is_repacked('blk.0.ffn_down.weight', [256, 8], 'Q5_K'))
        self.assertFalse(memory.is_repacked('token_embd.weight', [256, 8], 'Q4_K'))

    def test_mapped_span_stops_at_last_tensor_read_from_file(self):
        first, last = ('a', [256, 8], 'Q3_K', 880, 0), ('b', [256, 8], 'Q4_K', 1152, 896)
        self.assertEqual(memory.mapped_span([first, last]), 2048)
        self.assertEqual(memory.mapped_span([first]), 880)


class PredictionTests(unittest.TestCase):
    def setUp(self):
        self.report = json.loads((PROTOCOLS / 'memory-predictions.json').read_text(encoding='utf-8'))

    def test_recorded_values_match_the_calculator(self):
        self.assertEqual(self.report['status'], 'predictions-not-measurements')
        for model in self.report['models']:
            for row in model['predictions']:
                values = memory.calculate(model['facts'], row['context'], row['ubatch'], row['repack'])
                self.assertEqual(row['mib'], {k: round(v, 2) for k, v in values.items()})

    def test_files_match_the_register(self):
        register = json.loads((PROTOCOLS / 'memory-prediction-candidates.json').read_text(encoding='utf-8'))
        self.assertEqual([(m['filename'], m['sha256']) for m in register['models']],
                         [(m['filename'], m['sha256']) for m in self.report['models']])

    def test_known_h_micro_buffers(self):
        facts = self.report['models'][0]['facts']
        values = memory.calculate(facts, 4096, 128)
        for name, logged in (('repack', 352.12), ('attention_cache', 32), ('recurrent_state', 73.79),
                             ('compute', 70.5), ('output', 0.38)):
            self.assertAlmostEqual(values[name], logged, delta=0.01)
        self.assertEqual(memory.calculate(facts, 8192)['attention_cache'], 64)


if __name__ == '__main__':
    unittest.main()
