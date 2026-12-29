# E4/E10 Q3_K_M at 4K on the 8 GB laptop

29 December 2026. [Protocol](../../protocols/8gb-windows-laptop/native-batch-flash.md) ·
[Run manifests](../../manifests/8gb-windows-laptop/README.md) ·
[Raw evidence](../../raw-results/8gb-windows-laptop/README.md) ·
[Session data](sessions.csv)

The native CPU server processed the same 3,276-token chat request in all ten
runs. Logical batch 128, eight threads for each phase, F16 cache, repacking
on and one slot. The settings column gives physical microbatch and Flash
Attention. The server reported the compute buffer and token rates. Peaks
are maxima of sampled server private bytes, converted to MiB. The largest
sampling gap was 1.70 seconds. Each run had two checkpoints and a normal stop.

| Run | Settings | Compute MiB | Peak private MiB | Prompt tokens/s | Answer tokens/s | Answer tokens |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| 075 | 128/off | 70.50 | 830.13 | 14.92 | 5.98 | 91 |
| 076 | 128/on | 17.05 | 752.96 | 14.71 | 6.74 | 97 |
| 077 | 64/off | 35.25 | 782.10 | 14.91 | 6.82 | 98 |
| 078 | 64/on | 9.30 | 743.30 | 15.38 | 8.35 | 115 |
| 079 | 64/on | 9.30 | 743.51 | 15.24 | 6.33 | 115 |
| 080 | 128/off | 70.50 | 831.32 | 14.61 | 8.25 | 91 |
| 081 | 128/off | 70.50 | 830.62 | 14.99 | 8.21 | 91 |
| 082 | 64/on | 9.30 | 743.41 | 14.27 | 8.14 | 115 |
| 083 | 64/on | 9.30 | 743.32 | 15.04 | 6.28 | 115 |
| 084 | 128/off | 70.50 | 830.60 | 14.76 | 8.26 | 91 |

## Three paired repeats

The four pilots are excluded. Each pair shared a boot with separate servers.
The candidate ran first twice. The table uses arithmetic means of unrounded
session values. The memory difference is baseline minus candidate.

| Measure | 128/off | 64/on |
| --- | ---: | ---: |
| Private after load (MiB) | 654.47 | 593.69 |
| Sampled peak private (MiB) | 830.85 | 743.41 |
| Sampled peak working set (MiB) | 2219.40 | 2143.93 |
| Minimum sampled system availability (MiB) | 1736.07 | 1672.88 |
| Prompt tokens/s | 14.79 | 14.85 |
| Answer tokens/s | 8.24 | 6.92 |
| Time to first text (s) | 221.62 | 220.87 |
| Request duration (s) | 232.69 | 237.76 |

Peak private savings were 87.82, 87.21 and 87.28 MiB. The mean was 87.43 MiB.
The candidate saved 60.79 MiB after loading and a further 26.65 MiB in growth
from load to peak, subject to rounding. This is consistent with the smaller
compute buffer and a reduction in temporary work during prompt processing.
The system minimum varied with starting conditions. A lower process peak
alone cannot establish a safe launch threshold.

The candidate processed the prompt faster twice and generated more slowly in
all three pairs. It generated 115 tokens each time against 91 for the baseline.
The longer answer and lower generation rate both affect completion time.
The candidate ran second only once, so the data cannot isolate an order effect.
The two pilots at each microbatch used off then on. The paired comparison
changes both settings. It supports a memory-saving option for this workload,
with a generation-speed cost. Quality and packaged launch remain open.

## Prediction check

The [original estimates](../../protocols/8gb-windows-laptop/memory-predictions.md)
combine compute and attention work. Compare these with the logged compute
buffer plus the residual growth after subtracting two logged checkpoint sizes.
The residual is a proxy that includes other process changes. It cannot
identify a separate allocation. The earlier [formula check](../native-memory-formula-check/README.md)
covered 128/off only when this was written.

| Settings | Predicted MiB | Compute MiB | Residual MiB | Combined proxy MiB |
| --- | ---: | ---: | ---: | ---: |
| 128/off | 96.5 | 70.50 | 28.79 | 99.29 |
| 64/off | 48 | 35.25 | 15.19 | 50.44 |
| 128/on | about 6 | 17.05 | 3.42 | 20.47 |
| 64/on | about 3 | 9.30 | 2.14 | 11.44 |

The off estimates are close. For both on settings the compute buffer alone
exceeded the forecast. Use the measured compute sizes for these two profiles.
Keep the whole-process saving separate to avoid counting the buffer twice.
The 256 and 512 predictions remain untested.

## Evidence

Each directory contains the request, streamed response, server logs, samples,
summary, environment, session end, power record, block record and provenance.
The original hashes cover the 15 inputs before path substitution. The archive
checksums cover all 16 files including the original hash list. The protocol
snapshot is the shared pilot note at collection. Each planned manifest and
runner is bound to its own power record by SHA-256. The local working directory
and user profile are represented by placeholders in the archive.
