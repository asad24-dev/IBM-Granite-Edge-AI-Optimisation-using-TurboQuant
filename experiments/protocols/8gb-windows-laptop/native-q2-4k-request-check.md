# Q2/4K native request profile check

Run: `NATIVE-8GB-REQUEST-Q2-4K-006`. This procedure was prepared before
execution; the run completed on 9 December 2026. Actual results are in the
[evidence notes](../../raw-results/8gb-windows-laptop/NATIVE-8GB-REQUEST-Q2-4K-006/README.md).

Use the same diagnostic script,
Q2 model and `notes-explanation` workload that completed pilot 005, now with
4,096 context tokens. No app build, new runtime or instrumentation change
is required.

## Settings and requests

Retain CPU, F16 K/V, eight threads, batch/microbatch 128, flash attention off,
one slot, normal native warmup, temperature 0 and seed 42. Use the captured
Q2-4096 runtime arguments, with trace verbosity 4 as in the previous runs.

The short request remains `Explain what a computer network is in three
sentences.` with up to 128 predicted tokens. The long request uses the same
reference-notes prefix, repeated unit and explanation suffix defined in the
[decode pilot protocol](native-long-input-decode-pilot.md). Tokenize the full
input, including special tokens, to select at most 3,276 and at least 3,072
tokens. Save the actual repetition count and input definition. Reserve up
to 128 output tokens below the 4,096 context limit.

The two independent raw `/completion` requests use `cache_prompt=false` and
normal EOS behaviour. Coverage requires at least 32 predicted long-output
tokens and generation time above 0.1 ms. Retain early termination or
insufficient coverage as an outcome rather than silently changing the task.

## Deadlines and stops

Retain startup 30 seconds, each tokenizer request 30 seconds, short request
120 seconds, approximately one-second memory sampling and the 512 MiB
sampled available-memory floor. Set `LongPromptDeadlineSeconds 360`.

Pilot 005's 1,635-token input took 91.981 seconds of prefill and its 128-token
generation took 18.844 seconds. Simple token-count scaling to 3,276 input
tokens suggests about 184 seconds of prefill before decode. Compute and
background variation can change that rate. The provisional 360-second cap
allows headroom; it is not a student-facing latency target. A deadline stop
does not establish OOM.

## Execution and review

Use Windows Restart, wait about three minutes and close Granite, observers,
VS Code and browsers. Retain one ordinary PowerShell 7 terminal. Run only
`Q2-4096`, workload `notes-explanation`, under the new session ID. The script
records its environment and verifies prepared runtime/model metadata before
starting. It sends both requests and cleans up its own server. No separate
observer, UI action or model download is needed.

Check effective context, counts and coverage before interpreting measurements.
Compare startup buffers with session 003's Q2/4K reference: mapped tensors
1,166.03 MiB, KV 32 MiB, base recurrent 73.79 MiB, compute 70.50 MiB and
output 0.38 MiB, with REPACK not reported. Read all new allocation lines
rather than assuming the expected values.

Review request timings, after-load/short/long snapshots, phase samples and
checkpoint messages. Compare the small-input reference and complete workload
with pilot 005, retaining starting-memory differences and cache conditions.
Because both configured context and long-input length increase, this is a
complete-profile check rather than an isolated context-setting experiment.

Preserve original files with checksums and complete the
[run manifest](../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-REQUEST-Q2-4K-006.run-manifest.json)
with actual outcomes before trying another profile. This run does not assess
answer quality, accumulated chat, browser workload or app admission limits.
