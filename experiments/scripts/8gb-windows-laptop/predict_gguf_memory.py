"""Calculate engine memory from GGUF headers. Reads no tensor data and runs no model.

The rules apply to the pinned CPU engine (AtomicBot 519f0c594a8e) on an AVX2
processor without AVX-512. Values are predictions, not measurements.
"""
import argparse
import hashlib
import json
import math
import struct
from pathlib import Path

MIB = 1024 ** 2
SCALARS = {0: 'B', 1: 'b', 2: 'H', 3: 'h', 4: 'I', 5: 'i', 6: 'f', 7: '?', 10: 'Q', 11: 'q', 12: 'd'}
# Type id: name, weights per block, bytes per block.
TENSOR_TYPES = {
    0: ('F32', 1, 4), 1: ('F16', 1, 2), 2: ('Q4_0', 32, 18), 3: ('Q4_1', 32, 20),
    8: ('Q8_0', 32, 34), 10: ('Q2_K', 256, 84), 11: ('Q3_K', 256, 110),
    12: ('Q4_K', 256, 144), 13: ('Q5_K', 256, 176), 14: ('Q6_K', 256, 210),
}
MAX_ITEMS = 1_000_000
MAX_STRING = 16 * MIB

# Read from the logs or fitted to them, not derived from source.
COMPUTE_BASE_MIB = {2048: 4.5, 1536: 3.5, 768: 1.75}  # by embedding length, batch 128
FIXED_PRIVATE_MIB = 43.4  # H-Micro and H-1B runs 002-027
FIXED_RESIDENT_MIB = 56.0  # 52.5 to 59.3 seen in runs 002-074


def read_header(path):
    """Return metadata, tensor descriptors and the SHA-256 of the header bytes."""
    with open(path, 'rb') as stream:
        def take(size):
            raw = stream.read(size)
            if len(raw) != size:
                raise ValueError('Truncated header')
            return raw

        def scalar(code):
            return struct.unpack('<' + code, take(struct.calcsize('<' + code)))[0]

        def text():
            size = scalar('Q')
            if size > MAX_STRING:
                raise ValueError('Invalid string size')
            return take(size).decode('utf-8', 'replace')

        def value(kind):
            if kind == 8:
                return text()
            if kind == 9:
                item, count = scalar('I'), scalar('Q')
                if count > MAX_ITEMS:
                    raise ValueError('Invalid array size')
                return [value(item) for _ in range(count)]
            if kind not in SCALARS:
                raise ValueError('Unknown metadata type')
            return scalar(SCALARS[kind])

        if take(4) != b'GGUF' or scalar('I') != 3:
            raise ValueError('Expected GGUF v3')
        tensor_count, metadata_count = scalar('Q'), scalar('Q')
        if max(tensor_count, metadata_count) > MAX_ITEMS:
            raise ValueError('Invalid header counts')
        metadata = {}
        for _ in range(metadata_count):
            key = text()
            metadata[key] = value(scalar('I'))
        tensors = []
        for _ in range(tensor_count):
            name = text()
            rank = scalar('I')
            if not 1 <= rank <= 4:
                raise ValueError('Invalid tensor rank')
            dims = [scalar('Q') for _ in range(rank)]
            kind = scalar('I')
            offset = scalar('Q')
            if kind not in TENSOR_TYPES:
                raise ValueError(f'Unsupported tensor type {kind}')
            type_name, block, size = TENSOR_TYPES[kind]
            if dims[0] % block:
                raise ValueError('Invalid quant row size')
            tensors.append((name, dims, type_name, math.prod(dims) // block * size, offset))
        end = stream.tell()
        stream.seek(0)
        digest = hashlib.sha256(stream.read(end)).hexdigest().upper()
    return metadata, tensors, digest


def is_repacked(name, dims, type_name):
    """AVX2 rule: see native-repack-tensor-audit. Q4_0 is from source and untested."""
    return (type_name in ('Q4_K', 'Q4_0') and len(dims) in (2, 3)
            and dims[1] % 8 == 0 and name != 'token_embd.weight')


def mapped_span(tensors):
    """The engine maps the file from the first to the last tensor it reads there."""
    return max(t[4] + t[3] for t in tensors) - min(t[4] for t in tensors)


def model_facts(metadata, tensors):
    """Keep only the header values that the calculation needs."""
    prefix = metadata['general.architecture']
    if prefix != 'granitehybrid':
        raise ValueError(f'Architecture {prefix} has not been checked')

    def get(key):
        return metadata[f'{prefix}.{key}']

    heads, embedding = get('attention.head_count'), get('embedding_length')
    heads = max(heads) if isinstance(heads, list) else heads
    kv_heads = get('attention.head_count_kv')
    if not isinstance(kv_heads, list):
        kv_heads = [kv_heads] * get('block_count')
    attention = [n for n in kv_heads if n]
    return dict(
        embedding=embedding, heads=heads, head_dimension=embedding // heads,
        attention_layers=len(attention), kv_heads=max(attention),
        recurrent_layers=len(kv_heads) - len(attention),
        state_size=get('ssm.state_size'), conv_width=get('ssm.conv_kernel'),
        inner=metadata.get(f'{prefix}.ssm.inner_size', 2 * embedding),
        groups=metadata.get(f'{prefix}.ssm.group_count', 1),
        vocabulary=len(metadata['tokenizer.ggml.tokens']), tensor_count=len(tensors),
        weight_bytes=sum(t[3] for t in tensors),
        repack_bytes=sum(t[3] for t in tensors if is_repacked(*t[:3])),
        mapped_bytes=mapped_span(tensors),
        mapped_bytes_with_repack=mapped_span([t for t in tensors if not is_repacked(*t[:3])]))


def calculate(facts, context=4096, ubatch=128, repack=True):
    """Memory after loading in MiB: F16 cache, flash attention off, one slot."""
    f = facts
    weights = f['weight_bytes'] / MIB
    copy = f['repack_bytes'] / MIB if repack else 0.0
    kv = 2 * f['attention_layers'] * f['kv_heads'] * f['head_dimension'] * context * 2 / MIB
    recurrent = f['recurrent_layers'] * 4 * (
        f['state_size'] * f['inner']
        + (f['conv_width'] - 1) * (f['inner'] + 2 * f['groups'] * f['state_size'])) / MIB
    compute = (4 * context * ubatch * (f['heads'] + 1) / MIB
               + COMPUTE_BASE_MIB[f['embedding']] * ubatch / 128)
    output = f['vocabulary'] * 4 / MIB
    # ggml_backend_sched_new: 60 tensor records of 336 bytes and 61 entries in
    # each of four integer arrays for every node allowed in the graph.
    nodes = max(1024, 8 * f['tensor_count'])
    scheduler = nodes * (60 * 336 + 61 * 4 * 4) / MIB
    private = copy + kv + recurrent + compute + output + scheduler + FIXED_PRIVATE_MIB
    return dict(
        weights=weights, mapped=f['mapped_bytes_with_repack' if repack else 'mapped_bytes'] / MIB,
        repack=copy, attention_cache=kv, recurrent_state=recurrent,
        compute=compute, output=output, scheduler=scheduler,
        private_after_load=private,
        working_set_after_load=weights + copy + kv + recurrent + FIXED_RESIDENT_MIB,
        file_pages_still_read=weights - copy)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--candidates', type=Path, required=True)
    parser.add_argument('--models', type=Path, required=True,
                        help='folder with the GGUF files, or copies cut after the header')
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    if args.output.exists():
        raise ValueError('Output exists; choose a new output file')
    register = json.loads(args.candidates.read_text(encoding='utf-8'))
    results = []
    for entry in register['models']:
        metadata, tensors, digest = read_header(args.models / entry['filename'])
        facts = model_facts(metadata, tensors)
        results.append(dict(
            filename=entry['filename'], sha256=entry['sha256'], header_sha256=digest, facts=facts,
            predictions=[dict(repack=mode, context=4096, ubatch=128,
                              mib={k: round(v, 2) for k, v in calculate(facts, repack=mode).items()})
                         for mode in (True, False)]))
    report = dict(status='predictions-not-measurements', purpose=register['purpose'],
                  engine_commit='519f0c594a8e31467d2e2f2cf17054c9e7e11536',
                  generator_sha256=hashlib.sha256(
                      Path(__file__).read_bytes().replace(b'\r\n', b'\n')).hexdigest().upper(),
                  models=results)
    args.output.write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8', newline='\n')
    for item in results:
        for row in item['predictions']:
            mib = row['mib']
            print(f"{item['filename']:36} repack={'on ' if row['repack'] else 'off'} "
                  f"private={mib['private_after_load']:8.1f} working set={mib['working_set_after_load']:8.1f}")


if __name__ == '__main__':
    main()
