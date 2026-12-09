# Q2/2K native request-time pilot

## Purpose and scope

Run: `NATIVE-8GB-REQUEST-PILOT-004`. The procedure below was prepared before
execution. It completed on 9 December 2026; outcomes are in the
[run manifest](../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-REQUEST-PILOT-004.run-manifest.json)
and [raw evidence notes](../../raw-results/8gb-windows-laptop/NATIVE-8GB-REQUEST-PILOT-004/README.md).

Validate the revised native
diagnostic's request path and observe memory growth after startup. This is
one CPU Q2_K run at 2,048 tokens, not the chat-quality or stability matrix.
The packaged app and its observer remain closed. The script starts the
verified runtime, sends both requests and cleans up its own server.

Keep F16 K/V, eight threads, batch/microbatch 128, flash attention off,
one slot, normal warmup and the existing captured native options. Do not
change the safety reserve or app admission policy. The standalone diagnostic
does not exercise the app's admission gate.

## Requests and token budgets

Both requests use raw `/completion`, temperature 0, seed 42, non-streamed
responses and `cache_prompt=false`. They run in the same server process but
are independent requests, not an accumulating conversation. Neither applies
the app's chat template. Synthetic prompt definitions are saved; response
bodies are not retained by this script.

| Request | Input definition | Input budget | Maximum output tokens |
| --- | --- | --- | ---: |
| Short | `Explain what a computer network is in three sentences.` | Count with `/tokenize` and `add_special=true`; reject if input plus 128 would reach context capacity | 128 |
| Long | Prefix followed by repeated fixed practice notes, defined below | At most floor(2,048 × 0.8) = 1,638 tokens and at least floor(2,048 × 0.75) = 1,536; check actual token count | 32 |

Long prefix, shown as a quoted string to preserve its final space:

```text
"Read the following practice notes, then write one short summary sentence. "
```

Repeated unit, including its final space:

```text
"A computer network connects devices so they can exchange information. "
```

The script searches for the largest repetition count within the target,
using the server's actual tokenizer with special tokens included. It saves
the chosen repetition count and exact input count, then checks that the
completion endpoint reports the same input count. The long input plus its
32-token output allowance must remain below 2,048. The earlier pilot used
1,631 long-input tokens; that is a reference, not a substituted measurement.

An output limit is a ceiling, not a required output length. Preserve EOS,
limit and truncation metadata returned by the runtime. A one-token result
does not support a sustained generation-speed claim; the summary leaves
the generation rate null when tokens or timing resolution are insufficient.
Do not rerun or change the prompt merely to obtain a preferred answer.

## Deadlines and stop conditions

| Operation | Deadline |
| --- | ---: |
| Startup health readiness | 30 seconds |
| Each tokenization request | 30 seconds |
| Short completion request | 120 seconds |
| Long completion request | 180 seconds |

Pilot 001 processed 1,631 long-input tokens in 88.307 seconds; its short
request reported about 0.555 seconds of prefill and 12.563 seconds of
generation. The 180-second long-request limit leaves roughly twice the
observed long-prefill duration, including time for the capped output and
request overhead. It is a provisional diagnostic deadline, not an acceptable
student-facing response-time target. A timeout is not evidence of OOM.
This protocol does not authorise larger-context request runs with the same
deadlines.

Retain the 512 MiB available-physical-memory floor and approximately
one-second sampling. If memory crosses the sampled floor, a request fails,
the server exits, token counts disagree, or allocation extraction is
incomplete, retain the outcome and stop. No automatic retries. Sampling
cannot guarantee that every brief memory dip is caught.

## Measurements

- Native mapped weights, REPACK when reported, KV, recurrent, compute and
  output buffer sizes. An absent REPACK line is null/not-reported.
- System available physical RAM, committed memory, commit limit and system
  cache bytes; server working set, private bytes, CPU and identity; sampler
  working set/private bytes/CPU. Keep these different measures distinct.
- Forced snapshots after load, before each completion, after the short
  completion and after the long completion, plus interval samples during
  waiting. Keep sample phases and timestamps.
- Client-observed completion-request wall duration and native prefill and
  generation timings/token counts. Non-streamed requests do not measure
  time to first token or screen display time.
- Raw checkpoint creation, deletion, size and capacity messages, where the
  runtime reports them. Configured capacity is not an allocated-copy count.

Memory samples label the whole short or long request; they do not separate
prefill and decode memory exactly. Checkpoint messages can be compared with
sample timestamps, but a change in private bytes alone cannot identify the
exact allocation responsible. Two independent requests do not establish
long-conversation growth.

## Execution and review

1. Prepare the final script and planned manifest before Windows Restart.
2. After Restart, wait about three minutes. Close Granite, observers,
   VS Code and browsers; keep one ordinary PowerShell 7 terminal open.
3. Run the Q2-2048 profile without `StartupOnly`, explicitly specifying
   `LongPromptDeadlineSeconds 180` and the new session ID. The environment
   record captures preflight and the executed script hash. Models were
   hash-verified during preparation; run-start checks compare metadata.
4. Allow the script to finish or stop safely. Preserve all outputs before
   changing any setting. Do not open the app or another model concurrently.
5. Review input counts, stop reasons, timings, phase samples, allocation
   extraction and checkpoint logs. Compare startup buffers with session
   003 and process snapshots with this run's own after-load snapshot.
6. Export the unchanged files with checksums and complete the planned
   manifest using actual outcomes, including incomplete or stopped runs.

The useful result is a validated request-measurement path and an initial
description of memory growth for this workload. It is not a calibrated
minimum-RAM limit, output-quality assessment or release recommendation.
