# Q2/2K long-input decode coverage pilot

Run: `NATIVE-8GB-REQUEST-PILOT-005`. This procedure was prepared before
execution. The run completed on 9 December 2026 with decode coverage met;
observations are in the [completed manifest](../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-REQUEST-PILOT-005.run-manifest.json)
and [raw evidence notes](../../raw-results/8gb-windows-laptop/NATIVE-8GB-REQUEST-PILOT-005/README.md).

Pilot 004 completed long
prefill but returned EOS after one predicted token. This separate workload
tests whether a long input can also yield enough predicted tokens for a
useful initial decode measurement. It is not a retry under the old run ID.

Keep Q2_K, context 2,048, CPU, F16 K/V, eight threads, batch/microbatch 128,
flash attention off, one slot, temperature 0 and seed 42. Normal warmup
runs. The short request and its 128-token cap are unchanged. Both requests
remain independent raw `/completion` requests with `cache_prompt=false`.
No app, chat template or separate observer is involved.

## Long workload

Select `LongPromptWorkload notes-explanation`. The prefix is `Reference
notes:` followed by a newline. Repeat the same fixed unit used by pilot 004,
including its final space:

```text
"A computer network connects devices so they can exchange information. "
```

After those notes, append this suffix, preceded by two newlines:

```text
Using the notes above, explain how two students can share a file over a computer network. Describe the sender, receiver and connection in at least four sentences.

Explanation: A computer network
```

The final incomplete sentence provides a continuation cue. This may support
longer generation; it is not a guarantee. The model retains normal EOS
behaviour. No minimum-token forcing, EOS suppression, altered sampling or
automatic prompt changes are introduced.

Tokenize the entire prefix, repeated notes and suffix together, including
special tokens. Choose the largest repeat count at or below 1,638 input
tokens, require at least 1,536, and reserve 128 output tokens below the 2,048
context limit. Save the exact definition and observed token count. Verify
the completion endpoint's evaluated count against that tokenizer count.

The output cap changes from 32 to 128 and the input wording changes from
pilot 004. This is a measurement-coverage probe, not a one-variable causal
comparison with the old prompt. Answer quality is not assessed.

## Coverage and stop rules

Decode coverage is met only if the native timing record reports at least
32 predicted tokens and generation time above 0.1 ms. The 32-token minimum
is a declared operational threshold for this pilot, not an industry standard
or evidence of sustained long-session performance. At pilot 004's short
generation rate it would provide roughly four seconds of decode activity.

If requests complete but the long output fails that threshold, retain
`completed-decode-coverage-insufficient` with the actual stop reason. Do not
change settings and rerun under the same ID. EOS before the 128-token cap
can still provide coverage if the threshold was reached.

Retain the 512 MiB sampled available-memory floor, approximately one-second
sampling, 30-second startup, 30-second per-tokenizer request, 120-second short
completion and 180-second long completion deadlines. Pilot 004's 91.158-second
long prefill plus a capped 128-token decode at its 8.393 tokens/second short
rate suggests about 106 seconds before other overhead; this motivates the
provisional deadline without promising completion or student-facing latency.

## Procedure and result

After preparing the final script, use Windows Restart and wait about three
minutes. Close Granite, observers, VS Code and browsers; keep one ordinary
PowerShell 7 terminal open. Run only Q2-2048 with the new ID and
`LongPromptWorkload notes-explanation`. The script sends both prompts,
samples memory, records timings/termination and cleans up its owned server.

Review startup, after-short and after-long snapshots, request-phase samples,
native allocations and checkpoint messages. Keep file-cache and background
memory variation visible. Completion wall times are not first-token times.
Predicted-token coverage does not provide separate prefill/decode memory
measurements or prove complete physical-RAM accounting.

Preserve raw files unchanged with checksums, then complete the planned
manifest. A useful outcome is either a bounded long-input decode measurement
or evidence that this raw workload still fails to produce sufficient output.
Neither outcome establishes minimum RAM, app admission accuracy, full-app
overhead, browser behaviour or repeatability.
