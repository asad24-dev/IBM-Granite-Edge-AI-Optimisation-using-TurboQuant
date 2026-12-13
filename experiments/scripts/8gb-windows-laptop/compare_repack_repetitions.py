"""Offline, standard-library analysis of the three predefined REPACK pairs."""
import argparse
import csv
import hashlib
import json
import math
import statistics
from pathlib import Path


def describe(values):
    if not values or any(not math.isfinite(v) for v in values):
        raise ValueError('Expected nonempty finite observations')
    return dict(n=len(values), mean=statistics.mean(values), minimum=min(values), maximum=max(values))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path)
    args = parser.parse_args()
    repo = Path(__file__).resolve().parents[3]
    out = args.output or repo / 'experiments/processed-results/8gb-windows-laptop/native-repack-repetitions'
    if out.exists():
        raise ValueError('Output exists; raw files are never overwritten')
    inputs = []

    def read(path):
        raw = path.read_bytes()
        inputs.append(dict(path=path.relative_to(repo).as_posix(), sha256=hashlib.sha256(raw).hexdigest().upper()))
        return json.loads(raw.decode('utf-8-sig'))

    schedule = read(repo / 'experiments/protocols/8gb-windows-laptop/native-repack-repetition-schedule.json')
    assert schedule['pilot_pooled'] is False
    assert [x['mode'] for x in schedule['sessions']] == ['off', 'on', 'on', 'off', 'off', 'on']
    rows, gates, boots = [], {}, set()
    common_signature = None
    original_count = 0
    for entry in schedule['sessions']:
        rid = entry['run_id']
        assert rid not in schedule['pilot_ids']
        root = repo / 'experiments/raw-results/8gb-windows-laptop' / rid
        for line in (root / 'SHA256SUMS.txt').read_text().splitlines():
            sha, name = line.split('  ', 1)
            assert hashlib.sha256((root / name).read_bytes()).hexdigest().upper() == sha
            original_count += 1
        s = read(root / 'Q3-4096/summary.json')
        guard = read(root / 'power-guard.json')
        assert s['outcome'] == 'completed' and s['repackMode'] == entry['mode']
        assert guard['released'] and guard['acLineStatus'] == 1 and not s['cleanupFailures']
        assert guard['scriptSha256'] == '0654D0AB9321C1916B78206D9947B19D8C210584EF58985E2DD787A50F2A4609'
        assert guard['lastBootUtc'] not in boots
        boots.add(guard['lastBootUtc'])
        assert all(s['predictionMatches'].values())
        assert s['repackCheck'] == ('expected-buffer-reported' if entry['mode'] == 'on' else 'no-buffer-reported')
        command = read(root / 'Q3-4096/command.json')['arguments']
        flag = command.pop()
        assert flag == ('--repack' if entry['mode'] == 'on' else '--no-repack')
        command[command.index('--port') + 1] = 'PORT'
        prompts = [read(root / 'Q3-4096' / name) for name in ('short-prompt-definition.json', 'long-prompt-definition.json')]
        signature = (command, prompts)
        if common_signature is None:
            common_signature = signature
        else:
            assert signature == common_signature
        pair = entry['pair_index']
        if pair in gates:
            assert gates[pair] == signature
        else:
            gates[pair] = signature
        sample_path = root / 'Q3-4096/samples.jsonl'
        raw = sample_path.read_bytes()
        inputs.append(dict(path=sample_path.relative_to(repo).as_posix(), sha256=hashlib.sha256(raw).hexdigest().upper()))
        samples = [json.loads(line) for line in raw.decode('utf-8-sig').splitlines()]
        long = s['longRequest']
        assert long['tokensEvaluated'] == long['countedInputTokens'] == 3274 and long['tokensPredicted'] >= 32
        rows.append(dict(run_id=rid, pair=pair, mode=entry['mode'],
                         after_load_private_mib=s['afterLoadPrivateBytes']/2**20,
                         after_long_private_mib=s['afterLongPrivateBytes']/2**20,
                         sampled_peak_private_mib=max(x.get('privateBytes', 0) for x in samples)/2**20,
                         sampled_peak_working_set_mib=max(x.get('workingSetBytes', 0) for x in samples)/2**20,
                         starting_available_mib=s['availableBeforeBytes']/2**20,
                         minimum_available_mib=s['minimumSampledAvailableBytes']/2**20,
                         long_prefill_seconds=long['timings']['prompt_ms']/1000,
                         long_generation_tokens_per_second=long['timings']['predicted_per_second'],
                         long_wall_seconds=long['requestWallSeconds'], long_output_tokens=long['tokensPredicted'],
                         health_ready_seconds=s['healthReadySeconds'], sample_count=len(samples),
                         maximum_sample_gap_seconds=max(b['elapsedSeconds']-a['elapsedSeconds'] for a, b in zip(samples, samples[1:])),
                         sampled_peak_runner_working_set_mib=max(x['observerWorkingSetBytes'] for x in samples)/2**20,
                         sampled_peak_runner_private_mib=max(x['observerPrivateBytes'] for x in samples)/2**20))
    metrics = list(rows[0])[3:]
    per_mode = {mode: {key: describe([r[key] for r in rows if r['mode'] == mode]) for key in metrics} for mode in ('on', 'off')}
    pairs = []
    for pair in (1, 2, 3):
        members = [r for r in rows if r['pair'] == pair]
        assert len(members) == 2 and {r['mode'] for r in members} == {'on', 'off'}
        on, off = next(r for r in members if r['mode'] == 'on'), next(r for r in members if r['mode'] == 'off')
        pairs.append(dict(pair=pair, off_minus_on={key: off[key]-on[key] for key in metrics}))
    deltas = {key: describe([p['off_minus_on'][key] for p in pairs]) for key in metrics}
    report = dict(scope='Three fresh pairs; pilot excluded; descriptive statistics only', original_hashes_verified=original_count,
                  rows=rows, per_mode=per_mode, pairs=pairs, paired_off_minus_on=deltas,
                  limitations='Order alternates but is not perfectly balanced. Cache/thermal/background conditions vary. Output lengths differ; wall time is not identical generated work. No full-app, quality or universal reliability claim.')
    out.mkdir(parents=True)
    (out/'comparison.json').write_text(json.dumps(report, indent=2, allow_nan=False)+'\n', encoding='utf-8', newline='\n')
    (out/'provenance.json').write_text(json.dumps(dict(generator_sha256=hashlib.sha256(Path(__file__).read_bytes()).hexdigest().upper(), inputs=inputs, hash_basis='original-bytes'), indent=2)+'\n', encoding='utf-8', newline='\n')
    with (out/'runs.csv').open('w', newline='', encoding='utf-8') as f:
        writer = csv.DictWriter(f, fieldnames=list(rows[0]), lineterminator='\n')
        writer.writeheader()
        writer.writerows(rows)
    lines = ['# Q3/4K REPACK repetitions', '', 'Three fresh pairs (022–027); pilot 020/021 excluded.', '',
             '| Metric | On mean | Off mean | Off minus on: mean [min, max] |', '| --- | ---: | ---: | --- |']
    for key in metrics:
        d = deltas[key]
        lines.append(f"| {key} | {per_mode['on'][key]['mean']:.3f} | {per_mode['off'][key]['mean']:.3f} | {d['mean']:.3f} [{d['minimum']:.3f}, {d['maximum']:.3f}] |")
    lines += ['', report['limitations'], '', 'MiB = bytes / 1,048,576. Primary memory metric: after-load private bytes; primary speed metric: long-input prefill. Peaks are sampled maxima. All pairs passed command/prompt identity and cleanup gates. Do not sum private bytes and working set.', '', 'See comparison.json for all per-run values, pair differences, and per-mode mean/min/max; provenance.json identifies original-byte analysis inputs.']
    (out/'README.md').write_text('\n'.join(lines)+'\n', encoding='utf-8', newline='\n')
    print(json.dumps(deltas, indent=2))


if __name__ == '__main__':
    main()
