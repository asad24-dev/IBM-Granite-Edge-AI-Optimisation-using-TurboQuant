"""Model-free contracts for the bounded GGUF descriptor reader."""
import importlib.util
import struct
import tempfile
import unittest
from pathlib import Path

module_path = Path(__file__).resolve().parents[3]/'experiments/scripts/8gb-windows-laptop/inspect_gguf_repack.py'
spec = importlib.util.spec_from_file_location('gguf_audit', module_path)
audit = importlib.util.module_from_spec(spec)
spec.loader.exec_module(audit)


def fixture(name, dims, tid, payload_bytes):
    encoded = name.encode()
    header = b'GGUF' + struct.pack('<IQQ', 3, 1, 0)
    header += struct.pack('<Q', len(encoded)) + encoded + struct.pack('<I', len(dims))
    header += b''.join(struct.pack('<Q', d) for d in dims) + struct.pack('<IQ', tid, 0)
    return header + bytes((-len(header)) % 32) + bytes(payload_bytes)


class DescriptorTests(unittest.TestCase):
    def read(self, blob):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder)/'fixture.gguf'
            path.write_bytes(blob)
            return audit.read_model(path)

    def test_q4_shape_and_embedding_filter(self):
        for name, expected in (('blk.0.ffn_down.weight', 1152), ('token_embd.weight', 0)):
            result = self.read(fixture(name, [256, 8], 12, 1152))
            self.assertEqual(result['candidate_bytes'], expected)
            self.assertEqual(result['tensors'][0]['bytes'], 1152)
        result = self.read(fixture('blk.0.ffn_down.weight', [256, 7], 12, 1008))
        self.assertEqual(result['candidate_bytes'], 0)

    def test_q2_is_not_avx2_q4_candidate(self):
        result = self.read(fixture('blk.0.ffn_down.weight', [256, 8], 10, 672))
        self.assertEqual(result['candidate_bytes'], 0)
        self.assertEqual(result['tensors'][0]['bytes'], 672)

    def test_truncation_and_quant_row_rejected(self):
        with self.assertRaises(ValueError):
            self.read(fixture('x', [256, 8], 12, 1151))
        with self.assertRaises(ValueError):
            self.read(fixture('x', [255, 8], 12, 1152))


if __name__ == '__main__':
    unittest.main()
