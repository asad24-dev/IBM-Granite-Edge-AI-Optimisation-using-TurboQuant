# Native allocation pilot 002 — successful startup logging

On 6 December 2026, the versioned diagnostic tool started the verified Q2_K
CPU runtime at 2,048 tokens with trace verbosity 4. The server reached health
readiness, all four automatic allocation fields matched the native log, and
the owned server was cleaned up. No user requests were sent; normal internal
warmup remained enabled. This used existing build 1.0.5.2.

## Native-reported buffer allocations

| Buffer | Size, MiB | Detail |
| --- | ---: | --- |
| Memory-mapped model tensors | 1,166.03 | Tensor buffer, not the entire resident footprint |
| Attention KV | 16.00 | K: 8.00; V: 8.00; 2,048 cells and four layers |
| Recurrent state | 73.79 | R: 1.79; S: 72.00 |
| Compute | 37.50 | Inference working space |
| Output | 0.38 | Additional native output buffer |

The script automatically extracts the first four rows. The output buffer and
subdivisions are read from the unchanged raw log and recorded in the manifest.
The rounded sum is 1,293.70 MiB; it is not a physical-RAM requirement.

The log also reports a token-to-piece cache of `0.6152 MB` and 96 special-token
cache entries. These do not enumerate all tokenizer or metadata memory.
Effective batch and microbatch are both 128; flash attention is disabled.
The V-cache padding warning remains present alongside the 16 MiB KV allocation.
Checkpoints are enabled with a maximum of 32 and minimum spacing of 256;
this does not show that 32 were allocated or exercise copies made during
user requests.

## Observations and limits

Health readiness took 1.787 seconds. Three startup snapshots recorded
3,369,865,216 available bytes before launch and a minimum of 2,004,926,464.
At readiness, working set was 1,374,470,144 bytes and private memory was
263,499,776 bytes. These different measures must not be added. Three samples
cannot establish generation peaks or exclude brief spikes.

Windows booted at 16:39:05.5 UTC; the session began at 16:41:29.328 UTC.
The 143.828-second interval was shorter than the planned three-minute wait.
Buffer observations remain useful, but startup timing is not treated as a
controlled cold-load benchmark. File-cache state was not verified cold.

This confirms startup logging for one native profile. It does not measure
the packaged UI, worker overhead, generation-time checkpoint growth, minimum
RAM, answer quality or repeated stability. No app policy changes follow from
this record alone.

## Retained evidence

All nine original exports are preserved byte-for-byte. `environment.json`
contains preflight, runtime identities and the executed script hash;
`Q2-2048/` contains the command, logs, extracted lines, samples and original
summary. `results.csv` and `session-end.json` are unchanged exports.
`SHA256SUMS.txt` covers those nine files.

The executed hash matches the [versioned tool](../../../scripts/8gb-windows-laptop/Invoke-NativeMemoryStudy.ps1).
See the [completed manifest](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-ALLOC-PILOT-002.run-manifest.json).
