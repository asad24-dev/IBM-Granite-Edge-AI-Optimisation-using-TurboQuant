# Observer overhead pilots on the 8 GB laptop

Two exploratory sessions on 30 November 2026 assessed the measurement harness on the Lenovo 82QC. Both used the experimental 1.0.5.2 package, Q2_K, a 2,048-token context request, CPU inference and F16 cache. These are tooling pilots, not formal model comparisons.

## PILOT-8GB-OBSERVER-OVERHEAD-001

Both responses completed, and the main harness captured app events and process samples. A separate manual observer-process check before model interaction sampled approximately 85.55–86.65 MiB working set and 68.45–69.26 MiB private committed memory. The reported CPU-time delta was 0.172 seconds over 12.15 seconds. This check was recorded in the operator's conversation, not a machine-readable sample file; it did not cover inference.

The main observer recorded 211 snapshots at a mean interval of 1.448 seconds, maximum 4.111 seconds. Its summary flagged `process_sample_unavailable`. The whole-session minimum available memory was 286,892,032 bytes; prompt-window minima were 2,303,004,672 and 2,306,564,096 bytes. The low whole-session reading is not attributed to inference.

## PILOT-8GB-OBSERVER-OVERHEAD-002

Both responses completed. A separate local monitor sampled the harness observer itself throughout the session, recording UTC time, elapsed time, process identity, working set, private committed memory and cumulative CPU time in `observer-own-samples.csv`. The capture script is preserved with the run.

During the first response window, six samples showed 88.15–89.46 MiB working set and up to 72.16 MiB private committed memory. CPU time increased by 0.890625 seconds over 5.034 sampled seconds. During the second, nine samples showed 88.50–89.26 MiB working set and up to 71.93 MiB private committed memory; CPU time increased by 1.46875 seconds over 8.102 sampled seconds. These correspond to approximately 18% of one logical processor in each sampled interval, not total system CPU usage.

The app recorded the pinned Q2_K hash, 2,048-token fit configuration and CPU/F16 runtime request. The fit assessment was compatible with 4,175,482,880 bytes available. Both prompts completed; the main harness reported no summary issues, 176 snapshots, mean cadence 1.492 seconds and maximum gap 4.255 seconds. The requested runtime context is not independently verified native-engine state.

## Limits and next decision

Working set and private committed bytes measure different things and must not be added. All peaks are sampled and can miss short spikes. The extra monitor itself consumes resources; these measurements do not quantify its cost or establish the effect of the harness on app performance. A comparable observer-off session, where practical, is needed to estimate that effect. No compatibility screenshot was provided. The pilot screenshot was shared in conversation but is not retained in these run folders.

The raw event, sample, preflight, session, monitor, stop and summary records remain under their run IDs in `experiments/raw-results/8gb-windows-laptop/`. The 002 folder also contains the observer-process sample CSV and capture script. Checksums accompany the records. Review these pilots and establish a fixed procedure before formal Q3/4K sessions.
