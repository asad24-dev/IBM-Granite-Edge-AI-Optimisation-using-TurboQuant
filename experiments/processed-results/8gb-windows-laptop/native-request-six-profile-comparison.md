# Initial six-profile native request comparison

This extends the historical four-profile comparison with the two 8K request
profiles completed on 12 December 2026. Earlier 2K/4K observations were made
on 9 December. There is one completed request run per profile, with the same
E2A87587 diagnostic and pinned CPU runtime. F16 K/V, eight threads, batch/
microbatch 128, flash attention off, one slot, temperature 0 and seed 42 were
retained. Long input length scales to approximately 80% of context.

The [CSV](native-request-six-profile-comparison.csv) retains original summary
and short/long timing paths and SHA-256 values for each row. The
[8K review](native-8k-request-010-review.json) includes phase samples and the
[completed manifest](../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-REQUEST-8K-TREND-010.run-manifest.json).

## Long request observations

| Profile | Input tokens | Predicted tokens | Prefill, s | Generation, s | Request wall time, s | Generation tokens/s | Stop |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| Q2-2048 | 1635 | 128 | 91.981 | 18.844 | 110.851 | 6.793 | limit |
| Q2-4096 | 3274 | 128 | 176.129 | 12.021 | 188.213 | 10.648 | limit |
| Q2-8192 | 6552 | 128 | 364.158 | 12.716 | 376.938 | 10.066 | limit |
| Q3-2048 | 1635 | 90 | 107.200 | 14.483 | 121.743 | 6.214 | eos |
| Q3-4096 | 3274 | 122 | 221.398 | 15.095 | 236.523 | 8.082 | eos |
| Q3-8192 | 6552 | 128 | 455.398 | 16.329 | 471.776 | 7.839 | eos |

All completed input counts matched the tokenizer. Every long request met the
32-predicted-token coverage minimum. Q2/8K ended at its 128-token cap; Q3/8K
reported EOS after 128 predicted tokens. Neither was flagged truncated. These
are recorded termination outcomes, not an assessment of answer quality.

## Process memory

| Profile | After-load working set, MiB | After-long working set, MiB | After-load private bytes, MiB | After-long private bytes, MiB | Minimum sampled available, GiB |
| --- | ---: | ---: | ---: | ---: | ---: |
| Q2-2048 | 1310.90 | 1421.52 | 251.46 | 341.30 | 1.523 |
| Q2-4096 | 1328.02 | 1479.57 | 300.74 | 402.23 | 1.832 |
| Q2-8192 | 1360.35 | 1590.14 | 399.13 | 526.38 | 1.708 |
| Q3-2048 | 1976.99 | 2093.84 | 604.97 | 694.66 | 1.483 |
| Q3-4096 | 1994.48 | 2145.78 | 654.36 | 755.77 | 1.368 |
| Q3-8192 | 2026.45 | 2255.67 | 752.41 | 880.08 | 1.514 |

Working set and private bytes overlap and must not be added. Available RAM
describes the whole system and depends on starting conditions and background
activity. At 8K, private-byte growth from after-load to after-long was 127.246
MiB for Q2 and 127.664 MiB for Q3; working-set growth was 229.785 and 229.219
MiB. These are within-run differences, not an attribution to individual buffers.

## Allocation trend and scope

Both 8K request profiles reproduced session 009 startup allocations: KV 64
MiB, base recurrent state 73.79 MiB, compute 136.50 MiB and output 0.38 MiB.
Mapped tensors remained 1,166.03 MiB for Q2 and 1,480.00 MiB for Q3. Q3
also reported 352.12 MiB CPU_REPACK; Q2 did not report that optional buffer.
The predeclared compute extrapolation matched the measured 8K allocation.
See the [three-way component audit](native-estimator-comparison/README.md) for
the current app reconstruction, hybrid calculations and native allocations.

The attention KV trend is 16/32/64 MiB at 2K/4K/8K. Compute is 37.5/70.5/
136.5 MiB. Thus the reported KV-plus-compute increase from 4K to 8K is 98
MiB. This does not establish a minimum-RAM threshold for the app. In each
8K request log, a 73.794 MiB short-request checkpoint was invalidated before
the independent long input and replaced near the end of prefill, at 6,424
input tokens. The configured maximum of 32 is not 32 observed copies.

## Measurement conditions and limits

The 8K session used a temporary Windows idle-sleep/display request in the same
PowerShell process. Its footprint is included in sampler memory. The request
was released at the end; no matching standby/sleep events were found in the
filtered System-log check over the wrapper interval. Q2 had 379 samples and
Q3 469, with maximum intervals of 1.366 and 1.458 seconds. Brief peaks remain
possible between samples. Both profiles completed within the 900-second long
request bound without a sampled 512 MiB stop, and no server remained at review.

Q2 then Q3 ran sequentially in the same boot. Earlier profiles used separate
sessions without this wrapper. File caches were not verified cold; starting
RAM, output lengths and background activity differ. Context and input length
both grow across the trend points. These results support initial native
allocation and request observations, not causal speed rankings, repeated
stability, output-quality scores, accumulated chat or a browser workload.

The standalone server omits the packaged UI, worker and session-overlap costs.
Do not use its working set as a full-app admission threshold. The next gate
is to turn the component findings into a candidate estimator and validate it
against fresh packaged-app observations before changing the admission policy.
