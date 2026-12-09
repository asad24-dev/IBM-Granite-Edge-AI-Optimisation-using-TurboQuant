# Q2/4K native request profile check 006

On 9 December 2026, Q2_K completed the short and context-scaled long requests
at 4,096 tokens. The script hash matched pilot 005's revision. CPU, F16 K/V,
eight threads, batch/microbatch 128, flash attention off and one slot were
retained. No packaged UI was involved.

All 13 original exports are preserved unchanged, with `SHA256SUMS.txt`
identifying the environment, completion record, CSV and ten profile files.
Prompt definitions, timings/stop metadata, native logs, samples and the
original summary remain available for review.

## Requests

| Request | Input tokens | Predicted tokens | Prefill, seconds | Generation, seconds | Request wall time, seconds | Stop |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| Short | 11 | 128 | 0.411 | 9.977 | 10.405 | limit |
| Long | 3,274 | 128 | 176.129 | 12.021 | 188.213 | limit |

The tokenized long input used 294 repetitions and matched the completion
endpoint's count. Both responses were marked not truncated. Both reached
their planned output caps; long generation reported 10.648 tokens/second
and met the 32-token coverage minimum. The long request stayed within its
predeclared 360-second deadline.

## Memory and checkpoints

Startup allocations matched session 003's Q2/4K reference: mapped weights
1,166.03 MiB, KV 32 MiB, base recurrent state 73.79 MiB, compute 70.50 MiB
and output 0.38 MiB. No CPU_REPACK allocation line was reported.

| Snapshot | Working set, MiB | Private bytes, MiB |
| --- | ---: | ---: |
| After loading | 1,328.02 | 300.74 |
| After short request | 1,405.11 | 376.03 |
| After long request | 1,479.57 | 402.23 |

After-load to after-long growth was 151.55 MiB in working set and 101.49 MiB
in private bytes. Maximum sampled working set and private bytes equalled
the final snapshot. These measures are not additive physical allocations.

The log records one 73.794 MiB checkpoint for the short request, its
invalidation before the long request, and a replacement at 3,146 long-input
tokens. This is not 32 observed copies or an accumulated-conversation test.

There were 197 samples, including 180 in the whole long-request phase.
Mean monotonic interval was 1.030 seconds and maximum 1.091 seconds.
Minimum sampled available memory was 1,967,616,000 bytes (1.832 GiB), above
the 512 MiB diagnostic stop floor. No deadline or sampled low-memory stop
occurred; no native server remained at review.

Windows booted at 14:07:15.5 UTC and the session began at 14:13:36.341 UTC,
380.841 seconds later. File-cache state was not verified cold. Different
starting RAM and timings across runs must remain visible in comparisons.

## Interpretation and records

Q2/4K completed this bounded native workload with long-input generation
coverage. Relative to the Q2/2K workload, both configured context and input
length increased. Observed speed differences therefore do not establish
that a larger configured context is faster. Available RAM also reflects
the rest of Windows, not just the model.

This is a single native profile check, not a minimum-RAM recommendation,
quality assessment, repeated-stability result or packaged-app admission test.
See the [completed manifest](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-REQUEST-Q2-4K-006.run-manifest.json),
[phase review](../../../processed-results/8gb-windows-laptop/native-request-q2-4k-006-review.json)
and [Q2 profile comparison](../../../processed-results/8gb-windows-laptop/native-q2-request-profile-comparison.md).
