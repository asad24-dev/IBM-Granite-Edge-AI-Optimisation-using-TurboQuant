# Measurement harness development-pilot log

These five runs on 28 and 29 November 2026 were exploratory checks of the
experimental measurement tools on the 16 GB development laptop. They are **not** the Lenovo
8 GB campaign, a controlled comparison, a benchmark, or formal stability tests.
The app and scripts had uncommitted changes; the exact per-run script hashes
were not captured. The scripts changed between pilots. Do not infer that the
current working tree is exactly what produced every file.

After the first three pilots, the external harness was hardened and its
derived-summary schema advanced to version 2. The original schema-1 summaries
and raw files in those pilot folders remain unchanged. Schema-v2 summaries distinguish process
rows from collection snapshots, report observed cadence, scope server memory
and CPU to each prompt window, and distinguish normal app exit from PID reuse.

The locally verified signed app package was
`GraniteEdgeAI.Asad.Context2048Experiment` 1.0.5.2 x64, SHA-256
`A721E883C69C94ABB088D2AC67476A054F42F28C5D9F5F7E734C0C191EA75E4D`.
The app's model-load events identify the Q2_K model hash
`e60b313fc0ce2a0a2c3903f4399ac61fe1048c38f219bcbd9f7a708e168b8ead`,
CPU, F16 key/value cache and a 2,048-token runtime **request**. This record does
not independently rehash the model for each run or prove native engine state.
Each preflight reported 16,780,562,432 bytes of visible physical memory.

The operator was asked to send “Explain what a computer processor does in two
short sentences.” and “What is one difference between a processor and memory?”
The operator reported two responses for each run and identical wording across
the pilots. Original screenshots now preserved for Pilots 001 and 003 support
a completed two-turn display and identical visible wording in those two runs;
Pilot 002's response wording remains operator-reported because no screenshot
was supplied for that run. Event logs record prompt identifiers, not prompt or
response text. The fixed-seed runtime request is consistent with repeatable
wording but does not prove all executions must be identical.

## Pilot 001 — chat completed; observer stopped early

- Start: `2026-11-28T16:38:25.8403364+00:00`; preflight available physical
  memory: 819,044,352 bytes. The operator had many applications open and closed
  some during the pilot.
- Hardware inspection reported `CompletedWithWarnings` three times. Fit checks
  recorded available-memory inputs of 1,469,779,968; 2,609,623,040; and
  5,042,794,496 bytes. The first two decisions were
  `NoEstimatedSafeConfiguration`; the third was `EstimatedCompatible`.
- App events record two prompt acceptances and two response completions. The
  operator reported that both prompts received responses.
- The observer ended with `error:ProcessCommandException`; its last sample was
  at `16:40:30.8960399Z`, before the first fit decision and both prompts. The
  sample data cannot establish memory use during inference or chat.

## Pilot 002 — model server sampled; observer stopped before chat

- Start: `2026-11-28T16:47:02.6763799+00:00`; preflight available memory:
  4,000,104,448 bytes; fit input: 3,534,491,648 bytes. Hardware inspection
  reported `CompletedWithWarnings`; the fit decision was `EstimatedCompatible`.
- Two prompt acceptance and completion events were recorded, and the operator
  reported two responses. The observer sampled a `llama-server` process but
  ended with `error:RuntimeException`; its last sample was
  `16:48:47.8213598Z`, before the first prompt at `16:48:52.5609371Z`.
- The original monitor record contains only the exception type; the exact
  cause cannot be established from it. Do not use its server sample as a
  complete-chat inference peak.

## Pilot 003 — observer sampled through both turns, with warnings

- Start: `2026-11-28T16:54:31.6816180+00:00`; preflight available memory:
  4,358,316,032 bytes; fit input: 4,101,545,984 bytes. Hardware inspection
  reported `CompletedWithWarnings`; fit decision: `EstimatedCompatible`.
- The event log has two prompt acceptance, first-text and completion events.
  Prompt 1: 1,407.50 ms to first text and 3,910.60 ms to completion. Prompt 2:
  1,820.56 ms and 3,634.39 ms respectively. These are app-side monotonic-clock
  durations, not proof of when text was rendered on screen.
- `llama-server` PID 24696 had three samples within prompt 1's event window and
  two within prompt 2's. Its highest sampled working set during those windows
  was 1,470,443,520 bytes. This is an individual process's working set, may
  contain shared pages, and is neither total app memory nor an exact peak.
- The saved summary reports 896 process rows and minimum available system
  memory of 1,877,753,856 bytes **over the whole session**, not specifically
  during inference. The observer returned `sampler_exited`.
- The summary flags `process_sample_unavailable` and
  `multiple_llama_servers_observed_in_same_sample`. Two short-lived processes
  disappeared before chat and the root-missing record followed app closure.
  Two server PIDs appeared in one sample after both responses; their roles
  were not independently established. A preliminary check of a portion of the
  app-process timestamps found an average gap of about 1.7 seconds; sampling
  is not guaranteed at precisely one-second intervals.

## DEV16-HARNESS-V2-001 — schema-v2 diagnostic failure

- Start: `2026-11-29T11:43:53.4825325+00:00`; preflight available memory:
  1,731,903,488 bytes. The operator had many applications open and closed some
  during the run.
- Four hardware inspections and fit decisions were recorded. Available-memory
  inputs were 1,659,072,512; 1,987,985,408; 2,800,758,784; and 3,789,844,480
  bytes. The first three decisions were `NoEstimatedSafeConfiguration`; the
  fourth was `EstimatedCompatible`.
- Both prompts produced first-text and completion events. Prompt 1 took
  1,612.04 ms to first text and 4,152.16 ms to completion. Prompt 2 took
  2,822.14 ms and 4,737.63 ms respectively. The screenshot supports the
  completed two-turn display.
- The observer stopped with `error:RuntimeException` before the prompt windows.
  Its diagnostic identifies a null-to-integer cast in the process-tree sampler.
  Windows had supplied an unrelated process row without a usable parent ID.
  Therefore, this run is not valid evidence of prompt-window memory or CPU.
- The sampler was changed to exclude process rows that do not have parseable
  process and parent IDs. A regression test recreates that condition without
  allowing the malformed row to be attributed to the measured tree.

## DEV16-HARNESS-V2-002 — final schema-v2 development validation

- Start: `2026-11-29T11:55:11.0184483+00:00`; preflight available memory:
  4,541,419,520 bytes; fit input: 4,614,004,736 bytes. The fit decision was
  `EstimatedCompatible`.
- Both prompts completed. Prompt 1 took 1,469.23 ms to first text and 4,051.86
  ms to completion. Prompt 2 took 3,589.42 ms and 5,526.21 ms respectively.
- The observer recorded 351 process rows across 97 collection snapshots; 350
  were successful and the final row was the expected `root_exited` observation.
  Mean observed cadence was 1.637 seconds. The monitor returned
  `sampler_exited`, app termination was recognised as normal, and the summary
  reported no issues.
- Exactly one `llama-server` identity was attributed within each prompt window.
  The sampled peak server working sets were 1,464,672,256 and 1,470,525,440
  bytes. Sampled peak private bytes were 344,551,424 and 346,177,536. These are
  process measures, not total application RAM or exact peaks.
- The event stream records the Q2_K model hash, CPU route, F16 key/value cache
  and a 2,048-token request at fit configuration and model load. It does not
  independently inspect the native engine's internal context.
- A privacy scan found none of the prompt or response text in the machine logs.
  The screenshot preserves visible response evidence separately. The repeated
  wording is consistent with the runtime's fixed seed and unchanged inputs.

## Evidence and next steps

Original event, sample, session, preflight, stop, monitor and summary files are
preserved with [checksums](../../experiments/raw-results/measurement-harness-pilots/SHA256SUMS.txt).
[Run manifests](../../experiments/manifests/measurement-harness-pilots/README.md)
record the scope and evidence links. Pilot 001's compatibility and chat
screenshots, Pilot 003's chat screenshot, and the two schema-v2 chat screenshots
are retained in their run folders; no screenshot was supplied for Pilot 002.

The development-laptop workflow now validates process attribution, normal app
exit, prompt timing, sampled process metrics, run ownership and privacy
boundaries. Before formal target-device work, run an 8 GB overhead pilot, test
all Q2/Q3 and 2K/4K context paths, and validate recovery on that device. Do not
interpret these development runs as controlled Q2/Q3 comparisons.
