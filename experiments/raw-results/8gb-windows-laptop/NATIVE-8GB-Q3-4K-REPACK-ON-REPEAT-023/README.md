# NATIVE-8GB-Q3-4K-REPACK-ON-REPEAT-023

13 December 2026, 20:31:05–20:35:16 UTC. Pair 1, position 2, REPACK on.
Q3/4K, pinned CPU engine, F16 K/V, eight threads, batch/microbatch 128 and
explicit `--repack`. Windows Restart, AC and Balanced scheme were recorded.
Outcome: completed.

Short request: 11 input tokens, 82 predicted, 8.027 seconds wall time. Long:
3,274 input tokens, 122 predicted, 237.645 seconds wall time, with 222.553
seconds engine prefill and 15.058 seconds generation. Both outputs were
nonempty, ended at EOS and were not truncated; decode coverage was met.

REPACK 352.12 MiB matched the 352.125 MiB prediction within rounding. Other
named buffers matched Q3/4K. Across 241 samples, minimum available RAM was
1.377 GiB and maximum interval 1.668 seconds. No memory/deadline stop.
Cleanup and power-request release succeeded; no server remained at review.

Eighteen unchanged originals are covered by SHA256SUMS.txt. Pre-run manifest
and executed source match power-record hashes. Known local paths remain;
no weights or executable binaries are included. Parsed prompt definitions
match 022 exactly; command arguments differ only by REPACK flag and port.
Pair 1 is complete; the remaining pairs are needed before pooled interpretation.
