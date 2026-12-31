# E4/E10 Q3_K_M at 4K on the 8 GB laptop

29–31 December 2026. [Protocol](../../protocols/8gb-windows-laptop/native-batch-flash.md) ·
[Run manifests](../../manifests/8gb-windows-laptop/README.md) ·
[Raw evidence](../../raw-results/8gb-windows-laptop/README.md) ·
[Session data](sessions.csv)

The native CPU server processed the same 3,276-token chat request in all sixteen
Q3 runs. Logical batch 128, eight threads for each phase, F16 cache, repacking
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

## First three paired repeats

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
In these first three pairs the candidate ran second only once.
The two pilots at each microbatch used off then on. The paired comparison
changes both settings. It supports a memory-saving option for this workload,
with a possible generation-speed cost. The six-pair decision follows below.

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

The Q3 directories contain the request, streamed response, samples,
server logs and paired block record. The small-model checks retain the
request and response timings. Each run includes a summary, environment,
session end, power record and provenance. The checksum lists cover the
archived files, with separate hashes for the originals before path
substitution. Each planned manifest and runner is bound to its own
power record by SHA-256.

## Six-pair decision for E6

31 December 2026. The [confirmation protocol](../../protocols/8gb-windows-laptop/native-settings-confirmation.md) added three pairs in reverse order to balance which setting went first. The four pilots are excluded. All twelve runs used the same 3,276-token request with seed 42. Each pair shared a boot and used separate servers.

| Runs | First | 128/off answer tok/s | 64/on answer tok/s | Change | Peak private saving (MiB) |
| --- | --- | ---: | ---: | ---: | ---: |
| 079–080 | 64/on | 8.25 | 6.33 | -23.24% | 87.82 |
| 081–082 | 128/off | 8.21 | 8.14 | -0.82% | 87.21 |
| 083–084 | 64/on | 8.26 | 6.28 | -23.89% | 87.28 |
| 115–116 | 128/off | 5.97 | 7.04 | +17.85% | 87.15 |
| 117–118 | 64/on | 6.71 | 5.27 | -21.36% | 87.40 |
| 119–120 | 128/off | 5.87 | 6.37 | +8.39% | 87.26 |

The median paired change was **−11.09%**. The rule permits a slowdown of at most 10%, so retain **128/off for E6**. The candidate saved 87.15–87.82 MiB of peak private memory. It produced 115 answer tokens in each paired session, versus 91 for the baseline. The [session data](sessions.csv) include prompt speeds, first text and total request times.

| Position | Median 128/off tok/s | Median 64/on tok/s |
| --- | ---: | ---: |
| First | 5.97 | 6.28 |
| Second | 8.25 | 7.04 |

The median paired change was −23.24% when the candidate ran first and +8.39% when it ran second. Each order has only three pairs. The direction of the speed difference varied between boots.

## Small-model checks at 64/on

Runs 121 and 122 each used one 41-token chat with seed 42. The differences below are measured minus forecast, in MiB. The [protocol](../../protocols/8gb-windows-laptop/native-settings-confirmation.md) pins the original CSV and its SHA-256.

| Run | Model | Private forecast | Private measured | Difference | Compute forecast | Compute measured | Difference |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 121 | H1B-4096 | 852.45 | 853.24 | +0.79 | 7.15 | 7.15 | +0.00 |
| 122 | H350M-4096 | 277.44 | 274.65 | -2.79 | 3.93 | 3.93 | +0.00 |

Both compute buffers matched at the reported precision. Each model was measured once. These runs check memory at 64/on and do not establish a speed comparison for the smaller models.
