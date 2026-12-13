# NATIVE-8GB-Q3-4K-REPACK-OFF-021

13 December 2026, 20:00:50–20:05:26 UTC. Q3_K_M/4K, pinned CPU engine,
F16 K/V, eight threads, batch/microbatch 128 and explicit `--no-repack`.
Windows Restart, AC and Balanced power scheme were recorded. Completed.

The 11-token short input produced 76 tokens in 9.687 seconds. The 3,274-token
long input produced 110 in 264.217 seconds, comprising 245.894 seconds engine
prefill and 18.304 seconds generation. Both responses were nonempty, ended
at EOS and were not truncated; long decode coverage was met.

No REPACK buffer was reported: retain that field as null, not measured zero.
Mapped weights 1,480 MiB, KV 32 MiB, recurrent state 73.79 MiB, compute
70.50 MiB and output 0.38 MiB matched the enabled reference. There were 269
samples, maximum interval 1.705 seconds and minimum available RAM 1.665 GiB.
No memory-floor or deadline stop occurred. Cleanup and power-request release
succeeded; no server remained at review.

Eighteen unchanged originals are covered by SHA256SUMS.txt, including the
executed source and original planned manifest matching the power-record hashes.
Known local model/runtime paths are retained. No weights or executables are
included. This is one disabled condition, not a repeated trade-off estimate.
