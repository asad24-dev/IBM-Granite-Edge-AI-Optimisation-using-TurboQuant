# Q3/2K native request profile check

Run: `NATIVE-8GB-REQUEST-Q3-2K-007`. This procedure was prepared before
execution; the run completed on 9 December 2026 with decode coverage met.
See the [actual results](../../raw-results/8gb-windows-laptop/NATIVE-8GB-REQUEST-Q3-2K-007/README.md).

Use the same E2A87587 diagnostic
script and `notes-explanation` workload as Q2/2K pilot 005, changing the
model file to the verified Q3_K_M quantisation. Q2 and Q3 represent the same
base architecture, not different parameter-count models.

## Fixed settings and requests

Retain context 2,048, CPU, F16 K/V, eight threads, batch/microbatch 128,
flash attention off, one slot, normal warmup, temperature 0 and seed 42.
Use the captured Q3-2048 native arguments plus trace verbosity 4.

The short request remains `Explain what a computer network is in three
sentences.` with a 128-token output cap. The long request uses the exact
prefix, repeated unit and explanation suffix in the
[decode workload protocol](native-long-input-decode-pilot.md). Tokenize the
whole input including special tokens, targeting at most 1,638 and at least
1,536 input tokens. Reserve 128 output tokens below the 2,048 context limit.
Save actual counts; do not substitute Q2's observed 1,635 tokens.

Both requests are independent raw `/completion` requests in one server
process, with `cache_prompt=false` and normal EOS behaviour. Coverage
requires at least 32 predicted long-output tokens and generation time above
0.1 ms. Shorter output remains a retained coverage result, not an automatic
retry or proof of an application fault.

## Limits and review

Use the same 2K deadline as pilot 005: long completion 180 seconds, short
completion 120 seconds, each tokenizer request 30 seconds and startup
30 seconds. Retain approximately one-second sampling and the 512 MiB
sampled available-memory floor. Q3 speed is not assumed equal to Q2;
retain any deadline or safety stop before changing the procedure.

Use Windows Restart and wait about three minutes. Close Granite, observers,
VS Code and browsers; retain one ordinary PowerShell 7 terminal. Run only
Q3-2048 with `LongPromptWorkload notes-explanation` and the new session ID.
The script captures the environment, verifies prepared identities/metadata,
sends both requests, records measurements and cleans up its owned server.
No model download, app rebuild or separate observer is required.

Compare startup buffers with session 003's Q3/2K observations: mapped weights
1,480.00 MiB, additional CPU_REPACK 352.12 MiB, KV 16 MiB, base recurrent
73.79 MiB, compute 37.50 MiB and output 0.38 MiB. Verify the new log, including
REPACK, rather than assuming the expected values.

Then review token-count agreement, stop reasons, coverage, request timings,
after-load/short/long snapshots, phase samples and checkpoint messages.
Compare with Q2/2K while retaining background-memory and cache differences.
One run cannot establish causal performance differences, answer quality or
repeatability.

Preserve original files unchanged with checksums and complete the
[run manifest](../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-REQUEST-Q3-2K-007.run-manifest.json)
before trying the remaining Q3/4K profile. App admission, browser workload
and accumulated-conversation behaviour remain separate work.
