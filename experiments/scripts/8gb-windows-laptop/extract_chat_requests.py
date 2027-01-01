"""Save what the engine logged for every chat request in the saved native runs.

The file is used to test the chat forecast in the C# estimator library. Starts no
engine. Token counts only; no message text is read or saved.
"""
import argparse
import csv
import json
import re
from pathlib import Path

COLUMNS = ('run', 'profile', 'ubatch', 'flash', 'limit', 'before', 'input', 'shared', 'answer',
           'restored', 'erased', 'dropped', 'saved', 'read')
ONE = {
    'restored': r'restored context checkpoint.*?n_tokens = (\d+)',
    'read': r'prompt eval time =.*?/\s*(\d+) tokens',
    'answer': r'\|\s+eval time =.*?/\s*(\d+) tokens',
}
MANY = {
    'erased': r'erased invalidated context checkpoint.*?n_tokens = (\d+)',
    'dropped': r'erasing old context checkpoint.*?n_tokens = (\d+)',
    'saved': r'created context checkpoint.*?n_tokens = (\d+)',
}
SIMILAR = r'selected slot by LCP similarity, sim_best = ([\d.]+) .*?f_keep = ([\d.]+)'


def shared_tokens(similar, size, held, start):
    """Solve the shared start from its share of the input and of the held tokens.

    The engine logs both shares with three decimals. For a long chat two values can fit.
    Then the right one is the token where the engine started reading.
    """
    found = [n for n in range(1, min(size, held) + 1)
             if abs(n / size - similar[0]) < 0.00051 and abs(n / held - similar[1]) < 0.00051]
    if len(found) > 1:
        found = [n for n in found if n == start]
    if len(found) != 1:
        raise ValueError(f'{len(found)} values fit the logged similarity')
    return found[0]


def finish(request, held):
    """Work out the shared start and turn the lists into text."""
    similar, start, against = (request.pop(name) for name in ('similar', 'start', 'against'))
    # The engine logs no similarity when it is too small. Then nothing was shared, unless it
    # logs the shared start itself when it looks for a checkpoint.
    request['shared'] = shared_tokens(similar, request['input'], held, start) if similar else max(against, default=0)
    if any(n != request['shared'] for n in against):
        raise ValueError('The log gives two values for the shared start')
    if request.pop('forced') and not request['shared']:
        raise ValueError('The shared start is not known')
    if 'read' not in request or 'answer' not in request:
        raise ValueError('A request did not finish')
    request.setdefault('restored', '')
    for name in MANY:
        request[name] = ' '.join(map(str, request[name]))


def read_requests(log, stopped=False, reuse=True):
    """One dictionary per request, in log order. Only a stopped run may end in a request.

    Without reuse, the requests asked the engine to read everything again. It still logs a
    similarity then, but nothing was shared.
    """
    requests, before, similar, decoded = [], 0, None, None
    for line in log.splitlines():
        if match := re.search(r'n_before_user=(-?\d+)', line):
            before = max(0, int(match.group(1)))
        elif match := re.search(SIMILAR, line):
            similar = (float(match.group(1)), float(match.group(2))) if reuse else None
        elif match := re.search(r'task\.n_tokens = (\d+)', line):
            requests.append(dict(before=before, input=int(match.group(1)), similar=similar, start=None,
                                 against=[], forced=False, erased=[], dropped=[], saved=[]))
            before, similar, decoded = 0, None, None
        elif requests:
            request = requests[-1]
            if match := re.search(r'Checking checkpoint with .* against (\d+)', line):
                request['against'].append(int(match.group(1)))
            if request['start'] is None and (match := re.search(r'cached n_tokens = (\d+)', line)):
                request['start'] = int(match.group(1))
            if match := re.search(r'n_decoded =\s*(\d+)', line):
                decoded = int(match.group(1))
            request['forced'] |= 'forcing full prompt re-processing' in line
            for name, pattern in ONE.items():
                if match := re.search(pattern, line):
                    if name in request:
                        raise ValueError(f'A request has two values for {name}')
                    request[name] = int(match.group(1))
            for name, pattern in MANY.items():
                if match := re.search(pattern, line):
                    request[name].append(int(match.group(1)))
    if stopped and requests and 'answer' not in requests[-1] and decoded is not None:
        # The safety stop ended the run. The log does not say how many tokens were read.
        requests[-1].update(answer=decoded, read='')
    held = 0
    for request in requests:
        finish(request, held)
        held = request['input'] + request['answer'] - 1
    return requests


def main():
    root = Path(__file__).resolve().parents[3]
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--sessions', type=Path, help='Table of check_memory_formulas.py, default runs 002-084')
    args = parser.parse_args()
    if args.output.exists():
        raise ValueError('Output exists; choose a new output file')
    results = args.sessions or (
        root / 'experiments/processed-results/8gb-windows-laptop/native-memory-formula-check/sessions.csv')
    with open(results, encoding='utf-8', newline='') as stream:
        sessions = [s for s in csv.DictReader(stream) if s['checkpoints_match']]
    raw, rows = root / 'experiments/raw-results/8gb-windows-laptop', []
    for session in sessions:
        run, profile = int(session['run']), session['profile']
        [path] = raw.glob(f'NATIVE-*-{run:03d}/{profile}/stderr.log')
        log = path.read_text(encoding='utf-8-sig', errors='replace')
        enabled = re.search(r'context checkpoints enabled, max = (\d+), min spacing = 256', log)
        if not enabled and 'context checkpoints disabled' not in log:
            raise ValueError(f'Unknown checkpoint setting in run {run}')
        shared = dict(run=run, profile=profile, ubatch=session['ubatch'], flash=session['flash'],
                      limit=int(enabled.group(1)) if enabled else 0)
        summary = json.loads((path.parent / 'summary.json').read_text(encoding='utf-8-sig'))
        stopped = 'outcome' in summary and summary['outcome'] != 'completed'
        reuse = True
        if 'trimSucceeded' in summary:  # The runs that clear the working set send one request twice.
            reuse = json.loads((path.parent / 'request.json').read_text(encoding='utf-8-sig'))['cache_prompt']
        rows += [{**shared, **request} for request in read_requests(log, stopped, reuse)]
    with open(args.output, 'x', newline='', encoding='utf-8') as stream:
        writer = csv.DictWriter(stream, fieldnames=COLUMNS, lineterminator='\n')
        writer.writeheader()
        writer.writerows(rows)
    print(f'{len(sessions)} sessions, {len(rows)} requests')


if __name__ == '__main__':
    main()
