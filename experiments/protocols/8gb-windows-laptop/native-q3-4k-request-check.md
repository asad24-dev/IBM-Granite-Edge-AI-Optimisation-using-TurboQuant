# Q3/4K native request profile check

Run: `NATIVE-8GB-REQUEST-Q3-4K-008`. This procedure was prepared before
execution; the run completed on 9 December 2026 with decode coverage met.
See the [actual results](../../raw-results/8gb-windows-laptop/NATIVE-8GB-REQUEST-Q3-4K-008/README.md).

This completes the initial
native request set of Q2/Q3 at 2K/4K with the established explanation
workload. Use the unchanged E2A87587 diagnostic and verified Q3_K_M file.
No application build, instrumentation change or download is required.

## Settings and workload

Use context 4,096, CPU, F16 K/V, eight threads, batch/microbatch 128,
flash attention off, one slot, normal warmup, temperature 0 and seed 42.
Use the captured Q3-4096 native arguments plus trace verbosity 4.

Keep the short 11-token reference prompt from earlier runs, checking its
actual tokenizer count, and allow up to 128 predicted tokens. The long
input uses the same prefix, repeated unit and explanation suffix as the
[decode workload](native-long-input-decode-pilot.md). Tokenize the entire
input with special tokens included. Select at most 3,276 and at least
3,072 input tokens and reserve 128 output tokens below the 4,096 limit.
Record actual counts rather than assuming the Q2/4K result of 3,274 tokens.

Both requests remain independent raw `/completion` requests with
`cache_prompt=false` and normal EOS behaviour. Long decode coverage requires
at least 32 predicted tokens and generation time above 0.1 ms. EOS below
the output cap is acceptable when coverage is met; retain insufficient
coverage or failure without automatic retry.

## Deadlines and monitoring

Use startup 30 seconds, each tokenizer request 30 seconds, short completion
120 seconds and long completion 360 seconds. Retain approximately one-second
sampling and the 512 MiB available-memory stop floor. These are diagnostic
limits, not deployment requirements or student-facing response-time targets.

Q3/2K processed 1,635 input tokens in 107.200 seconds and generated 90
tokens in 14.483 seconds. Simple token-count scaling suggests about 215
seconds of prefill at the new input target and about 21 seconds for a capped
128-token decode at the earlier rate. The 360-second cap provides provisional
headroom and matches Q2/4K. Larger-context compute and background activity
may change the rate. A deadline stop is not evidence of OOM.

## Execution and review

Use Windows Restart, wait about three minutes, and close Granite, observers,
VS Code and browsers. Keep one ordinary PowerShell 7 terminal open. Run
only Q3-4096 with workload `notes-explanation`, deadline 360 and the new ID.
The script captures the environment, verifies prepared metadata/runtime,
sends both requests and cleans up its owned server. No separate observer
or app interaction is needed.

Compare startup buffers with session 003's Q3/4K reference: mapped weights
1,480.00 MiB, CPU_REPACK 352.12 MiB, KV 32 MiB, base recurrent 73.79 MiB,
compute 70.50 MiB and output 0.38 MiB. Check the new native log rather than
assuming the expected values.

Review counts, output stop reasons, decode coverage, native/client timings,
after-load/short/long snapshots, phase samples and checkpoint activity.
Compare with Q3/2K and Q2/4K, retaining differences in input/output lengths,
cache state and starting RAM. Context and long-input length both increase
relative to Q3/2K, so that comparison is not an isolated context-setting test.

Preserve unchanged originals with checksums and complete the
[run manifest](../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-REQUEST-Q3-4K-008.run-manifest.json)
before drawing together the four-profile native results. Repeated stability,
quality, accumulated chat, full-app/browser behaviour and app admission
calibration remain separate work.
