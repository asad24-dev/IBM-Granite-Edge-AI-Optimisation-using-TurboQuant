# NATIVE-8GB-Q3-4K-REPACK-OFF-REPEAT-022

13 December 2026, 20:16:35–20:21:09 UTC. Pair 1, position 1, REPACK off.
Q3/4K, pinned CPU engine, F16 K/V, eight threads, batch/microbatch 128 and
explicit `--no-repack`. Windows Restart, AC and Balanced scheme were recorded.
Outcome: completed.

Short input: 11 tokens, 76 predicted, 8.907 seconds wall time. Long input:
3,274 tokens, 110 predicted, 261.208 seconds wall time, with 242.982 seconds
engine prefill and 18.182 seconds generation. Both were nonempty, stopped at
EOS and were not truncated. Long decode coverage was met.

No REPACK buffer was reported. KV 32 MiB, recurrent state 73.79 MiB and other
named buffers matched the expected Q3/4K values. After-load server private
bytes were 301.168 MiB. Across 264 samples, minimum available RAM was
1.701 GiB and maximum interval 1.317 seconds. No memory/deadline stop occurred.
Cleanup and power-request release succeeded; no server remained at review.

Eighteen unchanged originals are covered by SHA256SUMS.txt, including executed
source, pre-run manifest, protocol, schedule, preparation and argument capture.
Known local model/runtime paths are retained; no weights or executables are
included. Pair 1 is incomplete until 023 is reviewed. No pooled result or
memory/speed trade-off conclusion is drawn from this record alone.
