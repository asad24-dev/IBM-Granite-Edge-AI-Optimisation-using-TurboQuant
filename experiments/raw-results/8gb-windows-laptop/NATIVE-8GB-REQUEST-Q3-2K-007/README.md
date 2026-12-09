# Q3/2K native request profile check 007

On 9 December 2026, Q3_K_M completed both independent requests at 2,048
context tokens using the unchanged diagnostic revision and explanation
workload. CPU, F16 K/V, eight threads, batch/microbatch 128, flash attention
off and one slot were retained. This was a standalone native run.

All 13 original exports are preserved unchanged. `SHA256SUMS.txt` identifies
the environment, completion record, CSV and ten profile files, including
prompt definitions, timings, native logs, allocation lines, samples and
the original summary.

## Requests

| Request | Input tokens | Predicted tokens | Prefill, seconds | Generation, seconds | Request wall time, seconds | Stop |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| Short | 11 | 82 | 0.490 | 6.608 | 7.123 | eos |
| Long | 1,635 | 90 | 107.200 | 14.483 | 121.743 | eos |

Both tokenizer counts matched the completion endpoint. The long input used
145 repetitions and stayed within the planned 1,638-token target. Both
responses were marked not truncated and ended with EOS below the 128-token
caps. Long generation exceeded the predeclared 32-token minimum, reporting
6.214 tokens/second; short generation reported 12.410 tokens/second.

EOS with sufficient output is a valid coverage outcome. The Q2/2K reference
predicted 128 tokens per request, so wall-time differences are not comparisons
of equal output lengths. Response text and answer quality were not assessed.

## Memory and checkpoints

Startup native buffers matched the Q3/2K reference: mapped weights
1,480.00 MiB, additional CPU_REPACK 352.12 MiB, KV 16 MiB, base recurrent
state 73.79 MiB, compute 37.50 MiB and output 0.38 MiB. REPACK is explicitly
included in the new summary rather than omitted from the weight comparison.

| Snapshot | Working set, MiB | Private bytes, MiB |
| --- | ---: | ---: |
| After loading | 1,976.99 | 604.97 |
| After short request | 2,053.95 | 680.20 |
| After long request | 2,093.84 | 694.66 |

After-load to after-long differences were 116.85 MiB in working set and
89.69 MiB in private bytes. Sampled maxima equalled the final snapshot.
These measures are different and are not added as physical allocations.

The log records a 73.794 MiB checkpoint for the short request, invalidation
before the long input, and a replacement at 1,507 input tokens. Configured
capacity remained 32; this does not show 32 checkpoint copies or accumulated
chat growth. Process growth is not attributed solely to checkpoint copies.

There were 130 samples, including 117 in the whole long-request phase.
Mean monotonic interval was 1.028 seconds and maximum 1.690 seconds.
Minimum sampled available RAM was 1,592,508,416 bytes (1.483 GiB), above
the 512 MiB diagnostic floor. No timeout or sampled low-memory stop occurred;
no native server remained at review. Brief peaks can still be missed.

Windows booted at 15:17:19.5 UTC and the session began at 15:24:58.886 UTC,
459.386 seconds later. File-cache state was not verified cold and background
memory activity is not isolated from model usage.

## Interpretation and records

The Q3/2K profile supplied usable long-input generation coverage with the
same tokenized input length as Q2/2K. It also confirms the extra REPACK
allocation in a request run. This single diagnostic does not establish
quality superiority, repeatability, full-app/browser support or minimum RAM.

See the [completed manifest](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-REQUEST-Q3-2K-007.run-manifest.json),
[protocol](../../../protocols/8gb-windows-laptop/native-q3-2k-request-check.md)
and [phase review](../../../processed-results/8gb-windows-laptop/native-request-q3-2k-007-review.json).
