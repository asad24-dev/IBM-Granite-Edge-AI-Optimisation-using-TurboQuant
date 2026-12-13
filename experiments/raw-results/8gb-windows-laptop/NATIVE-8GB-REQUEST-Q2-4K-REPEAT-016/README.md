# Q2/4K repetition 3

On 13 December 2026, Q2-4096 completed both fixed requests after Windows
Restart. The awake launcher began 393.203 seconds after boot, with AC power
and the Balanced scheme recorded. This completes the three planned Q2
repetitions. Normal engine warmup remained enabled; file-cache state was not
verified cold.

All 13 native exports and the original power-guard record are unchanged.
Four provenance files retain the planned manifest, pre-run schedule/protocol
and exact launcher source. `SHA256SUMS.txt` covers these 18 files, excluding
this README and the checksum list. The planned manifest hash matches the guard;
the completed manifest is an updated record.

| Observation | Q2 / 4K |
| --- | ---: |
| Health readiness, seconds | 1.660 |
| Short input / predicted tokens | 11 / 128 |
| Short wall time, seconds | 9.197 |
| Long input / predicted tokens | 3,274 / 128 |
| Long prefill, seconds | 185.376 |
| Long generation, seconds | 17.579 |
| Long wall time, seconds | 202.970 |
| Long generation, tokens/second | 7.281 |
| After-load working set / private bytes, MiB | 1,328.20 / 300.87 |
| After-long working set / private bytes, MiB | 1,479.83 / 402.49 |
| Minimum sampled available RAM, GiB | 1.832 |

Both outputs reached the 128-token cap without a truncation flag. Input counts
matched the tokenizer and long decode coverage was met within the 360-second
deadline. Effective context 4,096, CPU/F16 K/V, eight threads, batch/microbatch
128, flash attention off and one slot matched the protocol.

Reported buffers matched the earlier Q2/4K runs: mapped weights 1,166.03 MiB,
KV 32 MiB, base recurrent state 73.79 MiB, compute 70.50 MiB and output
0.38 MiB. REPACK was not reported; this is not a measured zero. Two 73.794 MiB
checkpoint creations were separated by one invalidation. The long-input
replacement occurred at 3,146 input tokens.

All 210 samples were retained, with mean monotonic interval 1.028 seconds and
maximum 1.096 seconds. No deadline or sampled low-memory stop occurred. One
server PID was sampled, the power request released and no native server remained
at review. The filtered System-log query found no matching Kernel-Power
42/506/507 events during the wrapper interval.

The pooled comparison follows completion of the Q3 group. This record does not
establish answer quality, browser behaviour or full-app admission limits. Working
set and private bytes overlap and must not be added. See the
[completed manifest](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-REQUEST-Q2-4K-REPEAT-016.run-manifest.json)
and [derived review](../../../processed-results/8gb-windows-laptop/native-q2-4k-repeat-016-review.json).
