# E11 â€” Q3/4K conversation reuse

Prepared 22 December 2026. Run 028 is a native baseline on one Windows laptop.
Use Windows Restart after preparation, AC power, at least 180 seconds after
boot, and the same quiet desktop as the earlier native runs.

The runner derives from Invoke-NativeRepackComparison.ps1 and uses the same
pinned CPU helpers, allocation checks, power guard and 512 MiB available-memory
stop. Keep the captured 1.0.5.2 Q3 arguments, except for an ephemeral port
and log verbosity 4. Verify the default REPACK buffer and the checkpoint limit
from stderr. Leave cache RAM at zero. Use one server and one slot for eight
turns. No UI, title generation or other requests besides counts and chat.

Use the system instruction, message ordering, temperature 0.2, seed 42 and
streaming format from AtomicBotChatRequest. Count with the chat input-token
endpoint and reserve one token as in AtomicBotInferenceEngine. The client
buffers each streamed reply before parsing it. Wall time measures completion.
Eight student questions follow an offline PDF transfer from Wi-Fi to USB.
Use each question once with no padding. For planning, assume about 100 tokens
at turn one and 180 per subsequent exchange (roughly 145 answer tokens plus
35 for the next question and formatting). Estimated input totals before each
answer are 100, 280, 460, 640, 820, 1000, 1180 and 1360. Actual replies vary.
The app leaves cache_prompt unset. Measure reuse from the logs. The live
answer budget is 4095 minus the formatted count. Stop before generation if
the count reaches 4095 or after a length finish. Keep previous measurements
and record stopped-context-limit. Never drop history to make a turn fit.
The workload tests growing history and cannot establish typical student latency.
Append the actual assistant answer after every turn. Save each request and SSE
reply locally for subsequent identical-input replay.

Record private bytes, working set and available bytes after load and each
reply as well as periodic samples. Match prompt and decode timings by engine
task ID. Subtract prompt evaluation count from full templated input to estimate
skipped tokens. Check cache/restore logs before attributing reuse. Decode
tokens per second uses the engine decode count and elapsed milliseconds.
Retain all stderr, including checkpoint lines without task IDs. Review missing
timings, unexpected server settings, truncated replies or safety stops before
another session.

If successive checkpoints accumulate alongside sustained private-memory
growth, replay the baseline request bodies under limits 4, 1 and 0 on separate
boots. Count 028 as the 32 case only if the default and inputs are confirmed.
Compare prefill time and processed counts alongside memory. Review divergent
answers since replay could then invalidate the previously generated prefix.
A separate nonzero cache RAM comparison is optional. The baseline alone cannot
isolate the effect of that switch.


## Follow-up with title generation

028 is a best-case baseline for uninterrupted reuse. Plan a separate fresh
session with the same prompts and settings. After the first completed answer,
allow the one-second scheduling delay and issue one title request before
turn two. Use GgufChatCoordinator's exact title text, bounding the first
question and answer to 1500 characters each. Use the same engine and slot,
an independent history and the app's 32-token title cap. Keep title text out
of chat history. Record title timings separately. The app schedules pending
titles when idle and may retry. This comparison isolates one successful title
request. Check the next turn for changes in evaluated tokens, prefill time,
memory and checkpoint restores. Verify histories match before attributing a
difference to the title. Eviction is a hypothesis.

## 032 - Live history with checkpoints disabled

Run 031 produced a different second answer. Its third request supplied the
second answer from 028. The engine then reported full prompt reprocessing.
To test the effect of this mismatch, keep the settings from 031 and the
eight original user questions. Append each actual reply to the next request.
Send no title request. Verify each saved assistant message against the text
reconstructed from this session's streams. The input counts from 028 are
estimates only. The context guard and answer budget use live counts.

Compare cache_n, prompt_n and prompt_ms by turn, especially turn 3. Report
cached tokens as a fraction of formatted input when lengths differ. Check
for forced reprocessing in stderr. Recovery of reuse would support history
mismatch as an explanation. It would not explain the initial divergence in
answer wording. Keep the title test separate.

## 033 - Default checkpoints with one automatic title

Compare against live baseline 028. Use the same eight questions and append
the actual replies. Insert one independent title request after turn 1 as
described above. Save turn-title-request.json, turn-title.sse and
turn-title.json separately. Stop for review on an invalid or truncated
title. No retries. Confirm the server reports a default limit of 32.

Check that turn 2 has the same history as 028 before comparing cache_n,
prompt_n and prompt_ms. Check for restores and forced rereads. Keep title
cost separate from the eight chat turns. Compare subsequent reuse and
private memory. This tests one idle title request on the native server.

## 034 - Zero checkpoints with one automatic title

Repeat 033 with --ctx-checkpoints 0. Verify the disabled setting in stderr.
Compare against 032 for the title effect with zero checkpoints and 033 for
the checkpoint effect with a title. Check the first reply and turn 2 request
for equality before comparing counts. Report title costs separately and
check whether reuse recovers on turn 3. Counts after turn 2 can vary.

## 035 - One checkpoint with one automatic title

Use the live procedure from 034 with --ctx-checkpoints 1. Verify the limit,
the title request and the turn 2 history. Test whether one checkpoint
restores the same 38 tokens as 033 on both requests. Compare later reuse,
evictions and final private bytes with 033 and 034. Keep title timing separate.
