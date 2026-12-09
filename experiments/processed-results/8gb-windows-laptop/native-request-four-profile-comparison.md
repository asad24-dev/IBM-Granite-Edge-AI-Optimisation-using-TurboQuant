# Initial four-profile native request comparison

On 9 December 2026, one native request run completed for each profile below.
All used the same E2A87587 diagnostic revision, pinned CPU runtime, F16 K/V,
eight threads, batch/microbatch 128, flash attention off, one slot, temperature
0 and seed 42. The synthetic explanation task and output caps were fixed;
long input length scaled to approximately 80% of the configured context.

Sources:

- [Q2/2K pilot 005](../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-REQUEST-PILOT-005.run-manifest.json).
- [Q2/4K check 006](../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-REQUEST-Q2-4K-006.run-manifest.json).
- [Q3/2K check 007](../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-REQUEST-Q3-2K-007.run-manifest.json).
- [Q3/4K check 008](../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-REQUEST-Q3-4K-008.run-manifest.json).

## Request results

| Profile | Long input | Predicted output | Prefill, seconds | Generation, seconds | Request wall time, seconds | Native generation tokens/second | Stop |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| Q2 / 2K | 1,635 | 128 | 91.981 | 18.844 | 110.851 | 6.793 | limit |
| Q2 / 4K | 3,274 | 128 | 176.129 | 12.021 | 188.213 | 10.648 | limit |
| Q3 / 2K | 1,635 | 90 | 107.200 | 14.483 | 121.743 | 6.214 | eos |
| Q3 / 4K | 3,274 | 122 | 221.398 | 15.095 | 236.523 | 8.082 | eos |

All input counts matched the tokenizer. Every long request exceeded the
declared 32-predicted-token coverage minimum. No response was marked
truncated. The common short input contained 11 tokens in every profile;
short predicted output was 128 tokens for Q2 and 82 for Q3. Short request
wall times were 11.816, 10.405, 7.123 and 7.606 seconds respectively.

EOS before a cap is an observed termination outcome, not insufficient
coverage when the minimum was reached. Capped Q2 outputs do not establish
natural answer completion. Answer text, correctness and instruction following
were not assessed.

One run per profile is insufficient for a speed ranking. Output lengths
differ, file-cache state was not verified cold, and background activity can
affect rates. In particular, the observed higher generation rates at 4K do
not establish that configuring more context improves performance. Both
context and long-input length increase in the within-quantisation comparisons.

## Process memory

| Profile | After-load working set, MiB | After-long working set, MiB | After-load private bytes, MiB | After-long private bytes, MiB | Minimum sampled available RAM, GiB |
| --- | ---: | ---: | ---: | ---: | ---: |
| Q2 / 2K | 1,310.90 | 1,421.52 | 251.46 | 341.30 | 1.523 |
| Q2 / 4K | 1,328.02 | 1,479.57 | 300.74 | 402.23 | 1.832 |
| Q3 / 2K | 1,976.99 | 2,093.84 | 604.97 | 694.66 | 1.483 |
| Q3 / 4K | 1,994.48 | 2,145.78 | 654.36 | 755.77 | 1.368 |

The columns measure different quantities and are not added as physical
allocations. Available memory reflects the whole system; the higher minimum
in Q2/4K does not show that it used less memory than Q2/2K. Starting RAM
and background changes are retained in each raw environment and sample set.

Within-run after-load to after-long private-byte growth was 89.84, 101.49,
89.69 and 101.41 MiB in table order. The corresponding working-set differences
were 110.61, 151.55, 116.85 and 151.30 MiB. These differences do not identify
individual allocation causes or guarantee future conversation peaks.

## Native allocations and checkpoint evidence

All request runs reproduced the matching startup allocations in
[session 003](native-startup-allocation-comparison.md):

| Profile | Mapped tensors, MiB | REPACK, MiB | KV, MiB | Base recurrent, MiB | Compute, MiB | Output, MiB |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Q2 / 2K | 1,166.03 | Not reported | 16 | 73.79 | 37.50 | 0.38 |
| Q2 / 4K | 1,166.03 | Not reported | 32 | 73.79 | 70.50 | 0.38 |
| Q3 / 2K | 1,480.00 | 352.12 | 16 | 73.79 | 37.50 | 0.38 |
| Q3 / 4K | 1,480.00 | 352.12 | 32 | 73.79 | 70.50 | 0.38 |

The evidence supports a four-attention-layer F16 KV calculation: 16 MiB
at 2K and 32 MiB at 4K. Compute contributes an additional 33 MiB at 4K, so
the reported startup-buffer increase is 49 MiB. Q3 additionally reports a
352.12 MiB REPACK weight buffer; file size or KV alone would miss that cost.
Base recurrent state remains a separate 73.79 MiB buffer.

Every run logged a 73.794 MiB short-request checkpoint, invalidation before
the long request and a replacement near the end of long prefill. The
configured maximum of 32 is not an observed allocation of 32 copies.
Independent requests do not establish accumulated-chat checkpoint growth.

## Provenance and limits

The [CSV](native-request-four-profile-comparison.csv) selects named fields
from each unchanged `summary.json`, `short-timings.json` and
`long-timings.json`, retaining their source paths and SHA-256 values. Native
milliseconds are divided by 1,000 for seconds; bytes by 1,048,576 for MiB or
1,073,741,824 for GiB. Growth subtracts each run's own after-load snapshot
from its after-long snapshot. No rates were averaged across unlike outputs.

Sample counts were 123, 197, 130 and 240. Maximum monotonic intervals were
1.303, 1.091, 1.690 and 1.752 seconds respectively; forced snapshots can be
closer together. No run crossed the sampled 512 MiB floor or its request
deadline, but brief peaks can be missed. Cleanup was checked after each run.

This completes the initial native allocation/request observations. It does
not complete the three-session app matrix or establish a deployment limit.
Before calibrating an app admission policy, retain separate allowances and
measurements for the packaged UI/workers, session overlap, accumulated
conversations, background workload and variability. The native evidence can
now be compared with the existing estimator's component assumptions.
