# Q2 native request profile comparison

Sources are [Q2/2K pilot 005](../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-REQUEST-PILOT-005.run-manifest.json)
and [Q2/4K check 006](../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-REQUEST-Q2-4K-006.run-manifest.json).
Both used the same E2A87587 diagnostic revision, Q2_K model, CPU/F16 settings,
eight threads, batch/microbatch 128, flash attention off and one slot.

The synthetic task and 128-token output caps match. Configured context and
long-input length both increase, so these are complete-profile observations
rather than an isolated causal context-setting experiment. Neither includes
the packaged UI or browser workload.

## Requests and process observations

| Observation | Q2 / 2K | Q2 / 4K |
| --- | ---: | ---: |
| Long input tokens | 1,635 | 3,274 |
| Long predicted tokens | 128 | 128 |
| Long request wall seconds | 110.851 | 188.213 |
| Native long generation tokens/second | 6.793 | 10.648 |
| After-load working set, MiB | 1,310.90 | 1,328.02 |
| After-load private bytes, MiB | 251.46 | 300.74 |
| After-long working set, MiB | 1,421.52 | 1,479.57 |
| After-long private bytes, MiB | 341.30 | 402.23 |
| Minimum sampled available RAM, GiB | 1.523 | 1.832 |
| Decode coverage | Met | Met |

Both short requests also used the same 11-token input and generated 128
tokens. Their wall times were 11.816 and 10.405 seconds respectively.
All four responses stopped at their configured output caps, with
`truncated=false`. Quality and natural answer completion were not assessed.

The higher recorded generation rate in the 4K run is a single-run observation,
not evidence that configured context improves speed. Available-memory minima
are whole-system observations under different background conditions, not
model-only measurements. Separate runs and unverified cache states prevent
a controlled cold-load timing comparison.

## Allocations and request growth

The measured native startup-buffer difference remains 49 MiB: 16 MiB more
KV and 33 MiB more compute at 4K. Base recurrent allocation stayed at
73.79 MiB; mapped weights and output allocation stayed unchanged. REPACK
was not reported for either Q2 profile.

Within each run, after-load to after-long growth was:

| Process measure, MiB | Q2 / 2K | Q2 / 4K |
| --- | ---: | ---: |
| Working set difference | 110.61 | 151.55 |
| Private bytes difference | 89.84 | 101.49 |

These differences do not identify individual allocation causes, and working
set and private bytes are not added together. Each run logged a 73.794 MiB
checkpoint for the short request, invalidation before the long request and
one replacement. This does not establish accumulated-conversation growth.

## Processing and use

The [CSV](native-q2-request-profile-comparison.csv) selects the named fields
from the two original `summary.json` records and retains their source paths
and SHA-256 values. Table memory values divide bytes by 1,048,576 for MiB or
1,073,741,824 for GiB. Within-run growth subtracts each after-load snapshot
from its own after-long snapshot. Timings/rates are retained from native and
client records, not fitted or averaged across the two runs.

Both bounded Q2 request profiles now have initial native measurements. Q3
request profiles, repeated runs and packaged-app/browser measurements are
still needed before estimating a student-facing operating envelope.
