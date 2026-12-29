"""Save what gguf-parser and the engine's --fit option estimate from GGUF headers.

Each model is replaced by its header and an empty tail of the original length.
Both tools read the sizes they need, but there are no weights to load. The
engine is stopped as soon as it prints its projection.
"""
import argparse
import hashlib
import json
import re
import subprocess
import tempfile
import threading
from pathlib import Path

HEADER_BYTES = 4_000_000
COMMON = ['--ctx-size', '4096', '--batch-size', '128', '--cache-type-k', 'f16',
          '--cache-type-v', 'f16', '--parallel', '1', '--gpu-layers', '0']
SETTINGS = {'128/off': (128, False), '64/on': (64, True)}
FIT_LINES = {
    'counted_mib': r'projected to use (\d+) MiB of host memory',
    'compute_mib': r'CPU compute buffer size =\s*([\d.]+) MiB',
    'left_out_mib': r'- CPU_REPACK\s*\|\s*(\d+) =',
}


def make_stub(header, size, target):
    """Write the header, then extend the file without storing the missing weights."""
    with open(header, 'rb') as stream:
        start = stream.read(HEADER_BYTES)
    target.touch()
    subprocess.run(['fsutil', 'sparse', 'setflag', str(target)], check=True, capture_output=True)
    target.write_bytes(start)
    subprocess.run(['fsutil', 'file', 'seteof', str(target), str(size)], check=True, capture_output=True)


def read_fit(log):
    """Take the projection from an engine log. A missing line stays None."""
    found = {name: re.search(pattern, log) for name, pattern in FIT_LINES.items()}
    return {name: float(match.group(1)) if match else None for name, match in found.items()}


def run_fit(engine, model, ubatch, flash):
    command = [str(engine), '--model', str(model), *COMMON, '--ubatch-size', str(ubatch),
               '--flash-attn', 'on' if flash else 'off', '--threads', '8', '--cache-ram', '0',
               '--host', '127.0.0.1', '--port', '49877', '--no-ui', '--offline',
               '--fit', 'on', '--log-verbosity', '5', '--log-colors', 'off']
    process = subprocess.Popen(command, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE,
                               text=True, encoding='utf-8', errors='replace')
    limit = threading.Timer(30, process.kill)
    limit.start()
    lines = []
    try:
        for line in process.stderr:
            lines.append(line)
            if 'projected to use' in line:
                break
    finally:
        process.kill()
        process.wait()
        process.stderr.close()
        limit.cancel()
    result = read_fit(''.join(lines))
    if result['counted_mib'] is None:
        raise RuntimeError(f'No projection for {model.name}')
    return result


def run_parser(parser, model, ubatch, flash):
    """RAM without the tool's fixed 150 MiB allowance, with and without file mapping."""
    result = {}
    for name, extra in (('mapped_mib', []), ('unmapped_mib', ['--no-mmap'])):
        command = [str(parser), '--path', str(model), *COMMON, '--ubatch-size', str(ubatch),
                   '--platform-footprint', '0,0', '--estimate', '--json', *extra]
        if flash:
            command.append('--flash-attention')
        output = subprocess.run(command, check=True, capture_output=True, text=True, timeout=30).stdout
        ram = json.loads(output)['estimate']['items'][0]['ram']['nonuma']
        result[name] = round(ram / 1024 ** 2, 2)
    return result


def build_commit(program):
    """Read the commit that Go stores in a program built from a clean checkout."""
    commit = re.search(rb'vcs\.revision=([0-9a-f]{40})', program)
    if not commit or b'vcs.modified=false' not in program:
        raise ValueError('Build gguf-parser from a clean Git checkout')
    return commit.group(1).decode()


def main():
    arguments = argparse.ArgumentParser(description=__doc__)
    arguments.add_argument('--register', type=Path, required=True)
    arguments.add_argument('--headers', type=Path, required=True, help='folder with the GGUF headers')
    arguments.add_argument('--engine', type=Path, required=True, help='pinned llama-server')
    arguments.add_argument('--parser', type=Path, required=True, help='gguf-parser program')
    arguments.add_argument('--output', type=Path, required=True)
    args = arguments.parse_args()
    if args.output.exists():
        raise ValueError('Output exists; choose a new output file')
    models = []
    with tempfile.TemporaryDirectory() as folder:
        for entry in json.loads(args.register.read_text(encoding='utf-8'))['models']:
            stub = Path(folder) / entry['filename']
            make_stub(args.headers / entry['filename'], entry['bytes'], stub)
            models.append(dict(filename=entry['filename'], settings={
                name: dict(fit=run_fit(args.engine.resolve(), stub, *setting),
                           gguf_parser=run_parser(args.parser.resolve(), stub, *setting))
                for name, setting in SETTINGS.items()}))
            stub.unlink()
    report = dict(
        status='estimates-not-measurements',
        engine_sha256=hashlib.sha256(args.engine.read_bytes()).hexdigest().upper(),
        gguf_parser_commit=build_commit(args.parser.read_bytes()), models=models)
    args.output.write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8', newline='\n')


if __name__ == '__main__':
    main()
