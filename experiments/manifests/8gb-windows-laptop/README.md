# 8 GB Windows laptop campaign

The [smaller-model checks](../../protocols/8gb-windows-laptop/native-small-model-compatibility.md)
018 (H 1B Q4_K_M/4K) completed startup and one user-only chat request. Its
manifest and checksummed raw record preserve the observed result. Check 019
(H 350M Q4_K_M/4K) also completed with the same chat method after another
Windows Restart. Both observed KV/base-state allocations matched predictions;
neither record establishes full-app compatibility or repeated stability.

This folder contains the new physical-device campaign for the Lenovo 82QC with
8 GB installed RAM. It is separate from the frozen route campaigns and does
not reuse their test or run identifiers.

The campaign's scope, identifiers, evidence rules and decision gates are in
the [8 GB Windows Laptop Campaign Definition](../../../docs/planning/8GB-Windows-Laptop-Campaign-Definition-v1.md).

The human-readable running record is
[`docs/testing/8GB-Laptop-Test-Log.md`](../../../docs/testing/8GB-Laptop-Test-Log.md).
Structured manifests record the environment and each observed execution. Raw
evidence must be retained without overwriting earlier failed, blocked, or
inconclusive attempts.

## Identifiers

The [native 4K repetition cohort](../../protocols/8gb-windows-laptop/native-4k-repetitions.md)
has seven sessions. Separate Q3 restart-first-use reference
[011](runs/NATIVE-8GB-REQUEST-Q3-4K-FIRST-011.run-manifest.json) completed on
13 December 2026. Numbered repetitions completed that day are Q2
[012](runs/NATIVE-8GB-REQUEST-Q2-4K-REPEAT-012.run-manifest.json),
[014](runs/NATIVE-8GB-REQUEST-Q2-4K-REPEAT-014.run-manifest.json) and
[016](runs/NATIVE-8GB-REQUEST-Q2-4K-REPEAT-016.run-manifest.json), and Q3
[013](runs/NATIVE-8GB-REQUEST-Q3-4K-REPEAT-013.run-manifest.json),
[015](runs/NATIVE-8GB-REQUEST-Q3-4K-REPEAT-015.run-manifest.json) and
[017](runs/NATIVE-8GB-REQUEST-Q3-4K-REPEAT-017.run-manifest.json).
All six numbered attempts completed and met the comparison gates. Their
[three-run comparison](../../processed-results/8gb-windows-laptop/native-4k-repetition-comparison/README.md)
reports means and ranges, with historical observations kept separate. The
[schedule](../../protocols/8gb-windows-laptop/native-4k-repetition-schedule.json)
links each manifest and defines which runs enter the three-run statistics.
Session 011 remains outside those statistics. These are initial native-engine
repeatability observations, not full-app admission or browser-workload validation.

Instrumented Q3/4K session: [APP-8GB-HM-Q3-002](runs/APP-8GB-HM-Q3-002.run-manifest.json), a blocked fit followed by a successful chat after the workload changed.

Further Q3/4K sessions: [APP-8GB-HM-Q3-003](runs/APP-8GB-HM-Q3-003.run-manifest.json), blocked before inference, and [APP-8GB-HM-Q3-004](runs/APP-8GB-HM-Q3-004.run-manifest.json), two-turn chat after Windows Restart.

The two exploratory harness pilots are indexed separately from formal matrix runs: [Pilot 001](runs/PILOT-8GB-HARNESS-Q2-2K-001.run-manifest.json) and [Pilot 002](runs/PILOT-8GB-HARNESS-Q2-2K-002.run-manifest.json). Their observations and limitations are in the [pilot log](../../../docs/testing/8GB-Measurement-Harness-Pilots.md).

The observer resource checks are [overhead pilot 001](runs/PILOT-8GB-OBSERVER-OVERHEAD-001.run-manifest.json) and [overhead pilot 002](runs/PILOT-8GB-OBSERVER-OVERHEAD-002.run-manifest.json), documented in the [overhead pilot log](../../../docs/testing/8GB-Observer-Overhead-Pilots.md).

The [recorded demonstration](runs/DEMO-8GB-Q2-2K-001.run-manifest.json) is indexed
separately from controlled experiments. The [native-runtime setup record](runs/SETUP-8GB-NATIVE-RUNTIME-001.run-manifest.json)
preserves model/runtime verification and four live settings captures. The first
[standalone allocation pilot](runs/NATIVE-8GB-ALLOC-PILOT-001.run-manifest.json)
completed its requests but did not capture the allocation breakdown. Its
original results and exact script are preserved. The next
[startup-only logging pilot](runs/NATIVE-8GB-ALLOC-PILOT-002.run-manifest.json)
completed successfully for Q2/2K. Its trace log records model, KV, recurrent,
compute and output buffers. That startup-only pilot did not measure
generation-time peaks or the other native profiles.

The [startup allocation comparison](runs/NATIVE-8GB-ALLOC-STARTUP-003.run-manifest.json)
completed for Q2/Q3 at 2K and 4K on 9 December 2026. Its
[comparison table and calculations](../../processed-results/8gb-windows-laptop/native-startup-allocation-comparison.md)
record the measured buffers, including Q3's additional CPU_REPACK allocation.
Request-time growth and full-app overhead remain separate measurements.

The [Q2/2K request-time pilot](runs/NATIVE-8GB-REQUEST-PILOT-004.run-manifest.json)
completed on 9 December 2026. Both token-counted requests finished; the short
request reached 128 predicted tokens and the long request returned EOS after
one predicted token. Its [protocol](../../protocols/8gb-windows-laptop/native-request-time-pilot.md)
and [raw evidence notes](../../raw-results/8gb-windows-laptop/NATIVE-8GB-REQUEST-PILOT-004/README.md)
separate long-prefill measurements from sustained generation and document
checkpoint activity before extending to other profiles.

The [long-input decode coverage pilot](runs/NATIVE-8GB-REQUEST-PILOT-005.run-manifest.json)
completed on 9 December 2026. Its [separate workload](../../protocols/8gb-windows-laptop/native-long-input-decode-pilot.md)
processed 1,635 input tokens and predicted 128 tokens, meeting the declared
32-token decode coverage threshold. The [raw evidence notes](../../raw-results/8gb-windows-laptop/NATIVE-8GB-REQUEST-PILOT-005/README.md)
record timings, memory samples and checkpoint behaviour without treating the
single run as a quality, reliability or deployment-memory result.

The [Q2/4K request profile check](runs/NATIVE-8GB-REQUEST-Q2-4K-006.run-manifest.json)
completed on 9 December 2026 with 3,274 long-input tokens and 128 predicted
tokens. Its [protocol](../../protocols/8gb-windows-laptop/native-q2-4k-request-check.md)
used the validated explanation workload and predeclared 360-second deadline.
The [Q2 request comparison](../../processed-results/8gb-windows-laptop/native-q2-request-profile-comparison.md)
retains both request lengths and starting-memory differences. The diagnostic
script was unchanged from pilot 005.

The [Q3/2K request profile check](runs/NATIVE-8GB-REQUEST-Q3-2K-007.run-manifest.json)
completed on 9 December 2026 with 1,635 long-input and 90 predicted tokens,
ending at EOS with decode coverage met. Its
[protocol](../../protocols/8gb-windows-laptop/native-q3-2k-request-check.md)
retained the Q2/2K workload and settings. The
[raw evidence notes](../../raw-results/8gb-windows-laptop/NATIVE-8GB-REQUEST-Q3-2K-007/README.md)
record actual output lengths and the explicit 352.12 MiB REPACK buffer.

The [Q3/4K request profile check](runs/NATIVE-8GB-REQUEST-Q3-4K-008.run-manifest.json)
completed on 9 December 2026 with 3,274 long-input and 122 predicted tokens,
ending at EOS with decode coverage met. Its
[protocol](../../protocols/8gb-windows-laptop/native-q3-4k-request-check.md)
used the same explanation workload and predeclared 360-second 4K deadline.
The [initial four-profile comparison](../../processed-results/8gb-windows-laptop/native-request-four-profile-comparison.md)
now records all four native observations, their allocation components,
different output lengths and the limits of the comparison.

The [8K startup check 009](runs/NATIVE-8GB-ALLOC-8K-TREND-009.run-manifest.json)
completed for Q2 and Q3 on 12 December 2026. Both logs matched the
predeclared 64 MiB KV, 73.79 MiB base recurrent and 136.5 MiB compute
predictions at reported precision. Its [raw record](../../raw-results/8gb-windows-laptop/NATIVE-8GB-ALLOC-8K-TREND-009/README.md)
preserves all 15 exports. The offline
[app/hybrid/native comparison](../../processed-results/8gb-windows-laptop/native-estimator-comparison/README.md)
now includes these startup observations separately from the 2K/4K request runs.
The [8K request check 010](runs/NATIVE-8GB-REQUEST-8K-TREND-010.run-manifest.json)
completed both profiles on 12 December 2026 under the
[gated protocol](../../protocols/8gb-windows-laptop/native-8k-trend-checks.md).
Both 6,552-token inputs produced 128 predicted tokens with decode coverage
met, within the 900-second bounds. The
[raw record](../../raw-results/8gb-windows-laptop/NATIVE-8GB-REQUEST-8K-TREND-010/README.md)
retains 23 native exports and the original power-guard record. The
[six-profile request comparison](../../processed-results/8gb-windows-laptop/native-request-six-profile-comparison.md)
now covers Q2/Q3 at 2K, 4K and 8K. This completes initial native trend
observations, not the repeated packaged-app matrix or admission calibration.

| Identifier | Meaning |
| --- | --- |
| `ENV-8GB-LENOVO-82QC-001` | Initial captured target-device environment |
| `APP-8GB-BASE-001` | Packaged-app launch baseline; no model loaded |
| `APP-8GB-HM-Q2-001` | H Micro Q2_K inspection attempt; failed before hardware fit |
| `APP-8GB-HM-Q2-002` | Local-file inspection retry; reproduced the same generic inspection failure |
| `APP-8GB-HM-Q2-003` | Short-path hard-link inspection test; reproduced the same generic inspection failure |
| `SETUP-8GB-LLMFIT-001` | Provisioning of the exact pinned LLM Fit 1.1.9 package required by the packaged app's compatibility route |
| `APP-8GB-HM-Q2-004` | Post-release compatibility check; inspection and hardware assessment completed, but the active setup had insufficient safe RAM |
| `APP-8GB-HM-Q2-005` | Fresh-restart minimal-workload compatibility baseline; the default Q2_K 4K profile remained 334 MB below the safe-memory threshold |
| `APP-8GB-HM-Q2-006` | First 2K-context experimental packaged-app run; one observed two-turn chat session completed, without timing, peak-memory, or repeated-stability measurements |
| `APP-8GB-HM-Q3-001` | Exploratory Q3_K_M 4K packaged-app observation; one two-turn chat session completed under different live-memory conditions, not a controlled Q2-versus-Q3 comparison |

`APP-8GB-HM-Q2-001` reached model inspection after the in-app download flow but
failed before hardware fit, configuration, model load, or chat. The failure is
preserved as evidence and must not be overwritten by a retry.

The later v1.0.5.x records are separate from those historical inspection
failures. They show that model inspection and hardware assessment now complete
in the packaged app. `APP-8GB-HM-Q2-006` additionally records one observed
two-turn chat session using the experimental 2K profile. It is not evidence of
repeated stability, measured performance, or general 8 GB support.

## Native Q3/4K REPACK comparison

Runs 020/021 are the on/off pilot. Runs 022–027 form three predefined fresh
pairs; every run has a completed manifest in `runs/` and checksummed originals
under the matching raw-results run ID. The pilot is excluded from cohort means.

- [Protocol and completed schedule](../../protocols/8gb-windows-laptop/native-repack-repetitions.md).
- [Source/tensor audit](../../processed-results/8gb-windows-laptop/native-repack-tensor-audit/README.md).
- [Pilot comparison](../../processed-results/8gb-windows-laptop/native-repack-pilot/README.md).
- [Three-pair comparison](../../processed-results/8gb-windows-laptop/native-repack-repetitions/README.md).

## E11 native Q3/4K conversation reuse

Runs 028-035 cover checkpoint limits, replay, live conversation history
and a separate title request. See the [protocol](../../protocols/8gb-windows-laptop/native-chat-reuse.md),
[runner](../../scripts/8gb-windows-laptop/Invoke-NativeChatReuse.ps1)
and [comparison with per-run evidence](../../processed-results/8gb-windows-laptop/native-chat-reuse/README.md).
Each run preserves its own runner and planned manifest under provenance.

### E10 CPU threads

[036 instrumentation pilot](runs/NATIVE-8GB-Q3-4K-THREADS-P8-D8-PILOT-036.run-manifest.json) � [Protocol](../../protocols/8gb-windows-laptop/native-threads.md). Excluded from repeat statistics.

[037 block 1, eight prompt and eight answer threads](runs/NATIVE-8GB-Q3-4K-THREADS-P8-D8-R1-037.run-manifest.json).

[038 block 1, four prompt and eight answer threads](runs/NATIVE-8GB-Q3-4K-THREADS-P4-D8-R1-038.run-manifest.json).

[039 block 1, two prompt and eight answer threads](runs/NATIVE-8GB-Q3-4K-THREADS-P2-D8-R1-039.run-manifest.json).

[040 block 1, six prompt and eight answer threads](runs/NATIVE-8GB-Q3-4K-THREADS-P6-D8-R1-040.run-manifest.json).

[041 block 2, four prompt and eight answer threads](runs/NATIVE-8GB-Q3-4K-THREADS-P4-D8-R2-041.run-manifest.json).

[042 block 2, six prompt and eight answer threads](runs/NATIVE-8GB-Q3-4K-THREADS-P6-D8-R2-042.run-manifest.json).

[043 block 2, eight prompt and eight answer threads](runs/NATIVE-8GB-Q3-4K-THREADS-P8-D8-R2-043.run-manifest.json).

[044 block 2, two prompt and eight answer threads](runs/NATIVE-8GB-Q3-4K-THREADS-P2-D8-R2-044.run-manifest.json).

[045 block 3, six prompt and eight answer threads](runs/NATIVE-8GB-Q3-4K-THREADS-P6-D8-R3-045.run-manifest.json).

[046 block 3, two prompt and eight answer threads](runs/NATIVE-8GB-Q3-4K-THREADS-P2-D8-R3-046.run-manifest.json).

[047 block 3, four prompt and eight answer threads](runs/NATIVE-8GB-Q3-4K-THREADS-P4-D8-R3-047.run-manifest.json).

[048 block 3, eight prompt and eight answer threads](runs/NATIVE-8GB-Q3-4K-THREADS-P8-D8-R3-048.run-manifest.json). [Prompt thread comparison](../../processed-results/8gb-windows-laptop/native-threads/README.md).

[NATIVE-8GB-Q3-4K-THREADS-P8-D8-PILOT-050](runs/NATIVE-8GB-Q3-4K-THREADS-P8-D8-PILOT-050.run-manifest.json) generation pilot, excluded from formal comparisons.

[NATIVE-8GB-Q3-4K-THREADS-P8-D6-PILOT-051](runs/NATIVE-8GB-Q3-4K-THREADS-P8-D6-PILOT-051.run-manifest.json) generation pilot, excluded from formal comparisons.

[NATIVE-8GB-Q3-4K-THREADS-P8-D6-R1-052](runs/NATIVE-8GB-Q3-4K-THREADS-P8-D6-R1-052.run-manifest.json) generation block 1.

[NATIVE-8GB-Q3-4K-THREADS-P8-D2-R1-053](runs/NATIVE-8GB-Q3-4K-THREADS-P8-D2-R1-053.run-manifest.json) generation block 1.

[NATIVE-8GB-Q3-4K-THREADS-P8-D4-R1-054](runs/NATIVE-8GB-Q3-4K-THREADS-P8-D4-R1-054.run-manifest.json) generation block 1.

[NATIVE-8GB-Q3-4K-THREADS-P8-D8-R1-055](runs/NATIVE-8GB-Q3-4K-THREADS-P8-D8-R1-055.run-manifest.json) generation block 1.

[NATIVE-8GB-Q3-4K-THREADS-P8-D2-R2-056](runs/NATIVE-8GB-Q3-4K-THREADS-P8-D2-R2-056.run-manifest.json) generation block 2.

[NATIVE-8GB-Q3-4K-THREADS-P8-D8-R2-057](runs/NATIVE-8GB-Q3-4K-THREADS-P8-D8-R2-057.run-manifest.json) generation block 2.

[NATIVE-8GB-Q3-4K-THREADS-P8-D6-R2-058](runs/NATIVE-8GB-Q3-4K-THREADS-P8-D6-R2-058.run-manifest.json) generation block 2.

[NATIVE-8GB-Q3-4K-THREADS-P8-D4-R2-059](runs/NATIVE-8GB-Q3-4K-THREADS-P8-D4-R2-059.run-manifest.json) generation block 2.

[NATIVE-8GB-Q3-4K-THREADS-P8-D4-R3-060](runs/NATIVE-8GB-Q3-4K-THREADS-P8-D4-R3-060.run-manifest.json) generation block 3.

[NATIVE-8GB-Q3-4K-THREADS-P8-D6-R3-061](runs/NATIVE-8GB-Q3-4K-THREADS-P8-D6-R3-061.run-manifest.json) generation block 3.

[NATIVE-8GB-Q3-4K-THREADS-P8-D8-R3-062](runs/NATIVE-8GB-Q3-4K-THREADS-P8-D8-R3-062.run-manifest.json) generation block 3.

[NATIVE-8GB-Q3-4K-THREADS-P8-D2-R3-063](runs/NATIVE-8GB-Q3-4K-THREADS-P8-D2-R3-063.run-manifest.json) generation block 3.

### E9 H-1B Q4 repacking pilots

[NATIVE-8GB-H1B-Q4-4K-REPACK-ON-PILOT-064](runs/NATIVE-8GB-H1B-Q4-4K-REPACK-ON-PILOT-064.run-manifest.json)

[NATIVE-8GB-H1B-Q4-4K-REPACK-OFF-PILOT-065](runs/NATIVE-8GB-H1B-Q4-4K-REPACK-OFF-PILOT-065.run-manifest.json)

[NATIVE-8GB-H1B-Q4-4K-REPACK-ON-LONG-PILOT-066](runs/NATIVE-8GB-H1B-Q4-4K-REPACK-ON-LONG-PILOT-066.run-manifest.json)

[NATIVE-8GB-H1B-Q4-4K-REPACK-OFF-LONG-PILOT-067](runs/NATIVE-8GB-H1B-Q4-4K-REPACK-OFF-LONG-PILOT-067.run-manifest.json)

### E9 H-1B Q4 paired long-input runs

[NATIVE-8GB-H1B-Q4-4K-REPACK-OFF-LONG-R1-068](runs/NATIVE-8GB-H1B-Q4-4K-REPACK-OFF-LONG-R1-068.run-manifest.json)

[NATIVE-8GB-H1B-Q4-4K-REPACK-ON-LONG-R1-069](runs/NATIVE-8GB-H1B-Q4-4K-REPACK-ON-LONG-R1-069.run-manifest.json)

[NATIVE-8GB-H1B-Q4-4K-REPACK-ON-LONG-R2-070](runs/NATIVE-8GB-H1B-Q4-4K-REPACK-ON-LONG-R2-070.run-manifest.json)

[NATIVE-8GB-H1B-Q4-4K-REPACK-OFF-LONG-R2-071](runs/NATIVE-8GB-H1B-Q4-4K-REPACK-OFF-LONG-R2-071.run-manifest.json)

[NATIVE-8GB-H1B-Q4-4K-REPACK-OFF-LONG-R3-072](runs/NATIVE-8GB-H1B-Q4-4K-REPACK-OFF-LONG-R3-072.run-manifest.json)

[NATIVE-8GB-H1B-Q4-4K-REPACK-ON-LONG-R3-073](runs/NATIVE-8GB-H1B-Q4-4K-REPACK-ON-LONG-R3-073.run-manifest.json)

### E9 H-1B Q5 allocation check

[NATIVE-8GB-H1B-Q5-4K-REPACK-CHECK-074](runs/NATIVE-8GB-H1B-Q5-4K-REPACK-CHECK-074.run-manifest.json)

### E4/E10 Q3 at 4K, microbatch and Flash Attention

[Comparison and session table](../../processed-results/8gb-windows-laptop/native-batch-flash/README.md)

[NATIVE-8GB-Q3-4K-B128-U128-FAOFF-075](runs/NATIVE-8GB-Q3-4K-B128-U128-FAOFF-075.run-manifest.json) FlashPilot, position 1.

[NATIVE-8GB-Q3-4K-B128-U128-FAON-076](runs/NATIVE-8GB-Q3-4K-B128-U128-FAON-076.run-manifest.json) FlashPilot, position 2.

[NATIVE-8GB-Q3-4K-B128-U64-FAOFF-077](runs/NATIVE-8GB-Q3-4K-B128-U64-FAOFF-077.run-manifest.json) Micro64Pilot, position 1.

[NATIVE-8GB-Q3-4K-B128-U64-FAON-078](runs/NATIVE-8GB-Q3-4K-B128-U64-FAON-078.run-manifest.json) Micro64Pilot, position 2.

[NATIVE-8GB-Q3-4K-B128-U64-FAON-079](runs/NATIVE-8GB-Q3-4K-B128-U64-FAON-079.run-manifest.json) SettingsR1, position 1.

[NATIVE-8GB-Q3-4K-B128-U128-FAOFF-080](runs/NATIVE-8GB-Q3-4K-B128-U128-FAOFF-080.run-manifest.json) SettingsR1, position 2.

[NATIVE-8GB-Q3-4K-B128-U128-FAOFF-081](runs/NATIVE-8GB-Q3-4K-B128-U128-FAOFF-081.run-manifest.json) SettingsR2, position 1.

[NATIVE-8GB-Q3-4K-B128-U64-FAON-082](runs/NATIVE-8GB-Q3-4K-B128-U64-FAON-082.run-manifest.json) SettingsR2, position 2.

[NATIVE-8GB-Q3-4K-B128-U64-FAON-083](runs/NATIVE-8GB-Q3-4K-B128-U64-FAON-083.run-manifest.json) SettingsR3, position 1.

[NATIVE-8GB-Q3-4K-B128-U128-FAOFF-084](runs/NATIVE-8GB-Q3-4K-B128-U128-FAOFF-084.run-manifest.json) SettingsR3, position 2.

### E9 part C, model weight residency

[Comparison and session table](../../processed-results/8gb-windows-laptop/native-repack-residency/README.md)

[NATIVE-8GB-Q3-4K-RESIDENCY-A-Pilot-085](runs/NATIVE-8GB-Q3-4K-RESIDENCY-A-Pilot-085.run-manifest.json) Pilot, position 1.

[NATIVE-8GB-Q3-4K-RESIDENCY-B-Pilot-086](runs/NATIVE-8GB-Q3-4K-RESIDENCY-B-Pilot-086.run-manifest.json) Pilot, position 2.

[NATIVE-8GB-Q3-4K-RESIDENCY-C-Pilot-087](runs/NATIVE-8GB-Q3-4K-RESIDENCY-C-Pilot-087.run-manifest.json) Pilot, position 3.

[NATIVE-8GB-Q3-4K-RESIDENCY-A-R1-088](runs/NATIVE-8GB-Q3-4K-RESIDENCY-A-R1-088.run-manifest.json) R1, position 1.

[NATIVE-8GB-Q3-4K-RESIDENCY-B-R1-089](runs/NATIVE-8GB-Q3-4K-RESIDENCY-B-R1-089.run-manifest.json) R1, position 2.

[NATIVE-8GB-Q3-4K-RESIDENCY-C-R1-090](runs/NATIVE-8GB-Q3-4K-RESIDENCY-C-R1-090.run-manifest.json) R1, position 3.

[NATIVE-8GB-Q3-4K-RESIDENCY-B-R2-091](runs/NATIVE-8GB-Q3-4K-RESIDENCY-B-R2-091.run-manifest.json) R2, position 1.

[NATIVE-8GB-Q3-4K-RESIDENCY-C-R2-092](runs/NATIVE-8GB-Q3-4K-RESIDENCY-C-R2-092.run-manifest.json) R2, position 2.

[NATIVE-8GB-Q3-4K-RESIDENCY-A-R2-093](runs/NATIVE-8GB-Q3-4K-RESIDENCY-A-R2-093.run-manifest.json) R2, position 3.

[NATIVE-8GB-Q3-4K-RESIDENCY-C-R3-094](runs/NATIVE-8GB-Q3-4K-RESIDENCY-C-R3-094.run-manifest.json) R3, position 1.

[NATIVE-8GB-Q3-4K-RESIDENCY-A-R3-095](runs/NATIVE-8GB-Q3-4K-RESIDENCY-A-R3-095.run-manifest.json) R3, position 2.

[NATIVE-8GB-Q3-4K-RESIDENCY-B-R3-096](runs/NATIVE-8GB-Q3-4K-RESIDENCY-B-R3-096.run-manifest.json) R3, position 3.

[NATIVE-8GB-H1B-4K-RESIDENCY-A-Pilot-097](runs/NATIVE-8GB-H1B-4K-RESIDENCY-A-Pilot-097.run-manifest.json) Pilot, position 1.

[NATIVE-8GB-H1B-4K-RESIDENCY-B-Pilot-098](runs/NATIVE-8GB-H1B-4K-RESIDENCY-B-Pilot-098.run-manifest.json) Pilot, position 2.

[NATIVE-8GB-H1B-4K-RESIDENCY-C-Pilot-099](runs/NATIVE-8GB-H1B-4K-RESIDENCY-C-Pilot-099.run-manifest.json) Pilot, position 3.

[NATIVE-8GB-H1B-4K-RESIDENCY-A-R1-100](runs/NATIVE-8GB-H1B-4K-RESIDENCY-A-R1-100.run-manifest.json) R1, position 1.

[NATIVE-8GB-H1B-4K-RESIDENCY-B-R1-101](runs/NATIVE-8GB-H1B-4K-RESIDENCY-B-R1-101.run-manifest.json) R1, position 2.

[NATIVE-8GB-H1B-4K-RESIDENCY-C-R1-102](runs/NATIVE-8GB-H1B-4K-RESIDENCY-C-R1-102.run-manifest.json) R1, position 3.

[NATIVE-8GB-H1B-4K-RESIDENCY-B-R2-103](runs/NATIVE-8GB-H1B-4K-RESIDENCY-B-R2-103.run-manifest.json) R2, position 1.

[NATIVE-8GB-H1B-4K-RESIDENCY-C-R2-104](runs/NATIVE-8GB-H1B-4K-RESIDENCY-C-R2-104.run-manifest.json) R2, position 2.

[NATIVE-8GB-H1B-4K-RESIDENCY-A-R2-105](runs/NATIVE-8GB-H1B-4K-RESIDENCY-A-R2-105.run-manifest.json) R2, position 3.

[NATIVE-8GB-H1B-4K-RESIDENCY-C-R3-106](runs/NATIVE-8GB-H1B-4K-RESIDENCY-C-R3-106.run-manifest.json) R3, position 1.

[NATIVE-8GB-H1B-4K-RESIDENCY-A-R3-107](runs/NATIVE-8GB-H1B-4K-RESIDENCY-A-R3-107.run-manifest.json) R3, position 2.

[NATIVE-8GB-H1B-4K-RESIDENCY-B-R3-108](runs/NATIVE-8GB-H1B-4K-RESIDENCY-B-R3-108.run-manifest.json) R3, position 3.

## E11 delayed title, runs 109–114



[NATIVE-8GB-Q3-4K-CHAT-CP1-LATE-R1-109](runs/NATIVE-8GB-Q3-4K-CHAT-CP1-LATE-R1-109.run-manifest.json) Pair 1, position 1. Completed.

[NATIVE-8GB-Q3-4K-CHAT-CP32-LATE-R1-110](runs/NATIVE-8GB-Q3-4K-CHAT-CP32-LATE-R1-110.run-manifest.json) Pair 1, position 2. Completed.

[NATIVE-8GB-Q3-4K-CHAT-CP32-LATE-R2-111](runs/NATIVE-8GB-Q3-4K-CHAT-CP32-LATE-R2-111.run-manifest.json) Pair 2, position 1. Stopped below the memory floor during turn 12.

[NATIVE-8GB-Q3-4K-CHAT-CP1-LATE-R2-112](runs/NATIVE-8GB-Q3-4K-CHAT-CP1-LATE-R2-112.run-manifest.json) Pair 2, position 2. Completed.

[NATIVE-8GB-Q3-4K-CHAT-CP1-LATE-R3-113](runs/NATIVE-8GB-Q3-4K-CHAT-CP1-LATE-R3-113.run-manifest.json) Pair 3, position 1. Completed.

[NATIVE-8GB-Q3-4K-CHAT-CP32-LATE-R3-114](runs/NATIVE-8GB-Q3-4K-CHAT-CP32-LATE-R3-114.run-manifest.json) Pair 3, position 2. Completed.

## E4/E10 settings confirmation, runs 115–122



[NATIVE-8GB-Q3-4K-B128-U128-FAOFF-115](runs/NATIVE-8GB-Q3-4K-B128-U128-FAOFF-115.run-manifest.json) Confirmation pair 1, position 1.

[NATIVE-8GB-Q3-4K-B128-U64-FAON-116](runs/NATIVE-8GB-Q3-4K-B128-U64-FAON-116.run-manifest.json) Confirmation pair 1, position 2.

[NATIVE-8GB-Q3-4K-B128-U64-FAON-117](runs/NATIVE-8GB-Q3-4K-B128-U64-FAON-117.run-manifest.json) Confirmation pair 2, position 1.

[NATIVE-8GB-Q3-4K-B128-U128-FAOFF-118](runs/NATIVE-8GB-Q3-4K-B128-U128-FAOFF-118.run-manifest.json) Confirmation pair 2, position 2.

[NATIVE-8GB-Q3-4K-B128-U128-FAOFF-119](runs/NATIVE-8GB-Q3-4K-B128-U128-FAOFF-119.run-manifest.json) Confirmation pair 3, position 1.

[NATIVE-8GB-Q3-4K-B128-U64-FAON-120](runs/NATIVE-8GB-Q3-4K-B128-U64-FAON-120.run-manifest.json) Confirmation pair 3, position 2.

[NATIVE-8GB-H1B-Q4-4K-U64-FAON-121](runs/NATIVE-8GB-H1B-Q4-4K-U64-FAON-121.run-manifest.json) Short chat at 64/on.

[NATIVE-8GB-H350M-Q4-4K-U64-FAON-122](runs/NATIVE-8GB-H350M-Q4-4K-U64-FAON-122.run-manifest.json) Short chat at 64/on.

## E6 one-checkpoint forecasts

[NATIVE-8GB-E6-H1B-Q4_1-4K-ON-123](runs/NATIVE-8GB-E6-H1B-Q4_1-4K-ON-123.run-manifest.json) Fits, finished.

[NATIVE-8GB-E6-H1B-Q4_0-4K-ON-124](runs/NATIVE-8GB-E6-H1B-Q4_0-4K-ON-124.run-manifest.json) Fits, finished.

[NATIVE-8GB-E6-MICRO-Q3_K_L-4K-ON-125](runs/NATIVE-8GB-E6-MICRO-Q3_K_L-4K-ON-125.run-manifest.json) Fits, finished.

[NATIVE-8GB-E6-MICRO-Q4_K_M-4K-OFF-126](runs/NATIVE-8GB-E6-MICRO-Q4_K_M-4K-OFF-126.run-manifest.json) Fits, finished.

[NATIVE-8GB-E6-MICRO-Q5_K_M-4K-ON-127](runs/NATIVE-8GB-E6-MICRO-Q5_K_M-4K-ON-127.run-manifest.json) Fits, finished.

[NATIVE-8GB-E6-MICRO-Q8_0-4K-ON-128](runs/NATIVE-8GB-E6-MICRO-Q8_0-4K-ON-128.run-manifest.json) Does not fit, finished. Forecast incorrect.

[NATIVE-8GB-E6-MICRO-Q4_K_M-4K-ON-129](runs/NATIVE-8GB-E6-MICRO-Q4_K_M-4K-ON-129.run-manifest.json) Tight, finished.
