# Q3/4K native request profile check 008

On 9 December 2026, Q3_K_M completed both independent requests at 4,096
context tokens using the unchanged E2A87587 diagnostic and explanation
workload. CPU, F16 K/V, eight threads, batch/microbatch 128, flash attention
off and one slot were retained. This was a standalone native run.

All 13 original exports are preserved unchanged and identified by
`SHA256SUMS.txt`. The environment, completion record, CSV, prompt definitions,
timings/stop metadata, native logs, allocation lines, samples and original
summary remain available for review.

## Requests

| Request | Input tokens | Predicted tokens | Prefill, seconds | Generation, seconds | Request wall time, seconds | Stop |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| Short | 11 | 82 | 0.554 | 7.037 | 7.606 | eos |
| Long | 3,274 | 122 | 221.398 | 15.095 | 236.523 | eos |

Both input counts matched the tokenizer. The long input used 294 repetitions
and stayed within its 3,276-token target. Both responses were marked not
truncated and ended at EOS below their 128-token caps. The long output met
the 32-token decode coverage minimum, reporting 8.082 tokens/second for
generation, within the predeclared 360-second request deadline.

Actual output lengths differ across profiles. Whole-request duration is
therefore not a matched-output speed comparison. Response text and answer
quality were not assessed.

## Memory and checkpoints

Startup buffers matched the Q3/4K reference: mapped weights 1,480.00 MiB,
CPU_REPACK 352.12 MiB, KV 32 MiB, base recurrent state 73.79 MiB, compute
70.50 MiB and output 0.38 MiB.

| Snapshot | Working set, MiB | Private bytes, MiB |
| --- | ---: | ---: |
| After loading | 1,994.48 | 654.36 |
| After short request | 2,071.22 | 729.59 |
| After long request | 2,145.78 | 755.77 |

After-load to after-long growth was 151.30 MiB in working set and 101.41 MiB
in private bytes. Maximum sampled working set and private bytes equalled
the final snapshot. The measures are not additive physical allocations.

The log records a 73.794 MiB checkpoint for the short request, invalidation
before the long input and replacement at 3,146 input tokens. This does not
show 32 allocated copies or accumulated-conversation growth.

There were 240 samples, including 226 in the whole long-request phase.
Mean monotonic interval was 1.039 seconds and maximum 1.752 seconds.
Minimum sampled available RAM was 1,469,321,216 bytes (1.368 GiB), above
the 512 MiB stop floor. No deadline or sampled low-memory stop occurred;
no native server remained at review. Brief peaks can still be missed.

Windows booted at 15:36:38.5 UTC and the session began at 15:43:43.992 UTC,
425.492 seconds later. File-cache state was not verified cold and system
available-memory changes cannot be attributed solely to the model.

## Interpretation and records

This completes one bounded native request observation for each Q2/Q3 and
2K/4K profile. All four met the declared decode-coverage requirement. It
does not establish repeated stability, answer quality, full-app/browser
behaviour, accumulated-chat memory or a calibrated admission limit.

See the [completed manifest](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-REQUEST-Q3-4K-008.run-manifest.json),
[protocol](../../../protocols/8gb-windows-laptop/native-q3-4k-request-check.md),
[phase review](../../../processed-results/8gb-windows-laptop/native-request-q3-4k-008-review.json)
and [four-profile comparison](../../../processed-results/8gb-windows-laptop/native-request-four-profile-comparison.md).
