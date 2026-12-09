# Four-profile native startup allocation comparison

On 9 December 2026, Q2/2K, Q2/4K, Q3/2K and Q3/4K completed in that order
using the existing 1.0.5.2 CPU runtime and frozen diagnostic script. This
was startup-only: normal internal warmup ran, but no user prompts were sent.

All 27 original files are copied unchanged from the local result folder.
`SHA256SUMS.txt` covers the three session-level exports and six files per
profile. `environment.json` records boot time, runtime identity and the
executed script hash. Each profile retains its command, native logs,
allocation lines, samples and original summary.

All four automatic allocation fields agree with the native logs. Q3 also
reports a 352.12 MiB `CPU_REPACK` model buffer, and every profile reports a
0.38 MiB output buffer. These two fields are absent from the original
automatic summary and are included separately in the reviewed manifest
and comparison. No original summary was rewritten to add them.

The 2K-to-4K difference was 16 MiB in KV and 33 MiB in compute, with the
base recurrent buffer staying at 73.79 MiB. The comparison records those
native buffer allocations separately from working set and private memory.
It does not establish minimum RAM or generation-time peaks.

The script recorded two or three snapshots per profile. File-cache state
was not verified cold; startup durations are descriptive. The sequence
finished normally and no native server remained at review.

See the [completed manifest](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-ALLOC-STARTUP-003.run-manifest.json)
and [allocation comparison](../../../processed-results/8gb-windows-laptop/native-startup-allocation-comparison.md).
