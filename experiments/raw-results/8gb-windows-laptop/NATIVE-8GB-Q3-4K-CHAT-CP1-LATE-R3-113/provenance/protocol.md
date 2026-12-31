# E11 · Delayed title in a longer conversation

Use the pinned Q3_K_M 4,096-token CPU profile from the original E11 protocol,
with F16, REPACK on, cache RAM 0 and the captured thread and batch settings.
Run 109–114 in order, restarting Windows before each session. Keep AC power
connected, allow 180 seconds after boot and keep other applications closed.
Use the same model, runtime and runner throughout. Inspect the results after
each pair. Stop on any failed check and retain the affected run.

| Pair | First | Second |
| --- | --- | --- |
| 1 | 109, one checkpoint | 110, default 32 |
| 2 | 111, default 32 | 112, one checkpoint |
| 3 | 113, one checkpoint | 114, default 32 |

Use the same student questions in order. Each chat includes its own previous
answers. After turn four, wait one second and send the app's independent
32-token title request based on the first exchange only. Exclude the title
from subsequent history. This controlled delay tests interruption after the
first checkpoint may have been evicted. The normal app schedules titles
when idle. Check the actual limit in the engine log.

Finish the first regular turn with at least 3,000 formatted input tokens.
Allow up to 20 questions. Count before each request and reserve one token
within 4,096. Stop for review on an exhausted budget, truncation, invalid
title, missed target, 30-second startup deadline, 600-second response
deadline or sampled available memory below 512 MiB. Never retry a session ID.

## Comparison

Check the saved requests against prior streamed answers. Compare the title
and turn five separately. Report full input, processed tokens, prompt time
and generation speed. Compare actual prefixes, token counts and output
lengths before interpreting differences. Use logged restore and eviction
events to explain any rereading. A limit of 32 is a cap on retained copies.

Report after-turn private bytes and working set separately, in MiB, with
sampled peaks and minimum available RAM. Compare changes from the post-load
sample with retained checkpoint count times the logged size per copy.
This estimates checkpoint payload only. Compare each pair at common turns
and report final input lengths and ranges across pairs. Treat these as
native-server measurements on one laptop. Keep the calculator prediction
fixed before evaluating it against these observations.
