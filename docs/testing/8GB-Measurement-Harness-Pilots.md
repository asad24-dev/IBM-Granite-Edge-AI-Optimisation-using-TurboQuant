# 8 GB measurement harness pilots

These exploratory pilots on 29 November 2026 checked the measurement harness on the Lenovo 82QC. They are not formal matrix runs or evidence of long-term stability. Both used experimental package 1.0.5.2, Granite 4.0 H Micro Q2_K, a 2,048-token requested context, CPU inference and F16 key/value cache. The fit and runtime events record the requested settings, not an independent reading of the native engine's internal state.

## PILOT-8GB-HARNESS-Q2-2K-001

Model inspection completed. Hardware inspection completed with warnings; the event does not specify the warnings. The first fit assessment was blocked with 2,206,437,376 bytes available. VS Code was then closed and hardware inspection repeated; the second assessment was compatible with 3,584,950,272 bytes available. Both chat responses completed. The second prompt differed from the prescribed wording, and the workload changed during the session.

The first and second prompt times to first non-empty runtime text were 3.80 s and 3.81 s; completion times were 11.28 s and 8.75 s. The sampler recorded a mean interval of 1.47 s and a maximum gap of 4.71 s. One server was observed during each prompt, with different server identities. Three load sequences occurred; the ready event is an application boundary and has not been verified as full model-load completion.

The summary flagged `process_sample_unavailable`: three child processes exited while being sampled near app closure. The whole-session minimum available memory was 156,241,920 bytes after the second response; its cause is unknown. These observations do not establish a prompt-window peak or explain every process start.

The initial Start command failed before creating the session because the script's default results path could not be resolved. Start and Stop succeeded with an explicit results path. The default-path correction was subsequently merged in PR #5.

## PILOT-8GB-HARNESS-Q2-2K-002

The corrected default-path Start and Stop commands succeeded. Model inspection completed; hardware inspection completed with unspecified warnings. The fit assessment was compatible with 3,872,538,624 bytes available. Both prescribed prompts and responses completed in the observed chat.

Time to first text was 1.79 s and 3.92 s, with completion times of 5.14 s and 8.40 s. The sampler captured 102 snapshots, with a mean interval of 1.37 s and maximum gap of 1.88 s. One server identity was observed in both prompt windows; two load sequences and a brief server overlap were recorded. The summary flagged `process_sample_unavailable` when a short-lived child exited during hardware inspection. The app's root exit was recorded separately.

## Interpretation and evidence

Both runs demonstrate that the observer captured fit decisions, prompt events and process samples on the target laptop. Sampled peaks can miss brief spikes; working set includes shared pages and is not total model memory. Neither pilot measures observer overhead. The cause of the repeated server starts and the precise meaning of the load-ready boundary need further investigation before comparing load times.

The raw events, samples, session records and summaries are retained locally under the matching run IDs in `experiments/raw-results/8gb-windows-laptop/`; they are not included in this documentation-only change. Chat screenshots were supplied separately and are not present in those raw folders. Review and preserve them separately if they are needed for quality evidence.

Before formal Q3/4K repetitions, assess observer overhead on the target laptop, review sampling coverage and agree fixed workload and prompt procedures. Keep blocked and incomplete results.
