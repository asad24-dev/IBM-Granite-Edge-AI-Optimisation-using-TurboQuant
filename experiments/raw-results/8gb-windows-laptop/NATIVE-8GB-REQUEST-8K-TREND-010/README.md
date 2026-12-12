# Q2 and Q3 native 8K request trend check

On 12 December 2026, both Q2-8192 and Q3-8192 completed the fixed short
and context-scaled long requests, in that profile order. CPU, F16 K/V,
eight threads, batch/microbatch 128, flash attention off, one slot and normal
warmup were retained. The frozen E2A87587 diagnostic ran through the
F160E6A5 keep-awake wrapper. This was a standalone native-engine run.

All 23 original native exports and the separate original power-guard record
are preserved unchanged. `SHA256SUMS.txt` covers those 24 files; it does
not include this explanatory README. The native session began 399.243
seconds after Windows boot. Q3 followed Q2 within the same boot; file-cache
state was not verified cold.

| Observation | Q2 / 8K | Q3 / 8K |
| --- | ---: | ---: |
| Short input / predicted tokens | 11 / 128 | 11 / 82 |
| Short request wall time, seconds | 12.359 | 9.973 |
| Long input / predicted tokens | 6,552 / 128 | 6,552 / 128 |
| Long prefill, seconds | 364.158 | 455.398 |
| Long generation, seconds | 12.716 | 16.329 |
| Long request wall time, seconds | 376.938 | 471.776 |
| Long native generation, tokens/second | 10.066 | 7.839 |
| Long stop reason | limit | eos |
| After-load working set, MiB | 1,360.35 | 2,026.45 |
| After-long working set, MiB | 1,590.14 | 2,255.67 |
| After-load private bytes, MiB | 399.13 | 752.41 |
| After-long private bytes, MiB | 526.38 | 880.08 |
| Minimum sampled available RAM, GiB | 1.708 | 1.514 |

All input counts matched the tokenizer. Both long outputs met the declared
32-token decode-coverage minimum and neither was flagged truncated. Q2
reached its output cap; Q3 reported EOS after 128 predicted tokens. Generated
answer text was not retained or scored for quality.

Startup allocations matched session 009: KV 64 MiB, base recurrent state
73.79 MiB, compute 136.50 MiB and output 0.38 MiB. Mapped tensors were
1,166.03 MiB for Q2 and 1,480.00 MiB for Q3. Q3 also reported 352.12 MiB
CPU_REPACK; Q2 did not report that optional buffer. Each native log showed
a 73.794 MiB short-request checkpoint, invalidation before the independent
long input and a replacement at 6,424 input tokens. This does not mean 32
checkpoint copies were simultaneously allocated.

Q2 retained 379 samples and Q3 469. Maximum sample intervals were 1.366
and 1.458 seconds. Both requests stayed within their deadlines, no sampled
512 MiB stop occurred, and no native server remained at review. The
power-guard record confirms release. A filtered System-log check found no
Kernel-Power events 42, 506 or 507 during the wrapper interval. The wrapper's
footprint is included in the sampled PowerShell process; it was not used in
the earlier 2K/4K request sessions.

Working set and private bytes overlap. Native buffer sizes and process
memory are different measures and must not be added. This supplies one
bounded native request observation per 8K profile, completing the initial
2K/4K/8K trend set. It does not establish full-app admission accuracy,
minimum RAM, repeated stability, browser behaviour or accumulated-chat peaks.

See the [completed manifest](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-REQUEST-8K-TREND-010.run-manifest.json),
[phase review](../../../processed-results/8gb-windows-laptop/native-8k-request-010-review.json),
[six-profile request comparison](../../../processed-results/8gb-windows-laptop/native-request-six-profile-comparison.md)
and [component audit](../../../processed-results/8gb-windows-laptop/native-estimator-comparison/README.md).
