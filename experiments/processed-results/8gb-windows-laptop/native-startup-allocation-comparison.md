# Native startup allocation comparison

This working comparison starts with the completed
[Q2/2K logging pilot](../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-ALLOC-PILOT-002.run-manifest.json).
The [four-profile session](../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-ALLOC-STARTUP-003.run-manifest.json)
completed on 9 December 2026. CPU, F16 K/V, eight threads, batch/microbatch
128, flash attention off and one slot were retained. Normal internal warmup
ran; no user requests were sent. Its Q2/2K buffer values match the earlier pilot.

## Recorded starting point

Values below are native-reported MiB, verified against the preserved
[session logs](../../raw-results/8gb-windows-laptop/NATIVE-8GB-ALLOC-STARTUP-003/README.md).
The [CSV](native-startup-allocation-comparison.csv) retains these values and
separate process measurements. A dash means no CPU_REPACK buffer line was
reported, rather than an independently measured zero.

| Profile | Mapped tensors | CPU_REPACK | KV | Base recurrent | Compute | Output | Reported sum |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Q2 / 2,048 | 1,166.03 | — | 16.00 | 73.79 | 37.50 | 0.38 | 1,293.70 |
| Q2 / 4,096 | 1,166.03 | — | 32.00 | 73.79 | 70.50 | 0.38 | 1,342.70 |
| Q3 / 2,048 | 1,480.00 | 352.12 | 16.00 | 73.79 | 37.50 | 0.38 | 1,959.79 |
| Q3 / 4,096 | 1,480.00 | 352.12 | 32.00 | 73.79 | 70.50 | 0.38 | 2,008.79 |

The automatic summary extracts mapped model, KV, recurrent and compute
sizes. It omits output and CPU_REPACK. Those additional fields were extracted
from the native logs for the reviewed comparison; original exports remain
unchanged. Q3's extra 352.12 MiB REPACK buffer is part of the result even
though the automatic four-field summary does not include it.

Pilot 002's rounded five-buffer sum is
`1166.03 + 16.00 + 73.79 + 37.50 + 0.38 = 1293.70 MiB`.
It is a sum of reported allocation sizes, not a minimum physical-RAM limit.
At readiness, the same run reported a working set of 1,374,470,144 bytes
(1,310.80 MiB) and private memory of 263,499,776 bytes (251.29 MiB).
Those process measures overlap and are not added to each other or the buffers.

## Calculation checked against the logs

For a single sequence using F16 keys and values, the attention-cache
calculation for this model is:

```text
KV bytes = attention layers × context cells × KV heads × head dimension
           × 2 (key and value) × 2 (bytes per F16 value)
         = 4 × context × 8 × 64 × 2 × 2
```

The architecture and allocation details are retained in the pilot's native
log: Granite hybrid has 40 blocks, but only four attention layers receive
the KV allocation. The remaining recurrent blocks use a separate state
buffer. The log reports the effective padded V-cache allocation; check the
new logs rather than assuming padding behaviour is unchanged.

| Context | Calculated F16 KV, MiB | Measured so far |
| --- | ---: | --- |
| 2,048 | 16 | Both quantisations: 16 MiB |
| 4,096 | 32 | Both quantisations: 32 MiB |

This confirms a 16 MiB KV increase from 2K to 4K, rather than a tenfold
larger increase obtained by counting all 40 blocks as attention layers.
It does not predict the total context-related memory increase: compute
buffers, recurrent behaviour and generation checkpoints require their own
observations.

Base recurrent allocation was 73.79 MiB in all four profiles. Compute grew
from 37.50 to 70.50 MiB, adding 33 MiB. Therefore the total change in reported
buffers from 2K to 4K was 49 MiB for either quantisation. Mapped tensors,
reported REPACK and output sizes did not change with context in these runs.
Do not extrapolate the compute relationship to untested contexts.

At matching context, Q3 reports 313.97 MiB more mapped tensors and an
additional 352.12 MiB REPACK buffer; the reported sum rises by 666.09 MiB.
Using only the GGUF or mapped-tensor difference would miss the latter.
These are observations for the pinned CPU runtime, not all backends.

## Separate process observations

| Profile | Ready, seconds | Working set at readiness, MiB | Private bytes at readiness, MiB | Minimum sampled available, GiB | Samples |
| --- | ---: | ---: | ---: | ---: | ---: |
| Q2 / 2,048 | 1.822 | 1,310.96 | 251.46 | 2.040 | 3 |
| Q2 / 4,096 | 0.928 | 1,327.92 | 300.55 | 2.023 | 2 |
| Q3 / 2,048 | 2.462 | 1,976.97 | 605.04 | 1.568 | 3 |
| Q3 / 4,096 | 1.256 | 1,994.07 | 654.13 | 1.599 | 3 |

Working set, private committed bytes and buffer allocations measure different
things; do not add these columns. Windows booted at 11:52:10.5 UTC and the
session began at 11:56:45.402 UTC, about 274.9 seconds later. Profiles ran in
table order. File-cache state was not verified cold and starting RAM varied.
The later 4K launch being faster does not establish a context-speed effect.

## Processing and next use

The four `summary.json` records were checked against the respective native
buffer lines and executed `command.json` settings. Output and REPACK were
extracted separately from the native logs. Process bytes were divided by
1,048,576 for MiB and available bytes by 1,073,741,824 for GiB. Differences
use the rounded native values. Checksums identify the unchanged inputs.

All four native startups completed without crossing the sampled 512 MiB
stop threshold. This is not the chat, quality or reliability matrix. Two or
three snapshots per profile cannot establish generation or transient peaks.
The packaged UI, workers, session overlap and browser workload are excluded.

Next measure request-time growth, including recurrent checkpoint activity.
Future extraction must explicitly include REPACK and output before using
the component table to calibrate an app admission estimate.
