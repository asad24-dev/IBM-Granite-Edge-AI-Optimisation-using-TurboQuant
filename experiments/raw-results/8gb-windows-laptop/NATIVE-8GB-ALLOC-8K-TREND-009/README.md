# Q2 and Q3 native 8K startup trend check

On 12 December 2026, Q2-8192 and Q3-8192 completed startup in that order
using the frozen E2A87587 diagnostic and the staged 1.0.5.2 CPU runtime.
The session began 236.660 seconds after Windows boot. Effective context
was 8,192, F16 K/V, eight threads, batch/microbatch 128, flash attention off
and one slot. Each command was derived from its model's captured 4K profile.

All 15 original exports are preserved unchanged. `SHA256SUMS.txt` covers the
three session-level files and six files per profile. The command, raw logs,
allocation lines, samples and summary remain together in each profile folder.

| Native buffer, MiB | Q2 / 8K | Q3 / 8K |
| --- | ---: | ---: |
| Mapped model tensors | 1,166.03 | 1,480.00 |
| CPU_REPACK | Not reported | 352.12 |
| Attention KV | 64.00 | 64.00 |
| Base recurrent state | 73.79 | 73.79 |
| Compute | 136.50 | 136.50 |
| Output | 0.38 | 0.38 |

The predeclared 64 MiB KV and 73.79296875 MiB base-state calculations
match the logs at their reported precision. The compute extrapolation of
136.5 MiB also matches both 8K observations. Relative to the earlier 4K
logs, KV increased by 32 MiB and compute by 66 MiB, for a 98 MiB increase
in those two reported allocations. Other reported startup buffers were
unchanged. Missing Q2 REPACK reporting is not evidence of a measured zero.

Health readiness was recorded after 1.998 seconds for Q2 and 2.633 seconds
for Q3. After-load working sets were 1,360.56 and 2,026.70 MiB respectively;
private bytes were 399.64 and 752.78 MiB. These process measures overlap
and must not be added to each other or to the native buffer sizes.

Q2 retained three memory snapshots and Q3 four. Minimum sampled available
RAM was 1.960 GiB for Q2 and 1.411 GiB for Q3. No deadline or sampled
512 MiB stop occurred; no native server remained at review. Such short
sampling sequences do not establish the true instantaneous memory peak.

Normal native warmup ran, but no completion requests were sent. Prompt
settings appearing in the environment are unused defaults in startup-only
mode. File-cache state was not verified cold, and the second profile ran
after the first within the same boot. This is one startup observation per
profile, not an 8K chat, repeated stability or minimum-RAM result.

See the [completed manifest](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-ALLOC-8K-TREND-009.run-manifest.json),
[derived review](../../../processed-results/8gb-windows-laptop/native-8k-startup-009-review.json)
and [comparison](../../../processed-results/8gb-windows-laptop/native-estimator-comparison/README.md).
The next gate is the separately planned 8K request-time session 010.
