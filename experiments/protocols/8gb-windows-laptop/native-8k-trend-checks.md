# Native 8K allocation and request trend checks

Prepared on 12 December 2026. Startup session 009 subsequently completed
and was reviewed that day; [its record](../../raw-results/8gb-windows-laptop/NATIVE-8GB-ALLOC-8K-TREND-009/README.md)
confirms both startup profiles and the predeclared predictions. Request
session 010 also completed on 12 December, with both long inputs evaluated
at 6,552 tokens and decode coverage met. Its
[result](../../raw-results/8gb-windows-laptop/NATIVE-8GB-REQUEST-8K-TREND-010/README.md)
retains the raw exports and power-guard record. The procedure below retains
the predeclared settings and decision gates.

The initial Q2/Q3 × 2K/4K native request set is complete. The original
allocation-study plan also includes 8K trend points. These checks test the
growth calculation before changing the app's admission estimate. They do not
introduce an 8K option in the packaged app.

## Frozen configuration

Use the existing E2A87587 diagnostic revision, the verified Q2_K and Q3_K_M
files, and the staged CPU runtime from package 1.0.5.2. For each model the
runner derives 8,192 context from its captured 4,096-token command, changing
context and the temporary loopback port. Keep CPU, F16 K/V, eight threads,
batch 128, flash attention off, one slot, normal native warmup and trace
verbosity 4. Preserve the original command in the result.

Use Windows Restart, wait at least three minutes, and close Granite, its
observer, VS Code and browsers. Keep one ordinary PowerShell 7 terminal open.
The runner captures preflight and process/system samples itself. Do not run a
second observer, clear the Windows file cache, or rehash the entire models
during measurement. These are quiet-start observations, not verified cold-cache
tests. Capture the starting RAM and profile order; the second profile shares
the same boot and follows the first, rather than being an independent restart.

## Gate 1: startup allocations

Run `NATIVE-8GB-ALLOC-8K-TREND-009` with profiles `Q2-8192`, `Q3-8192`,
in that order, and `-StartupOnly -RequireFreshRestart`. No user completion
requests are sent; the runtime's normal warmup remains enabled.

Record health readiness, the full native log, command, startup buffer split,
after-load working set/private bytes, system available memory, sampler
footprint and cleanup outcome. Startup has a 30-second deadline, sampling
is approximately once per second, and the available-memory stop is 512 MiB.
The runner stops the sequence after a failure; preserve that result and review
it before issuing another command.

Prospective checks for each profile:

- Attention KV: 64 MiB, from four attention layers with F16 K/V at 8K.
- Base recurrent state: 73.79296875 MiB, from the recorded single-cell F32
  state dimensions. This excludes request-time checkpoint copies.
- Compute: 136.5 MiB, extrapolated from 37.5 MiB at 2K and 70.5 MiB at 4K.
  This was an empirical prediction to test, not a source-proven allocation.
- Compare mapped weights, Q3 CPU_REPACK and output buffers with their earlier
  logs; do not assume they stay constant. An absent optional REPACK line is
  not a measured zero.

Read the resulting commands and native logs to confirm the effective context
and other settings. A failed prediction is useful evidence and must not be
replaced by an assumed number. If required allocations are missing, a deadline
or memory stop occurs, or cleanup is incomplete, resolve the cause before Gate 2.

## Gate 2: request-time trend

Only after reviewing Gate 1, run `NATIVE-8GB-REQUEST-8K-TREND-010` with the
same two profiles and a new quiet Restart. Use `notes-explanation`, normal EOS,
temperature 0, seed 42, `cache_prompt=false` and non-streamed `/completion`.
The short and long inputs are independent requests in one server process.

Launch through `Invoke-AwakeNativeMemoryStudy.ps1` to hold a temporary Windows
idle-sleep/display request while the unchanged diagnostic runs. Keep the charger
connected and lid open; do not manually put Windows to sleep. The wrapper
releases its request in `finally` and changes no permanent power settings.
Its separate `WorkRoot/power-guards/<session>.json` record identifies the wrapper
and frozen runner hashes and records release. The sampler's footprint includes
the wrapper in the same PowerShell process. Record and review any sampling
gaps; the awake request does not guarantee protection from every power event.

Retain the earlier short prompt, with its tokenizer-verified input count and
128-token output cap. For the long prompt, retain the prefix, repeated notes
and explanation suffix from the
[decode workload](native-long-input-decode-pilot.md). Tokenize the complete
input including special tokens; target at most 6,553 and at least 6,144 input
tokens, reserving 128 output tokens below 8,192. Save actual input/output counts,
stop reasons, server prefill/decode times and client request durations. Decode
coverage requires at least 32 predicted tokens and generation time above 0.1 ms.

Keep startup 30 seconds, each tokenizer call 30 seconds, short completion
120 seconds, and set the long completion deadline to 900 seconds per profile.
Q3/4K measured 221.398 seconds of prefill for 3,274 input tokens and 15.095
seconds of generation for 122 tokens. Simple scaling to the 8K input target
suggests roughly 443 seconds of prefill plus 16 seconds for 128 output tokens.
The 900-second bound allows for changed throughput; it is neither a prediction
of completion nor a student response-time target. A timeout is not an OOM.

Preserve the same sampling and 512 MiB stop. Review checkpoint creation,
invalidation and replacement in the logs, along with sampled memory through
load, short prefill/decode and long prefill/decode. Changing context also changes
the long-input length, so these are workload-scaled trend checks, not an isolated
test of context allocation.

## Outputs and decision

Export each session's original files without editing them, retain checksums,
complete its planned manifest and add the test-log entry. Then regenerate the
[three-way comparison](../../processed-results/8gb-windows-laptop/native-estimator-comparison/README.md).
That table keeps the current app reconstruction, hybrid component calculations
and native logs separate. Working set and private bytes remain separate process
observations, not additional terms to add to native allocations.

These sessions close the remaining 8K trend measurements in the native study
if they complete and are reviewed. They do not establish the minimum free RAM
for the full app. The next engineering gate is a candidate estimator with
explicit recurrent/backend terms, followed by fresh packaged-app checks to
measure UI/worker overhead and any overlapping model sessions. Keep the
existing admission policy and safety reserve unchanged until that validation.
