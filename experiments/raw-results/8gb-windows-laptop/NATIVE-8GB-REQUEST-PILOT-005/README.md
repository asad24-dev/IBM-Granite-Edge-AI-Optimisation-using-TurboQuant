# Q2/2K long-input decode pilot 005

On 9 December 2026, both independent requests completed using the planned
`notes-explanation` workload and script revision. CPU, Q2_K, 2,048-token
context, F16 K/V, eight threads, batch/microbatch 128, flash attention off
and one slot were retained. The native server ran without the packaged UI.

All 13 original exports are preserved unchanged and identified by
`SHA256SUMS.txt`. They include the environment, completion record, CSV,
both prompt definitions, native timing/stop metadata, logs, allocation lines,
samples and original summary.

## Requests

| Request | Input tokens | Predicted tokens | Prefill, seconds | Generation, seconds | Request wall time, seconds | Stop |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| Short | 11 | 128 | 0.371 | 11.428 | 11.816 | limit |
| Long | 1,635 | 128 | 91.981 | 18.844 | 110.851 | limit |

Both input counts matched the tokenizer and both responses were marked
not truncated. The long input used 145 repetitions, including the prefix
and suffix in its token count. Its 128 predicted tokens and non-zero
generation time exceeded the predeclared 32-token coverage minimum.
Native generation rates were 11.201 tokens/second for the short request
and 6.793 for the long request.

This measures a bounded long-input decode period, unlike pilot 004's early
EOS result. Wording and output cap changed between pilots, so the difference
is not a one-variable causal performance comparison. Neither capped output
establishes answer correctness, instruction following or natural completion.

## Memory and checkpoints

Startup allocations reproduced the Q2/2K reference: mapped weights
1,166.03 MiB, KV 16 MiB, base recurrent state 73.79 MiB, compute 37.50 MiB
and output 0.38 MiB. No CPU_REPACK allocation line was reported.

| Snapshot | Working set, MiB | Private bytes, MiB |
| --- | ---: | ---: |
| After loading | 1,310.90 | 251.46 |
| After short request | 1,387.98 | 326.69 |
| After long request | 1,421.52 | 341.30 |

After-load to after-long growth was 110.61 MiB in working set and 89.84 MiB
in private bytes. These are different process measures, not additive physical
allocations or an exact checkpoint-cost measurement. Maximum sampled working
set and private bytes equalled the final values shown above.

The log records one 73.794 MiB checkpoint for the short request, invalidation
before the long request and one replacement at 1,507 long-input tokens.
Configured capacity remained 32; this is not 32 observed checkpoint copies.
Accumulated-conversation growth was not tested.

There were 123 samples, including forced snapshots: mean monotonic interval
1.031 seconds and maximum 1.303 seconds. The long-request phase contains 106
samples, but the sampler does not mark individual prefill/decode boundaries.
Minimum sampled available RAM was 1,634,963,456 bytes (1.523 GiB), above
the 512 MiB stop floor. No deadline or sampled low-memory stop occurred,
and no native server remained at review. Brief peaks may still be missed.

Windows booted at 13:00:48.5 UTC and the session started at 13:04:47.706 UTC,
about 239.206 seconds later. File-cache state was not verified cold and
system-wide available-memory changes cannot be attributed solely to the model.

## Interpretation

The revised workload provided the required long-input generation coverage
and a usable initial memory/timing record. This is one diagnostic run, not
evidence of repeatability, minimum RAM, answer quality, app admission accuracy
or browser-workload support. The workload can now be considered for the
remaining model/context profiles with suitable predeclared deadlines.

See the [completed manifest](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-REQUEST-PILOT-005.run-manifest.json),
[protocol](../../../protocols/8gb-windows-laptop/native-long-input-decode-pilot.md)
and [derived phase review](../../../processed-results/8gb-windows-laptop/native-request-pilot-005-review.json).
