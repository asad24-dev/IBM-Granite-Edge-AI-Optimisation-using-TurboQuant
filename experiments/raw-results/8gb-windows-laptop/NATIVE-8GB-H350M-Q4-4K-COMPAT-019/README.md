# NATIVE-8GB-H350M-Q4-4K-COMPAT-019

13 December 2026, 16:27:40–16:27:43 UTC. Official H 350M Q4_K_M, 4K context,
pinned CPU engine, F16 K/V, eight threads, batch/microbatch 128 and one slot.
Windows Restart, AC and Balanced scheme were recorded. Outcome: completed.

The user-only chat input counted/evaluated 41 tokens and produced 63 tokens
with nonempty text and normal stop, without truncation. Request wall time was
1.138 seconds; engine prefill/generation were 121.827/992.151 ms, with reported
generation 63.498 tokens/s. Health readiness was 0.924 seconds; this is not full
application startup time. Answer text was not retained or scored.

Named buffers: mapped weights 208.31 MiB, REPACK 127.33 MiB, KV 16 MiB,
base recurrent state 21.57 MiB, compute 27.75 MiB and output 0.38 MiB.
KV/base state matched independent predictions within native log rounding.
A 21.575 MiB request checkpoint was also reported. Startup buffer reports
do not account for every allocation or equal a total resident-memory measure.

Five samples, maximum interval 1.069 seconds; minimum available RAM 2.732 GiB.
No memory-floor/deadline stop. Cleanup and power-request release succeeded;
no model server remained at review. Short sampling coverage can miss peaks.

SHA256SUMS.txt covers 18 unchanged originals: nine native/session files,
the power record and eight provenance inputs, including executed source and
the pre-run manifest. Known local runtime/model paths remain in originals.
No weights or executables are included. This is one native compatibility check,
not answer-quality, full-app, browser-workload or repeatability validation.
