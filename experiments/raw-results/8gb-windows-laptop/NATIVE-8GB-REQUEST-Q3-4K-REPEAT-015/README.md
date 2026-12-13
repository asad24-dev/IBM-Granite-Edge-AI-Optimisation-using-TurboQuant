# Q3/4K repetition 2

On 13 December 2026, Q3-4096 completed both fixed requests after Windows
Restart. The awake launcher began 535.027 seconds after boot, with AC power
and the Balanced scheme recorded. This is Q3 repetition 2 of 3. Normal engine
warmup remained enabled and file-cache state was not verified cold.

All 13 native exports and the original power-guard record are unchanged.
Four provenance files retain the planned manifest, pre-run schedule/protocol
and exact launcher source. `SHA256SUMS.txt` covers these 18 files, excluding
this README and the checksum list. The planned manifest hash matches the guard;
the completed manifest is an updated record.

| Observation | Q3 / 4K |
| --- | ---: |
| Health readiness, seconds | 2.569 |
| Short input / predicted tokens | 11 / 82 |
| Short wall time, seconds | 7.034 |
| Long input / predicted tokens | 3,274 / 122 |
| Long prefill, seconds | 215.727 |
| Long generation, seconds | 14.982 |
| Long wall time, seconds | 230.732 |
| Long generation, tokens/second | 8.143 |
| After-load working set / private bytes, MiB | 1,994.23 / 654.26 |
| After-long working set / private bytes, MiB | 2,145.66 / 756.11 |
| Minimum sampled available RAM, GiB | 1.540 |

Both outputs ended at EOS without truncation. Input counts matched the tokenizer
and long decode coverage was met within the 360-second deadline. Effective
context 4,096, CPU/F16 K/V, eight threads, batch/microbatch 128, flash attention
off and one slot matched the protocol.

All six allocation fields matched the earlier Q3/4K observations at reported
precision: mapped weights 1,480.00 MiB, CPU_REPACK 352.12 MiB, KV 32 MiB,
base recurrent state 73.79 MiB, compute 70.50 MiB and output 0.38 MiB.
Two 73.794 MiB checkpoint creations were separated by one invalidation. The
long-input replacement occurred at 3,146 input tokens.

All 234 samples were retained, with mean monotonic interval 1.037 seconds and
maximum 1.555 seconds. No deadline or sampled low-memory stop occurred. One
server PID was sampled, the power request released and no native server remained
at review. The filtered System-log query found no matching Kernel-Power
42/506/507 events during the wrapper interval.

One numbered Q3 repetition remains planned. Reference 011 remains separate
from this three-run group. This record does not establish a three-run range,
answer quality, browser behaviour or full-app admission limits. Working set and
private bytes overlap and must not be added. See the
[completed manifest](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-REQUEST-Q3-4K-REPEAT-015.run-manifest.json)
and [derived review](../../../processed-results/8gb-windows-laptop/native-q3-4k-repeat-015-review.json).
