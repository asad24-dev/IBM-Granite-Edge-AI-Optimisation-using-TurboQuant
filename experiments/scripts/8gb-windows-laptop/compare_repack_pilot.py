"""Recalculate the REPACK pilot pair offline from immutable originals."""
import argparse
import hashlib
import json
from pathlib import Path


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    if args.output.exists():
        raise ValueError('Output exists; choose a new output file')
    repo = Path(__file__).resolve().parents[3]
    inputs, rows, signatures = [], [], []
    original_count = 0
    def read(path):
        raw = path.read_bytes()
        inputs.append(dict(path=path.relative_to(repo).as_posix(), sha256=hashlib.sha256(raw).hexdigest().upper(), hash_basis='original-bytes'))
        return json.loads(raw.decode('utf-8-sig'))
    for mode, suffix in (('on', 'ON-020'), ('off', 'OFF-021')):
        rid = 'NATIVE-8GB-Q3-4K-REPACK-' + suffix
        root = repo / 'experiments/raw-results/8gb-windows-laptop' / rid
        for line in (root/'SHA256SUMS.txt').read_text().splitlines():
            sha, name = line.split('  ', 1)
            if hashlib.sha256((root/name).read_bytes()).hexdigest().upper() != sha:
                raise ValueError('Original checksum differs: ' + name)
            original_count += 1
        folder = root/'Q3-4096'
        s = read(folder/'summary.json')
        raw = (folder/'samples.jsonl').read_bytes()
        inputs.append(dict(path=(folder/'samples.jsonl').relative_to(repo).as_posix(), sha256=hashlib.sha256(raw).hexdigest().upper(), hash_basis='original-bytes'))
        samples = [json.loads(line) for line in raw.decode('utf-8-sig').splitlines()]
        command = read(folder/'command.json')['arguments']
        flag = command.pop()
        if flag != ('--repack' if mode == 'on' else '--no-repack') or s['outcome'] != 'completed' or s['cleanupFailures']:
            raise ValueError('Pilot mode/outcome/cleanup differs')
        command[command.index('--port')+1] = 'PORT'
        signatures.append((command, [read(folder/name) for name in ('short-prompt-definition.json','long-prompt-definition.json')]))
        long = s['longRequest']
        rows.append(dict(run_id=rid, mode=mode, starting_available_mib=s['availableBeforeBytes']/2**20,
            minimum_available_mib=s['minimumSampledAvailableBytes']/2**20,
            sampled_peak_working_set_mib=max(x.get('workingSetBytes',0) for x in samples)/2**20,
            sampled_peak_private_mib=max(x.get('privateBytes',0) for x in samples)/2**20,
            repack_reported_mib=s['allocations']['values']['repackMiB'], health_ready_seconds=s['healthReadySeconds'],
            short_wall_seconds=s['requestWallSeconds'], short_output_tokens=s['predictedTokens'],
            long_input_tokens=long['tokensEvaluated'], long_output_tokens=long['tokensPredicted'],
            long_wall_seconds=long['requestWallSeconds'], long_prefill_seconds=long['timings']['prompt_ms']/1000,
            long_generation_tokens_per_second=long['timings']['predicted_per_second']))
    if signatures[0] != signatures[1]:
        raise ValueError('Commands or prompts differ beyond REPACK flag and port')
    deltas = {key: rows[1][key]-rows[0][key] for key in rows[0] if key not in ('run_id','mode','repack_reported_mib')}
    report = dict(scope='One on/off pilot pair; no repeated effect estimate',
        gates=dict(only_repack_flag_and_port_differ=True, identical_prompt_definitions=True, raw_original_hashes_verified=original_count),
        rows=rows, off_minus_on=deltas,
        method='Peaks are maximum sampled server values, not OS lifetime peaks. Timing deltas are single observations. Output counts differ; do not equate wall-time differences with fixed-work speedup. Missing REPACK remains null.', inputs=inputs)
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(report,indent=2,allow_nan=False)+'\n',encoding='utf-8')


if __name__ == '__main__':
    main()
