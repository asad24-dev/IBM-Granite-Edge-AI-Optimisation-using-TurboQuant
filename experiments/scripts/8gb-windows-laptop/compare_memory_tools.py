"""Compare memory estimates from six methods with the saved native runs at 4K.

Starts no engine. The estimates for gguf-parser and the engine's --fit option
come from capture_memory_tools.py. The other formulas are repeated here from the
source versions listed in SOURCES.
"""
import argparse
import csv
import itertools
import json
import statistics
from pathlib import Path

import predict_gguf_memory as memory

MIB = 1024 ** 2
CONTEXT = 4096
SOURCES = {
    'llmfit': 'AlexsJones/llmfit 52006df04b82, llmfit-core/src/models.rs and data/hf_models.json',
    'ramp': 'shivapreetham/resource-aware-model-proxy 19620756dc32, src/ramp/autoconfig.py',
    'app': 'EstimatorPolicy.ProvisionalV1 and the GGUF estimators in this repository',
}
METHODS = ('calculator', 'gguf_parser', 'engine_fit', 'llmfit', 'ramp', 'app')

# llmfit bytes per weight. Types that are not listed use its default.
LLMFIT_BYTES = {'Q8_0': 1.05, 'Q6_K': 0.80, 'Q5_K_M': 0.68, 'Q4_K_M': 0.58,
                'Q4_0': 0.58, 'Q3_K_M': 0.48, 'Q2_K': 0.37}
LLMFIT_DEFAULT_BYTES = 0.58
# The app knows the cache heads only for the H-Micro files in its catalogue.
APP_FILES = {f'granite-4.0-h-micro-{q}.gguf' for q in ('Q2_K', 'Q3_K_M', 'Q4_K_M', 'Q5_K_M', 'Q8_0')}
PROFILES = {
    'Q2-4096': 'granite-4.0-h-micro-Q2_K.gguf', 'Q3-4096': 'granite-4.0-h-micro-Q3_K_M.gguf',
    'H1B-4096': 'granite-4.0-h-1b-Q4_K_M.gguf', 'H1B-Q5-4096': 'granite-4.0-h-1b-Q5_K_M.gguf',
    'H350M-4096': 'granite-4.0-h-350m-Q4_K_M.gguf',
}
NO_COPY = ('Q2-4096', 'H1B-Q5-4096')  # files without Q4 weights to repack


def cache_mib(facts, layers):
    """F16 attention cache for the given number of layers."""
    return 2 * layers * facts['kv_heads'] * facts['head_dimension'] * CONTEXT * 2 / MIB


def llmfit(facts, parameters, quantisation):
    """The catalogue does not say which Granite layers use attention, so all are counted."""
    layers = facts['attention_layers'] + facts['recurrent_layers']
    weights = parameters * LLMFIT_BYTES.get(quantisation, LLMFIT_DEFAULT_BYTES) / MIB
    return weights + cache_mib(facts, layers) + 512


def ramp(file_bytes):
    return file_bytes / MIB * 1.2 + 300


def app(filename, file_bytes, facts):
    """Version 1 without the 512 MiB for the app window, which these runs did not open."""
    if filename not in APP_FILES:
        return None
    layers = facts['attention_layers'] + facts['recurrent_layers']
    compute = max(128, 32 * 1024 * CONTEXT / MIB)
    return file_bytes * 1.03 / MIB + cache_mib(facts, layers) + compute + 64


def measured_runs(path):
    """Median values after loading, with today's app settings."""
    found = {}
    with open(path, newline='', encoding='utf-8') as stream:
        for row in csv.DictReader(stream):
            repacked = row['repack'] == 'True'
            if (row['profile'] in PROFILES and repacked != (row['profile'] in NO_COPY)
                    and row['ubatch'] == '128' and row['flash'] == 'False'):
                found.setdefault(PROFILES[row['profile']], []).append(
                    (float(row['working_set_measured']), float(row['private_measured'])))
    return {name: dict(sessions=len(runs), memory=statistics.median(r[0] for r in runs),
                       private=statistics.median(r[1] for r in runs)) for name, runs in found.items()}


def compare(register, facts, tools, runs):
    rows = []
    for entry in register:
        name = entry['filename']
        model, tool = facts[name], tools[name]['128/off']
        ours = memory.calculate(model, CONTEXT, 128, True)
        run = runs.get(name, dict(sessions=0, memory=None, private=None))
        rows.append(dict(
            file=name, sessions=run['sessions'], measured=run['memory'],
            calculator=ours['working_set_after_load'], gguf_parser=tool['gguf_parser']['unmapped_mib'],
            engine_fit=tool['fit']['counted_mib'], llmfit=llmfit(model, entry['parameters'], entry['quantisation']),
            ramp=ramp(entry['bytes']), app=app(name, entry['bytes'], model),
            private_measured=run['private'], private_calculator=ours['private_after_load'],
            private_gguf_parser=tool['gguf_parser']['mapped_mib']))
    return rows


def summarise(rows, method):
    """Errors against the runs, and pairs of files put in the wrong order."""
    known = [(r[method], r['measured']) for r in rows if r['measured'] is not None and r[method] is not None]
    errors = [estimate - real for estimate, real in known]
    pairs = list(itertools.combinations(known, 2))
    return dict(files=len(known), lowest=round(min(errors), 1), highest=round(max(errors), 1),
                pairs=len(pairs), wrong_order=sum((a[0] - b[0]) * (a[1] - b[1]) < 0 for a, b in pairs))


def build_summary(rows):
    return dict(unit='MiB, estimate minus measured', context=CONTEXT, sources=SOURCES,
                methods={method: summarise(rows, method) for method in METHODS})


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--register', type=Path, required=True)
    parser.add_argument('--facts', type=Path, required=True)
    parser.add_argument('--tools', type=Path, required=True)
    parser.add_argument('--sessions', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    if (args.output / 'comparison.csv').exists():
        raise ValueError('Comparison exists; choose a new directory')
    args.output.mkdir(parents=True, exist_ok=True)

    def models(path):
        return json.loads(path.read_text(encoding='utf-8'))['models']

    rows = compare(models(args.register), {m['filename']: m['facts'] for m in models(args.facts)},
                   {m['filename']: m['settings'] for m in models(args.tools)}, measured_runs(args.sessions))
    with open(args.output / 'comparison.csv', 'w', newline='', encoding='utf-8') as stream:
        writer = csv.DictWriter(stream, fieldnames=list(rows[0]), lineterminator='\n')
        writer.writeheader()
        writer.writerows({k: round(v, 1) if isinstance(v, float) else v for k, v in r.items()} for r in rows)
    (args.output / 'summary.json').write_text(json.dumps(build_summary(rows), indent=2) + '\n', encoding='utf-8', newline='\n')


if __name__ == '__main__':
    main()
