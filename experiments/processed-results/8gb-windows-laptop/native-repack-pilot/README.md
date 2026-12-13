# Native Q3/4K REPACK pilot comparison

Runs 020 (on) and 021 (off), 13 December 2026. Both completed after separate
Windows Restarts, with AC and Balanced power recorded. Model/runtime/CPU/cache
settings matched. Normalised commands differed only in the REPACK flag and
temporary port. Short and long prompt definitions were identical. All 36
original-file hashes were verified before calculation.

| Metric | On: 020 | Off: 021 |
| --- | ---: | ---: |
| Reported REPACK buffer, MiB | 352.12 | Not reported |
| Starting available RAM, MiB | 3368.30 | 3391.21 |
| Sampled peak server working set, MiB | 2145.74 | 1793.84 |
| Sampled peak server private bytes, MiB | 755.80 | 403.14 |
| Long input tokens | 3274 | 3274 |
| Long output tokens | 122 | 110 |
| Long prefill, seconds | 230.642 | 245.894 |
| Long generation, tokens/s | 5.856 | 6.010 |
| Long request wall time, seconds | 251.516 | 264.217 |

In this pair, disabling REPACK coincided with 351.90 MiB lower sampled peak
working set and 352.66 MiB lower sampled peak private bytes, while prefill took
15.252 seconds longer. Starting RAM differed by 22.90 MiB. Background memory,
temperature, clock behaviour and cache residency were not held constant by
the Restart procedure. These are single-session deltas, not causal/repeatable
effect estimates or guarantees of savings under pressure.

Output lengths differed, so total wall time and generation throughput do not
represent identical generated work. No answer-quality assessment was performed.
Keep missing REPACK null. Do not add working set and private bytes together,
or treat named buffers as resident RAM. Sampled peaks can miss brief spikes.

`comparison.json` contains original-byte input hashes, gate results, measured
rows and off-minus-on deltas. Peaks are maxima across the server's sampled
working-set/private-byte fields; MiB uses 1,048,576 bytes. Engine prefill seconds
are prompt_ms / 1000. The two raw run folders retain all source evidence.

The subsequent predefined repetitions are recorded in runs 022–027, separately
from this pilot. Repeated comparisons are required before using
an estimated saving/speed trade-off in the application policy. No default
configuration, safety reserve or application admission rule changes here.

Recalculate `comparison.json` with
`python experiments/scripts/8gb-windows-laptop/compare_repack_pilot.py --output NEW_JSON`.
This publication script reproduces the original inline calculation from the same raw inputs.
