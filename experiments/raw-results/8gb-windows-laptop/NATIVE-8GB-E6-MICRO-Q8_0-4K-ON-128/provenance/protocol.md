# E6 · One-checkpoint forecasts on new files

Use the [frozen E6 rule](memory-predictions.md#e6-with-one-checkpoint) from
d2726298. Run once per condition. Repeat only after no result or on request,
with a new ID and a fresh restart. Keep the first attempt. Review a low-memory
stop on H-Micro before any larger file. Review the need for 129 separately.

| Run | File | Repack | Fits from (MiB) | Does not fit below (MiB) |
| --- | --- | --- | ---: | ---: |
| 123 | H-1B Q4_1 | on | 1775 | 1707 |
| 124 | H-1B Q4_0 | on | 2299 | 1629 |
| 125 | H-Micro Q3_K_L | on | 2528 | 2422 |
| 126 | H-Micro Q4_K_M | off | 2819 | 2713 |
| 127 | H-Micro Q5_K_M | on | 3135 | 3029 |
| 128 | H-Micro Q8_0 | on | 4207 | 4101 |
| 129 | H-Micro Q4_K_M | on | 4099 | 2713 |

Download one file at a time from [the pinned catalog](memory-tool-files.json).
Check C: before each download and retain at least 4 GiB free. Verify length
and SHA-256 before preparation. Reuse the same file for 126 and 129. Delete
a model only after saving and checking its run and obtaining Asad's approval.

Use a fresh CPU server, 4,096 context, batch and microbatch 128, eight threads
for reading and generation, F16 K/V, Flash Attention off, one slot, normal
warmup, memory mapping, cache RAM 0 and --ctx-checkpoints 1. Use the exact
[037 request](../../raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-THREADS-P8-D8-R1-037/Q3-4096/request.json)
with SHA-256 3001DA7A076E177F0DDEE834272154E129D9EEEAFA3075A6423BC7441FB37369.
Require 3,276 formatted input tokens, seed 42, temperature 0, no prompt reuse
and up to 128 output tokens. Allow 30 s for startup, 30 s for token counting
and 900 s for the chat.

After preparation, restart Windows before each attempt. Keep AC connected,
the lid open and other apps closed. Wait at least 180 s after boot. Record
available RAM immediately before starting the server and classify it using
the table above. Sample about once per second. Stop below 512 MiB. Preserve
all logs, even on a stop. A full answer within the cap counts as finished.
Other interruptions give no result. If the repeat also reaches a time limit,
count it as not finished. This applies to any two consecutive timeouts across
startup (30 s), token counting (30 s) or chat (900 s), even at different
stages. A single health probe timeout during startup is not a run timeout.
Score each prediction using the recorded starting RAM.

Use -Repeat with the same E6 number after a no-result attempt. The runner
creates a new session ID with a -REPEAT-2 suffix and retains the initial
manifest and evidence. Further no-result attempts use increasing suffixes.
After reviewing a stopped or failed condition, use -ContinueAfterReview
with the next E6 number. The runner records the decision, prior session ID
and outcome in the power record, environment and summary. Neither switch
bypasses the restart, power or memory checks.

Report the measured post-load private bytes and working set, peak private
growth from load, available RAM, timing and outcome. Keep the frozen targets
and distinguish measured growth from the 100-token reference forecast.
