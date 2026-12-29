"""Save the compute buffer size that the engine works out for several settings.

The engine's --fit option reports the size from the GGUF header alone. No
weights are stored or loaded, and the engine is stopped before it loads a model.
Windows only (fsutil).
"""
import argparse
import itertools
import json
import tempfile
from pathlib import Path

import capture_memory_tools as tools

MODELS = ('granite-4.0-h-micro-Q3_K_M.gguf', 'granite-4.0-h-1b-Q4_K_M.gguf',
          'granite-4.0-h-350m-Q4_K_M.gguf')
CONTEXTS = (2048, 4096, 8192)
MICRO_BATCHES = (64, 128)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--register', type=Path, required=True)
    parser.add_argument('--headers', type=Path, required=True, help='folder with the GGUF headers')
    parser.add_argument('--engine', type=Path, required=True, help='pinned llama-server')
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    if args.output.exists():
        raise ValueError('Output exists; choose a new output file')
    if not args.output.parent.is_dir():
        raise ValueError('Output folder does not exist')
    sizes = {m['filename']: m['bytes'] for m in json.loads(args.register.read_text(encoding='utf-8'))['models']}
    rows = []
    with tempfile.TemporaryDirectory() as folder:
        for name in MODELS:
            stub = Path(folder) / name
            tools.make_stub(args.headers / name, sizes[name], stub)
            for flash, context, ubatch in itertools.product((False, True), CONTEXTS, MICRO_BATCHES):
                size = tools.run_fit(args.engine.resolve(), stub, ubatch, flash, context)['compute_mib']
                if size is None:
                    raise ValueError(f'No compute size for {name}')
                rows.append(dict(filename=name, context=context, ubatch=ubatch, flash=flash, compute_mib=size))
            stub.unlink()
    report = dict(
        status='engine-estimates-not-measurements', batch=128,
        engine_files={p.name: tools.digest(p) for p in [args.engine, *sorted(args.engine.parent.glob('*.dll'))]},
        sizes=rows)
    args.output.write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8', newline='\n')


if __name__ == '__main__':
    main()
