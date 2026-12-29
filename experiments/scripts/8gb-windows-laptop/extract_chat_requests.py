"""Save what the engine logged for every chat request in the saved native runs.

The file is used to test the chat forecast in the C# estimator library. Starts no
engine. Token counts only; no message text is read or saved.
"""
import argparse
import csv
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


def shared_tokens(similar, size, held):
    """Solve the shared start from its share of the input and of the held tokens.

    The engine logs both shares with three decimals. It logs neither when they are too
    small, and then nothing was shared in these runs.
    """
    if not similar:
        return 0
    found = [n for n in range(1, min(size, held) + 1)
             if abs(n / size - similar[0]) < 0.00051 and abs(n / held - similar[1]) < 0.00051]
    if len(found) != 1:
        raise ValueError(f'{len(found)} values fit the logged similarity')
    return found[0]


def read_requests(log):
    """One dictionary per request, in log order."""
    requests, before, similar = [], 0, None
    for line in log.splitlines():
        if match := re.search(r'n_before_user=(-?\d+)', line):
            before = max(0, int(match.group(1)))
        elif match := re.search(SIMILAR, line):
            similar = float(match.group(1)), float(match.group(2))
        elif match := re.search(r'task\.n_tokens = (\d+)', line):
            size = int(match.group(1))
            held = requests[-1]['input'] + requests[-1].get('answer', 0) - 1 if requests else 0
            requests.append(dict(before=before, input=size, shared=shared_tokens(similar, size, held),
                                 erased=[], dropped=[], saved=[]))
            before, similar = 0, None
        elif requests:
            # The engine logs the shared start again when it looks for a checkpoint.
            match = re.search(r'Checking checkpoint with .* against (\d+)', line)
            if match and int(match.group(1)) != requests[-1]['shared']:
                raise ValueError('The log gives two values for the shared start')
            if 'forcing full prompt re-processing' in line and not requests[-1]['shared']:
                raise ValueError('The shared start is not known')
            for name, pattern in ONE.items():
                if match := re.search(pattern, line):
                    if name in requests[-1]:
                        raise ValueError(f'A request has two values for {name}')
                    requests[-1][name] = int(match.group(1))
            for name, pattern in MANY.items():
                if match := re.search(pattern, line):
                    requests[-1][name].append(int(match.group(1)))
    for request in requests:
        if 'read' not in request or 'answer' not in request:
            raise ValueError('A request did not finish')
        request.setdefault('restored', '')
        for name in MANY:
            request[name] = ' '.join(map(str, request[name]))
    return requests


def main():
    root = Path(__file__).resolve().parents[3]
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    if args.output.exists():
        raise ValueError('Output exists; choose a new output file')
    results = root / 'experiments/processed-results/8gb-windows-laptop/native-memory-formula-check/sessions.csv'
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
        rows += [{**shared, **request} for request in read_requests(log)]
    with open(args.output, 'x', newline='', encoding='utf-8') as stream:
        writer = csv.DictWriter(stream, fieldnames=COLUMNS, lineterminator='\n')
        writer.writeheader()
        writer.writerows(rows)
    print(f'{len(sessions)} sessions, {len(rows)} requests')


if __name__ == '__main__':
    main()
