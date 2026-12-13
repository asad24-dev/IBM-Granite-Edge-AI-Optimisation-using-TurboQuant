# Q3/4K repetition 1

On 13 December 2026, Q3-4096 completed the fixed short and long requests
after Windows Restart. The awake launcher began 212.177 seconds after boot,
with AC power and the Balanced scheme recorded. This is repetition 1 of the
three planned Q3 observations. Normal engine warmup remained enabled; file-cache
state was not verified cold.

All 13 native exports and the original power-guard record are unchanged.
Four provenance files preserve the planned manifest, pre-run schedule/protocol
and exact launcher source. `SHA256SUMS.txt` covers these 18 files, excluding
this README and the checksum list. The preserved planned manifest hash matches
the original guard record; the completed manifest is an updated record.

| Observation | Q3 / 4K |
| --- | ---: |
| Health readiness, seconds | 2.647 |
| Short input / predicted tokens | 11 / 82 |
| Short wall time, seconds | 8.513 |
| Long input / predicted tokens | 3,274 / 122 |
| Long prefill, seconds | 230.915 |
| Long generation, seconds | 20.681 |
| Long wall time, seconds | 251.673 |
| Long generation, tokens/second | 5.899 |
| After-load working set / private bytes, MiB | 1,994.16 / 654.36 |
| After-long working set / private bytes, MiB | 2,138.89 / 756.97 |
| Minimum sampled available RAM, GiB | 1.531 |

Both requests ended at EOS without truncation. Input counts matched the tokenizer
and long decode coverage was met within the 360-second deadline. Effective
context 4,096, CPU/F16 K/V, eight threads, batch/microbatch 128, flash attention
off and one slot matched the declared protocol.

All six allocation fields matched the earlier Q3/4K observations at reported
precision: mapped weights 1,480.00 MiB, CPU_REPACK 352.12 MiB, KV 32 MiB,
base recurrent state 73.79 MiB, compute 70.50 MiB and output 0.38 MiB.
The log records two 73.794 MiB checkpoint creations with one intervening
invalidation; the long-input replacement was at 3,146 input tokens.

All 257 samples were retained, with mean monotonic interval 1.032 seconds and
maximum 1.681 seconds. No deadline or sampled low-memory stop occurred. One
server PID was sampled, the power request released and no native server remained
at review. The filtered System-log query found no matching Kernel-Power
42/506/507 events during the wrapper interval.

Two numbered Q3 repetitions remain planned. Session 011 is a separate first-use
reference and is not pooled with this cohort. This single repetition does not
establish stability, answer quality, browser behaviour or full-app admission
limits. Working set and private bytes overlap and must not be added. See the
[completed manifest](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-REQUEST-Q3-4K-REPEAT-013.run-manifest.json)
and [derived review](../../../processed-results/8gb-windows-laptop/native-q3-4k-repeat-013-review.json).
