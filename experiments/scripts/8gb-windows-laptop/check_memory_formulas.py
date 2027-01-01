"""Compare predict_gguf_memory.py with the saved native runs. Starts no engine.

Checkpoint replay takes the token counts and invalidations from each log. It
tests the save rule, not a forecast made before the chat.
"""
import argparse
import csv
import hashlib
import itertools
import json
import math
import re
import statistics
from pathlib import Path

import predict_gguf_memory as memory

MIB = 1024 ** 2
LAST_FITTED_RUN = 27  # the fixed private constant came from H-Micro and H-1B runs up to here
BUFFERS = {
    'mapped': r'CPU(?:_Mapped)? model buffer size =\s*([\d.]+)',
    'repack': r'CPU_REPACK model buffer size =\s*([\d.]+)',
    'attention_cache': r'CPU KV buffer size =\s*([\d.]+)',
    'recurrent_state': r'CPU RS buffer size =\s*([\d.]+)',
    'compute': r'CPU compute buffer size =\s*([\d.]+)',
}
MODEL_FILES = {
    'Q2': 'granite-4.0-h-micro-Q2_K.gguf', 'Q3': 'granite-4.0-h-micro-Q3_K_M.gguf',
    'H1B': 'granite-4.0-h-1b-Q4_K_M.gguf', 'H1B-Q5': 'granite-4.0-h-1b-Q5_K_M.gguf',
    'H350M': 'granite-4.0-h-350m-Q4_K_M.gguf',
}


def number(pattern, text, kind=float):
    match = re.search(pattern, text)
    return kind(match.group(1)) if match else None


def replay_checkpoints(log, batch, ubatch, minimum_step=256):
    """Return (saved positions in the log, positions given by the save rule).

    The engine stops 4 + ubatch and 4 tokens before the end of the input, but
    never more than one batch before it.
    """
    limit = number(r'context checkpoints enabled, max = (\d+)', log, int) or 0
    saved = [int(n) for n in re.findall(r'created context checkpoint.*?n_tokens = (\d+)', log)]
    events = re.findall(r'n_before_user=(-?\d+)|task\.n_tokens = (\d+)'
                        r'|erased invalidated context checkpoint.*?n_tokens = (\d+)', log)
    if not any(tokens for _, tokens, _ in events):
        return None
    live, expected, before = [], [], 0
    for index, (before_user, tokens, _) in enumerate(events):
        if before_user:
            before = max(0, int(before_user))
        elif tokens:
            tokens = int(tokens)
            # The engine logs the request, erases old checkpoints, then saves new ones.
            erased = {int(e[2]) for e in itertools.takewhile(lambda e: e[2], events[index + 1:])}
            live = [n for n in live if n not in erased]
            wanted = {before} if 0 < before < tokens else set()
            wanted |= {tokens - gap for gap in (min(batch, 4 + ubatch), 4)
                       if tokens - gap > before}
            for position in sorted(wanted):
                if limit and (not live or position > live[-1] + minimum_step):
                    live.append(position)
                    expected.append(position)
                    live = live[-limit:]
            before = 0
    return saved, expected


def growth_after_load(log, facts, context, ubatch, checkpoint_mib, flash=False):
    """Highest checkpoint memory plus the attention work buffer, in log order.

    The attention work buffer is only counted with flash attention off.
    """
    kept = read = 0
    highest = 0.0
    for line in log.splitlines():
        if 'created context checkpoint' in line:
            kept = int(re.search(r'created context checkpoint (\d+) of', line).group(1))
        elif 'erased invalidated' in line or 'erasing old' in line:
            kept -= 1
        timing = re.search(r'prompt eval time =.*?/\s*(\d+) tokens', line)
        if timing:
            read = int(timing.group(1))
        work = 0.0
        stop = re.search(r'stop processing: n_tokens = (\d+)', line)
        if stop and not flash:
            cells = math.ceil(min(int(stop.group(1)), context) / 256) * 256
            work = 2 * facts['heads'] * min(ubatch, read) * cells / MIB
        highest = max(highest, kept * checkpoint_mib + work)
    return highest


def check_session(folder, facts, inputs):
    def load(name):
        path = folder / name
        inputs.append(path)
        return path.read_text(encoding='utf-8-sig', errors='replace')

    log = load('stderr.log')
    context = number(r'n_ctx\s+= (\d+)', log, int)
    batch = number(r'n_batch\s+= (\d+)', log, int)
    ubatch = number(r'n_ubatch\s+= (\d+)', log, int)
    flash = re.search(r'flash_attn\s+= (\w+)', log)
    summary = json.loads(load('summary.json')) if (folder / 'summary.json').exists() else {}
    # The runs that clear the working set (085-108) save one record per moment.
    moment = summary.get('checkpoints', {}).get('afterLoad', {})
    loaded = summary.get('afterLoadPrivateBytes') or moment.get('privateBytes')
    working_set = summary.get('afterLoadWorkingSetBytes') or moment.get('workingSetBytes')
    if not context or not batch or not ubatch or not loaded:
        return None
    if not flash or flash.group(1) not in ('enabled', 'disabled'):
        raise ValueError(f'Unknown flash attention setting in {folder}')
    flash = flash.group(1) == 'enabled'
    profile = re.sub(r'-\d+$', '', folder.name)
    model = facts[MODEL_FILES[profile]]
    reported = {name: number(pattern, log) for name, pattern in BUFFERS.items()}
    expected = memory.calculate(model, context, ubatch, reported['repack'] is not None)
    if flash:
        # The compute rule covers flash attention off, so use the logged size here.
        expected['private_after_load'] += reported['compute'] - expected['compute']
        expected['compute'] = reported['compute']
    mmap = 'mmap = false' not in log
    if not mmap:
        # Every weight is in private memory once: copied, or read as it is in the file.
        # There is no RAM rule for this setting.
        expected['mapped'] = expected['weights'] - expected['repack']
        expected['private_after_load'] += expected['mapped']
        expected['working_set_after_load'] = None
    run = int(re.search(r'-(\d{3})$', folder.parent.name).group(1))
    row = dict(
        run=run, profile=folder.name, repack=reported['repack'] is not None,
        ubatch=ubatch, flash=flash,
        used_in_fit=run <= LAST_FITTED_RUN and profile != 'H350M',
        largest_buffer_error=max(abs(expected[k] - v) for k, v in reported.items() if v is not None),
        private_measured=loaded / MIB, private_calculated=expected['private_after_load'],
        working_set_measured=working_set / MIB,
        working_set_calculated=expected['working_set_after_load'],
        growth_measured=None, growth_calculated=None, checkpoints=None, checkpoints_match=None,
        mmap=mmap)
    samples = [json.loads(line) for line in load('samples.jsonl').splitlines() if line.strip()]
    private = [s['privateBytes'] / MIB for s in samples if s.get('privateBytes')]
    if len(private) >= 4:
        row['growth_measured'] = max(private) - row['private_measured']
        row['growth_calculated'] = growth_after_load(
            log, model, context, ubatch, expected['recurrent_state'], flash)
    replay = replay_checkpoints(log, batch, ubatch)
    if replay:
        row['checkpoints'] = ' '.join(map(str, replay[0]))
        row['checkpoints_match'] = replay[0] == replay[1]
    return row


def spread(rows, name):
    values = [r[f'{name}_calculated'] - r[f'{name}_measured']
              for r in rows if None not in (r[f'{name}_calculated'], r[f'{name}_measured'])]
    if not values:
        return dict(sessions=0)
    return dict(sessions=len(values), lowest=round(min(values), 2),
                median=round(statistics.median(values), 2), highest=round(max(values), 2))


def main():
    root = Path(__file__).resolve().parents[3]
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--facts', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--from-run', type=int, default=1, help='First run ID to include')
    parser.add_argument('--through-run', type=int, help='Last run ID to include in a historical comparison')
    args = parser.parse_args()
    if args.output.exists():
        raise ValueError('Output exists; choose a new directory')
    facts = {m['filename']: m['facts'] for m in json.loads(args.facts.read_text(encoding='utf-8'))['models']}
    raw, inputs, rows, skipped = root / 'experiments/raw-results/8gb-windows-laptop', [], [], []
    for log in sorted(raw.glob('NATIVE-*/*/stderr.log')):
        run = int(log.parent.parent.name.rsplit('-', 1)[-1])
        if run < args.from_run or (args.through_run is not None and run > args.through_run):
            continue
        row = check_session(log.parent, facts, inputs)
        if row:
            rows.append(row)
        else:
            skipped.append(log.parent.relative_to(raw).as_posix())
    rows.sort(key=lambda r: (r['run'], r['profile']))
    if all(r['mmap'] for r in rows):
        for row in rows:  # Keeps the columns of the first table, where every file was mapped.
            del row['mmap']
    replayed = [r for r in rows if r['checkpoints_match'] is not None]
    summary = dict(
        unit='MiB, calculated minus measured', sessions=len(rows), sessions_skipped=skipped,
        largest_buffer_error=round(max(r['largest_buffer_error'] for r in rows), 4),
        private_after_load=dict(
            used_in_fit=spread([r for r in rows if r['used_in_fit']], 'private'),
            not_used_in_fit=spread([r for r in rows if not r['used_in_fit']], 'private')),
        working_set_after_load=spread(rows, 'working_set'), growth=spread(rows, 'growth'),
        checkpoint_positions=dict(sessions=len(replayed),
                                  identical=sum(r['checkpoints_match'] for r in replayed)))
    args.output.mkdir(parents=True)
    with open(args.output / 'sessions.csv', 'w', newline='', encoding='utf-8') as stream:
        writer = csv.DictWriter(stream, fieldnames=list(rows[0]), lineterminator='\n')
        writer.writeheader()
        writer.writerows({k: round(v, 3) if isinstance(v, float) else v for k, v in r.items()} for r in rows)

    def digest(path, text=False):
        data = path.read_bytes()
        return hashlib.sha256(data.replace(b'\r\n', b'\n') if text else data).hexdigest().upper()

    provenance = dict(
        text_hash_basis='scripts and model facts are hashed with LF line endings; raw files as stored',
        generator_sha256=digest(Path(__file__), True),
        calculator_sha256=digest(Path(memory.__file__), True), model_facts_sha256=digest(args.facts, True),
        inputs=[dict(path=p.relative_to(root).as_posix(), sha256=digest(p)) for p in inputs])
    for name, value in (('summary.json', summary), ('provenance.json', provenance)):
        (args.output / name).write_text(json.dumps(value, indent=2) + '\n', encoding='utf-8', newline='\n')
    print(json.dumps(summary, indent=2))


if __name__ == '__main__':
    main()
