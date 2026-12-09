# Q2/2K request-time pilot 004

On 9 December 2026, the revised diagnostic completed both planned native
requests using Q2_K at 2,048 tokens. The executed script hash matches the
planned revision. CPU, F16 K/V, eight threads, batch/microbatch 128, flash
attention off and one slot were retained. No packaged UI was opened.

All 13 original exports are preserved unchanged. `SHA256SUMS.txt` identifies
them. The profile folder contains both prompt definitions, timings and stop
metadata, raw logs, allocation lines, samples and the original summary.
Session-level files contain the environment, CSV and completion record.

The separate `provenance/` folder preserves the exact executed diagnostic
script and its tested revision before preparing the next workload. Its own
`SHA256SUMS.txt` covers those two source snapshots; they are not additional
original runtime exports. Restore them to their repository locations to
reproduce the old source layout, rather than executing the snapshots in place.

## Request observations

| Request | Input tokens | Predicted tokens | Wall duration, seconds | Native stop type |
| --- | ---: | ---: | ---: | --- |
| Short | 11 | 128 | 15.762 | limit |
| Long | 1,631 | 1 | 91.209 | eos |

Both input counts matched the tokenizer. The long definition used 147
repetitions and stayed within its 1,638-token target. Neither response was
marked truncated. The short request reached its planned output cap.

Short prefill took 488.635 ms and generation 15,251.622 ms, reporting
8.393 generated tokens/second. Long prefill took 91,158.242 ms, while its
one predicted token had a reported 0.001 ms generation time. The raw million
tokens/second figure is not a sustained decode measurement; the qualified
summary correctly leaves that rate null. The long request exercises long
prefill, not sustained generation near the context limit.

## Memory and checkpoints

Startup buffer values matched session 003: mapped model 1,166.03 MiB,
KV 16 MiB, base recurrent 73.79 MiB, compute 37.50 MiB and output 0.38 MiB.
No CPU_REPACK allocation line was reported for this Q2 profile.

| Snapshot | Working set, MiB | Private bytes, MiB |
| --- | ---: | ---: |
| After load | 1,310.87 | 251.44 |
| After short request | 1,387.94 | 326.66 |
| After long request | 1,427.71 | 341.14 |

The after-load to after-long differences were 116.84 MiB in working set and
89.70 MiB in private memory. These are different process measures, not
additive physical allocations or a checkpoint-only causal measurement.

The log records a 73.794 MiB checkpoint created during the short request,
invalidated before the long request, and a replacement of the same size
created near the end of long prefill. This is two creation messages across
separate requests, not 32 observed live copies. Configured capacity remains
32 with minimum spacing 256; accumulated-conversation growth was not tested.

There were 110 samples, including forced snapshots. Mean monotonic interval
was 1.013 seconds and maximum 1.104 seconds. Minimum sampled available RAM
was 1,926,156,288 bytes (1.794 GiB), above the 512 MiB diagnostic stop floor.
No deadline or low-memory stop occurred and no native server remained at
review. Background system memory and file caching changed during the run;
available RAM alone does not isolate model usage. Brief peaks may be missed.

## Scope and records

This validates the revised request path, token-count checks, termination
recording and memory sampling on one target-device run. It does not measure
first-token latency, answer quality, full-app overhead, browser workload,
long-conversation growth or a deployable minimum-RAM threshold.

See the [completed manifest](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-REQUEST-PILOT-004.run-manifest.json),
[protocol](../../../protocols/8gb-windows-laptop/native-request-time-pilot.md)
and [derived phase review](../../../processed-results/8gb-windows-laptop/native-request-pilot-004-review.json).
