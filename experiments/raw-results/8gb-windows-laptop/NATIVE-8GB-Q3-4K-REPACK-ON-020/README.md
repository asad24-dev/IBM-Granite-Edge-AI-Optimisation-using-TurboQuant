# NATIVE-8GB-Q3-4K-REPACK-ON-020

13 December 2026, 19:48:00–19:52:24 UTC. Q3_K_M, 4K, pinned CPU engine,
F16 K/V, eight threads and batch/microbatch 128, with explicit `--repack`.
Windows Restart, AC and Balanced power scheme were recorded. Completed.

The short plain-completion request evaluated 11 tokens and produced 82 tokens
in 7.381 seconds wall time. The long notes-explanation input evaluated 3,274
tokens and produced 122 in 251.516 seconds, comprising 230.642 seconds engine
prefill and 20.835 seconds generation. Both responses were nonempty, stopped
at EOS and were not truncated. Long decode coverage was met.

The reported REPACK allocation was 352.12 MiB, agreeing with the source/tensor
prediction of 352.125 MiB within printed rounding. Mapped weights 1,480 MiB,
KV 32 MiB, recurrent state 73.79 MiB, compute 70.50 MiB and output 0.38 MiB
were reported. Named buffers are not a complete resident-memory total.

Health readiness: 2.607 seconds. There were 254 samples, maximum interval
1.661 seconds; minimum available RAM was 1.403 GiB. No memory-floor/deadline
stop occurred. Resource cleanup and power-request release succeeded, and no
model server remained at review.

SHA256SUMS.txt covers 18 unchanged originals: native/session exports, power
record and six provenance inputs. The pre-run manifest and executed source
match the hashes in the power record. Known local model/runtime paths remain
in the originals; no model weights or executables are included.

This is the enabled half of an initial on/off pilot. Run 021 must be reviewed
before drawing a memory-saving or speed trade-off conclusion. It is not a
full-app, output-quality or repeatability result.
