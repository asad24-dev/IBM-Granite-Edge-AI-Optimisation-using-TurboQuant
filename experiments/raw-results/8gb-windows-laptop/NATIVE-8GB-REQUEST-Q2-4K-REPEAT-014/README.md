# Q2/4K repetition 2

On 13 December 2026, Q2-4096 completed both fixed requests after Windows
Restart. The awake launcher began 280.417 seconds after boot, with AC power
and the Balanced scheme recorded. This is Q2 repetition 2 of 3. Normal engine
warmup remained enabled and file-cache state was not verified cold.

All 13 native exports and the original power-guard record are unchanged.
Four provenance files retain the planned manifest, pre-run schedule/protocol
and exact launcher source. `SHA256SUMS.txt` covers these 18 files, excluding
this README and the checksum list. The planned manifest hash matches the guard;
the completed manifest is an updated record.

| Observation | Q2 / 4K |
| --- | ---: |
| Health readiness, seconds | 1.834 |
| Short input / predicted tokens | 11 / 128 |
| Short wall time, seconds | 10.462 |
| Long input / predicted tokens | 3,274 / 128 |
| Long prefill, seconds | 187.436 |
| Long generation, seconds | 17.507 |
| Long wall time, seconds | 204.996 |
| Long generation, tokens/second | 7.312 |
| After-load working set / private bytes, MiB | 1,328.25 / 300.67 |
| After-long working set / private bytes, MiB | 1,472.20 / 402.02 |
| Minimum sampled available RAM, GiB | 1.912 |

Both outputs reached the 128-token cap without a truncation flag. Input counts
matched the tokenizer and long decode coverage was met within the 360-second
deadline. Effective context 4,096, CPU/F16 K/V, eight threads, batch/microbatch
128, flash attention off and one slot matched the protocol.

Reported buffers matched the earlier Q2/4K runs: mapped weights 1,166.03 MiB,
KV 32 MiB, base recurrent state 73.79 MiB, compute 70.50 MiB and output
0.38 MiB. REPACK was not reported; this is not a measured zero. Two 73.794 MiB
checkpoint creations were separated by one invalidation. The long-input
replacement occurred at 3,146 input tokens.

All 213 samples were retained, with mean monotonic interval 1.032 seconds and
maximum 1.129 seconds. No deadline or sampled low-memory stop occurred. One
server PID was sampled, the power request released and no native server remained
at review. The filtered System-log query found no matching Kernel-Power
42/506/507 events during the wrapper interval.

One Q2 repetition remains planned. This record does not establish a three-run
range, answer quality, browser behaviour or full-app admission limits. Working
set and private bytes overlap and must not be added. See the
[completed manifest](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-REQUEST-Q2-4K-REPEAT-014.run-manifest.json)
and [derived review](../../../processed-results/8gb-windows-laptop/native-q2-4k-repeat-014-review.json).
