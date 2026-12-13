# Q3/4K repetition 3

On 13 December 2026, Q3-4096 completed both fixed requests after Windows
Restart. The awake launcher began 269.094 seconds after boot, with AC power
and the Balanced scheme recorded. This completes the three numbered Q3
repetitions and the six-run cohort. First-use reference 011 remains separate.
Normal engine warmup remained enabled; file-cache state was not verified cold.

All 13 native exports and the original power-guard record are unchanged.
Four provenance files retain the planned manifest, pre-run schedule/protocol
and exact launcher source. `SHA256SUMS.txt` covers these 18 files, excluding
this README and the checksum list. The planned manifest hash matches the guard;
the completed manifest is an updated record.

| Observation | Q3 / 4K |
| --- | ---: |
| Health readiness, seconds | 2.584 |
| Short input / predicted tokens | 11 / 82 |
| Short wall time, seconds | 8.126 |
| Long input / predicted tokens | 3,274 / 122 |
| Long prefill, seconds | 233.154 |
| Long generation, seconds | 20.800 |
| Long wall time, seconds | 253.989 |
| Long generation, tokens/second | 5.865 |
| After-load working set / private bytes, MiB | 1,994.24 / 654.37 |
| After-long working set / private bytes, MiB | 2,138.06 / 755.80 |
| Minimum sampled available RAM, GiB | 1.450 |

Both outputs ended at EOS without truncation. Input counts matched the tokenizer
and long decode coverage was met within the 360-second deadline. Effective
context 4,096, CPU/F16 K/V, eight threads, batch/microbatch 128, flash attention
off and one slot matched the protocol.

All six allocation fields matched the Q3/4K reference at reported precision:
mapped weights 1,480.00 MiB, CPU_REPACK 352.12 MiB, KV 32 MiB, base recurrent
state 73.79 MiB, compute 70.50 MiB and output 0.38 MiB. Two 73.794 MiB
checkpoint creations were separated by one invalidation. The long-input
replacement occurred at 3,146 input tokens.

All 258 samples were retained, with mean monotonic interval 1.036 seconds and
maximum 1.586 seconds. No deadline or sampled low-memory stop occurred. One
server PID was sampled, the power request released and no native server remained
at review. The filtered System-log query found no matching Kernel-Power
42/506/507 events during the wrapper interval.

See the [completed manifest](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-REQUEST-Q3-4K-REPEAT-017.run-manifest.json),
[derived review](../../../processed-results/8gb-windows-laptop/native-q3-4k-repeat-017-review.json)
and [three-run comparison](../../../processed-results/8gb-windows-laptop/native-4k-repetition-comparison/README.md).
These are native-engine observations; they do not establish full-app admission,
browser usability, answer quality or long-term reliability. Working set and
private bytes overlap and must not be added.
