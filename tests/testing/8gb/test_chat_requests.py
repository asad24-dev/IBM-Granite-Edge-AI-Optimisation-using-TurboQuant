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

    def test_shared_start_below_the_logged_similarity_comes_from_the_checkpoint_search(self):
        log = ('task.n_tokens = 286\n' + FINISHED.format(read=286, answer=5) + 'task.n_tokens = 724\n'
               + 'Checking checkpoint with [37, 37] against 41...\n' + FINISHED.format(read=686, answer=158))
        self.assertEqual([r['shared'] for r in extract.read_requests(log)], [0, 41])

    def test_two_possible_shared_starts_are_settled_by_the_first_token_read(self):
        log = ('task.n_tokens = 2154\n' + FINISHED.format(read=2154, answer=379)
               + SIMILAR.format(2532 / 2565, 1) + 'task.n_tokens = 2565\n{}' + FINISHED.format(read=33, answer=425))
        for start in (2531, 2532):
            requests = extract.read_requests(log.format(f'cached n_tokens = {start}, memory_seq_rm [{start}, end)\n'))
            self.assertEqual(requests[1]['shared'], start)
        with self.assertRaises(ValueError):
            extract.read_requests(log.format(''))

    def test_only_a_stopped_run_may_end_in_a_request(self):
        log = 'task.n_tokens = 86\nn_decoded =    100, tg = 6.5 t/s\nn_decoded =    388, tg = 6.6 t/s\n'
        [request] = extract.read_requests(log, stopped=True)
        self.assertEqual((request['answer'], request['read']), (388, ''))
        with self.assertRaisesRegex(ValueError, 'did not finish'):
            extract.read_requests(log)

    def test_stopped_request_never_gets_the_count_of_the_one_before(self):
        log = ('task.n_tokens = 86\nn_decoded =    100, tg = 6.5 t/s\n' + FINISHED.format(read=86, answer=137)
               + 'task.n_tokens = 246\n')
        with self.assertRaisesRegex(ValueError, 'did not finish'):
            extract.read_requests(log, stopped=True)

    def test_nothing_is_shared_when_the_request_turns_reuse_off(self):
        log = ('task.n_tokens = 57\n' + FINISHED.format(read=57, answer=81)
               + SIMILAR.format(1, 57 / 137) + 'task.n_tokens = 57\n' + FINISHED.format(read=57, answer=81))
        self.assertEqual([r['shared'] for r in extract.read_requests(log)], [0, 57])
        self.assertEqual([r['shared'] for r in extract.read_requests(log, reuse=False)], [0, 0])

    def test_unclear_logs_are_an_error(self):
        first = 'task.n_tokens = 86\n' + FINISHED.format(read=86, answer=137)
        last = FINISHED.format(read=286, answer=5)
        for message, log in (
                ('did not finish', 'task.n_tokens = 246\n'),
                ('two values for read', first + FINISHED.format(read=80, answer=1)),
                ('0 values fit', first + SIMILAR.format(0.5, 0.9) + 'task.n_tokens = 286\n' + last),
                ('is not known', first + 'task.n_tokens = 286\nforcing full prompt re-processing\n' + last),
                ('two values for the shared start',
                 first + SIMILAR.format(41 / 286, 41 / 222) + 'task.n_tokens = 286\n'
                 'Checking checkpoint with [37, 37] against 42...\n' + last)):
            with self.subTest(message), self.assertRaisesRegex(ValueError, message):
                extract.read_requests(log)


class PublishedResultTests(unittest.TestCase):
    def test_table_can_be_rebuilt_from_the_saved_logs(self):
        results = ROOT / 'experiments/processed-results/8gb-windows-laptop'
        self.rebuild(results / 'native-chat-requests/requests.csv')
        self.rebuild(results / 'native-chat-requests/requests-085-122.csv', '--sessions',
                     results / 'native-memory-formula-check/runs-085-122/sessions.csv')

    def rebuild(self, published, *options):
        with tempfile.TemporaryDirectory() as folder:
            output = Path(folder) / 'requests.csv'
            subprocess.run([sys.executable, extract.__file__, '--output', output, *options],
                           check=True, capture_output=True)
            self.assertEqual(output.read_text(encoding='utf-8'), published.read_text(encoding='utf-8'))


if __name__ == '__main__':
    unittest.main()
