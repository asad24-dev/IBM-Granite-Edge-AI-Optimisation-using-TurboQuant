# Measurement harness development pilots

These records concern development-laptop tool validation, not the 8 GB Lenovo
campaign. They use the pre-existing run IDs created by the harness. A run's
recorded app events and observer coverage are distinct outcomes: chat can work
even when the observer fails. No formal experiment, reproducibility or overall
8 GB compatibility claim follows from these pilots.

| Run | Observation |
| --- | --- |
| [DEV-HARNESS-PILOT-001](DEV-HARNESS-PILOT-001.run-manifest.json) | Two blocked fit decisions, then chat; observer stopped before fit and inference. |
| [DEV-HARNESS-PILOT-002](DEV-HARNESS-PILOT-002.run-manifest.json) | Chat completed; observer saw a model server but stopped before the prompts. |
| [DEV-HARNESS-PILOT-003](DEV-HARNESS-PILOT-003.run-manifest.json) | Chat completed; observer sampled a model server during both turns, with warnings. |
| [DEV16-HARNESS-V2-001](DEV16-HARNESS-V2-001.run-manifest.json) | Schema-v2 diagnostic: three blocked fit decisions followed by chat; malformed process row stopped the observer before both prompts. |
| [DEV16-HARNESS-V2-002](DEV16-HARNESS-V2-002.run-manifest.json) | Final schema-v2 development validation: chat and observer completed with clean prompt attribution and no summary issues. |

Read [the pilot log](../../../docs/testing/Measurement-Harness-Pilot-Log.md)
and [the captured evidence](../../raw-results/measurement-harness-pilots/README.md)
for provenance, checksums, limitations and privacy notes.
