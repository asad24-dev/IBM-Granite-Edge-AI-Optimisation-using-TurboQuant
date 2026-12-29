"""Model-free checks for the chat requests taken from the saved engine logs."""
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'experiments/scripts/8gb-windows-laptop'))
import extract_chat_requests as extract  # noqa: E402

FINISHED = '| prompt eval time = 1.0 ms / {read} tokens (\n|        eval time = 1.0 ms / {answer} tokens (\n'
SIMILAR = 'selected slot by LCP similarity, sim_best = {:.3f} (> 0.100 thold), f_keep = {:.3f}\n'


class ReadRequestsTests(unittest.TestCase):
    def test_reads_each_request(self):
        log = ('n_before_user=38\ntask.n_tokens = 600\n'
               'created context checkpoint 1 of 32 (n_tokens = 38)\n'
               'created context checkpoint 2 of 32 (n_tokens = 472)\n'
               + FINISHED.format(read=600, answer=5)
               + 'n_before_user=-1\n' + SIMILAR.format(400 / 700, 400 / 604) + 'task.n_tokens = 700\n'
               'Checking checkpoint with [471, 471] against 400...\n'
               'Checking checkpoint with [37, 37] against 400...\n'
               'restored context checkpoint (n_tokens = 38, n_past = 38)\n'
               'erased invalidated context checkpoint (n_tokens = 472)\n'
               + FINISHED.format(read=662, answer=7))
        first, second = extract.read_requests(log)
        self.assertEqual(first, dict(before=38, input=600, shared=0, answer=5, read=600,
                                     restored='', erased='', dropped='', saved='38 472'))
        self.assertEqual(second, dict(before=0, input=700, shared=400, answer=7, read=662,
                                      restored=38, erased='472', dropped='', saved=''))

    def test_shared_start_is_known_when_everything_is_read_again(self):
        log = ('task.n_tokens = 86\n' + FINISHED.format(read=86, answer=137)
               + SIMILAR.format(41 / 286, 41 / 222) + 'task.n_tokens = 286\n'
               + 'forcing full prompt re-processing\n' + FINISHED.format(read=286, answer=5))
        self.assertEqual([r['shared'] for r in extract.read_requests(log)], [0, 41])

    def test_unclear_logs_are_an_error(self):
        first = 'task.n_tokens = 86\n' + FINISHED.format(read=86, answer=137)
        for log in ('task.n_tokens = 246\n',
                    first + FINISHED.format(read=80, answer=1),
                    first + SIMILAR.format(0.5, 0.9) + 'task.n_tokens = 286\n',
                    first + 'task.n_tokens = 286\nforcing full prompt re-processing\n',
                    first + SIMILAR.format(41 / 286, 41 / 222) + 'task.n_tokens = 286\n'
                    'Checking checkpoint with [37, 37] against 42...\n'):
            with self.subTest(log=log), self.assertRaises(ValueError):
                extract.read_requests(log)


class PublishedResultTests(unittest.TestCase):
    def test_table_can_be_rebuilt_from_the_saved_logs(self):
        with tempfile.TemporaryDirectory() as folder:
            output = Path(folder) / 'requests.csv'
            subprocess.run([sys.executable, extract.__file__, '--output', output], check=True, capture_output=True)
            published = ROOT / 'experiments/processed-results/8gb-windows-laptop/native-chat-requests/requests.csv'
            self.assertEqual(output.read_text(encoding='utf-8'), published.read_text(encoding='utf-8'))


if __name__ == '__main__':
    unittest.main()
