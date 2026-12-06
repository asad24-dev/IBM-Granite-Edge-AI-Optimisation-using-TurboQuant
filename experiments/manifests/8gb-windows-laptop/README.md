# 8 GB Windows laptop campaign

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
compute and output buffers. Generation-time peaks and the other native
profiles remain unmeasured in this allocation series.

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
