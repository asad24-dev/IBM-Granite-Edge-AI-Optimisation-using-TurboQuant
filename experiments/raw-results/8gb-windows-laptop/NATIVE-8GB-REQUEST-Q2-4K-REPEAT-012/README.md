# Q2/4K repetition 1

On 13 December 2026, Q2-4096 completed the fixed short and long requests
after Windows Restart. The awake launcher began 195.482 seconds after boot,
with AC power and the Balanced scheme recorded. This is repetition 1 of the
three planned Q2 observations. Normal engine warmup remained enabled; file-cache
state was not verified cold.

All 13 native exports and the original power-guard record are unchanged.
Four provenance files preserve the planned manifest, pre-run schedule/protocol
and exact launcher source. `SHA256SUMS.txt` covers these 18 files, excluding
this README and the checksum list. The preserved planned manifest hash matches
the original guard record; the completed manifest is an updated record.

| Observation | Q2 / 4K |
| --- | ---: |
| Health readiness, seconds | 1.829 |
| Short input / predicted tokens | 11 / 128 |
| Short wall time, seconds | 10.759 |
| Long input / predicted tokens | 3,274 / 128 |
| Long prefill, seconds | 180.927 |
| Long generation, seconds | 17.735 |
| Long wall time, seconds | 198.746 |
| Long generation, tokens/second | 7.218 |
| After-load working set / private bytes, MiB | 1,328.34 / 301.06 |
| After-long working set / private bytes, MiB | 1,472.33 / 402.50 |
| Minimum sampled available RAM, GiB | 1.927 |

Both outputs reached the 128-token cap; neither was flagged truncated. Input
counts matched the tokenizer and long decode coverage was met within the
360-second deadline. Effective context 4,096, CPU/F16 K/V, eight threads,
batch/microbatch 128, flash attention off and one slot were retained.

Reported allocations matched the earlier Q2/4K observations: mapped weights
1,166.03 MiB, KV 32 MiB, base recurrent state 73.79 MiB, compute 70.50 MiB and
output 0.38 MiB. REPACK was not reported; this is not a measured zero.
The log records two 73.794 MiB checkpoint creations with one intervening
invalidation; the long-input replacement was at 3,146 input tokens.

All 208 samples were retained, with mean monotonic interval 1.028 seconds and
maximum 1.098 seconds. No deadline or sampled low-memory stop occurred. One
server PID was sampled, the power request released and no native server remained
at review. The filtered System-log query found no matching Kernel-Power
42/506/507 events during the wrapper interval.

Two Q2 repetitions are still planned. This record alone does not establish
repeatability, answer quality, browser support or full-app admission limits.
Working set and private bytes overlap and must not be added. See the
[completed manifest](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-REQUEST-Q2-4K-REPEAT-012.run-manifest.json)
and [derived review](../../../processed-results/8gb-windows-laptop/native-q2-4k-repeat-012-review.json).
