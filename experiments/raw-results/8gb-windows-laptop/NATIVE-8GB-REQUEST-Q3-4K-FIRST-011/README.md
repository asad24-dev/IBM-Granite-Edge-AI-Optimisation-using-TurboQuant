# Q3/4K restart-first-use reference

On 13 December 2026, the pinned CPU runtime completed the fixed short and long
requests at 4,096 context tokens after Windows Restart. The launcher began
224.702 seconds after boot, on AC power with the Balanced power scheme recorded.
This is session 011's separate first-use reference, outside the three numbered
repetitions per model. File-cache state was not verified cold; normal native
warmup remained enabled.

The 13 native exports and original power-guard record are unchanged. Four
provenance files retain the executed planned manifest, pre-run schedule/protocol
and exact launcher source. `SHA256SUMS.txt` covers these 18 files, excluding this
README and the checksum list itself. The planned manifest's hash matches the
original guard record; the completed manifest is a separate updated record.

| Observation | Q3 / 4K |
| --- | ---: |
| Health readiness, seconds | 2.656 |
| Short input / predicted tokens | 11 / 82 |
| Short wall time, seconds | 7.065 |
| Long input / predicted tokens | 3,274 / 122 |
| Long prefill, seconds | 224.040 |
| Long generation, seconds | 20.871 |
| Long wall time, seconds | 244.949 |
| Long generation, tokens/second | 5.845 |
| Minimum sampled available RAM, GiB | 1.551 |

Both requests ended at EOS without truncation. Input counts matched the tokenizer
and long decode coverage was met within the 360-second deadline. CPU/F16 K/V,
eight threads, batch/microbatch 128, flash attention off and one slot were retained.
The log reports mapped tensors 1,480.00 MiB, CPU_REPACK 352.12 MiB, KV 32 MiB,
base recurrent state 73.79 MiB, compute 70.50 MiB and output 0.38 MiB, matching
the earlier Q3/4K observations at reported precision.

All 248 samples were retained; mean monotonic interval was 1.036 seconds and
maximum 1.664 seconds. No sampled 512 MiB stop or deadline occurred. The log
records two 73.794 MiB checkpoint creations with one intervening invalidation;
the long-input replacement was at 3,146 input tokens. Only one server PID was
sampled. The power request released, no native server remained at review, and
the filtered System-log query found no matching Kernel-Power 42/506/507 events
during the wrapper interval.

These observations do not measure time to first visible response, answer quality,
browser behaviour or full-app admission limits. Working set and private bytes
overlap and must not be added. See the
[completed manifest](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-REQUEST-Q3-4K-FIRST-011.run-manifest.json)
and [derived review](../../../processed-results/8gb-windows-laptop/native-q3-4k-first-011-review.json)
for process-memory snapshots, phase statistics and provenance.
