# Native memory diagnostics for the 8 GB campaign

`Invoke-NativeMemoryStudy.ps1` is an experimental Windows PowerShell 7 tool.
It stages the exact CPU runtime from experimental package 1.0.5.2, verifies
the two pinned models, captures live app command lines, and runs standalone
native diagnostics with memory monitoring. It does not change the app.

## Status

The original local prototype completed pilot `NATIVE-8GB-ALLOC-PILOT-001`.
Requests and process sampling worked, but default native logging omitted
allocation messages. Its exact source is retained with that pilot's evidence.

This revision adds trace logging (`--log-verbosity 4`), termination metadata,
generation-rate qualification and an explicit incomplete-allocation outcome.
It also removes machine-specific defaults and provides `-StartupOnly`.
Pilot `NATIVE-8GB-ALLOC-PILOT-002` subsequently confirmed startup-only logging
and extraction on Q2/2K with the initial versioned tool. At that point the
corrected prompt path and generation-time allocations were unvalidated. Session
`NATIVE-8GB-ALLOC-STARTUP-003` subsequently completed all four Q2/Q3 and
2K/4K startup profiles. Review of its raw logs found an additional Q3
CPU_REPACK buffer, which the original four-field summary did not extract.
Output buffers likewise required separate extraction in the reviewed records.

The current revision explicitly extracts output and CPU_REPACK alongside the
original four fields. Saved-log checks and model-free tests validated this
parser change. `NATIVE-8GB-REQUEST-PILOT-004` then completed both Q2/2K
requests on the target device with token-count checks, wall timings and
memory samples. The short output reached its cap; the long output returned
EOS after one predicted token, so sustained long-input generation remains
unmeasured. Historical exports retain their original schema and tool hashes.
Passing model-free tests alone is not a new allocation-study result.

The workload extension adds the opt-in `LongPromptWorkload notes-explanation`
used in pilot 005. Its input ends with an explanation continuation cue,
allows 128 output tokens and requires at least 32 predicted tokens for decode
coverage. Model-free tests passed and pilot 005 completed on the device with
1,635 input tokens and 128 predicted tokens, meeting the coverage threshold.
The unchanged revision then completed Q2/4K requests in
`NATIVE-8GB-REQUEST-Q2-4K-006`, with 3,274 long-input and 128 predicted tokens.
Q3/2K then completed in `NATIVE-8GB-REQUEST-Q3-2K-007`, with 1,635 input
and 90 predicted long-output tokens, EOS termination and coverage met.
Q3/4K completed in `NATIVE-8GB-REQUEST-Q3-4K-008`, with 3,274 input and
122 predicted long-output tokens, EOS termination and coverage met. All four
initial native request profiles now have one completed run with this workload;
the comparison does not establish repeated app stability or operating limits.
The default `notes-summary` retains pilot 004's original input and 32-token
output cap. Pilot 004's exact executed script and test revision are archived
with its evidence so their original hashes remain reproducible.

## Inputs and local outputs

The 8K trend sessions 009 (startup) and 010 (requests) subsequently completed
for both models. The [six-profile comparison](../../processed-results/8gb-windows-laptop/native-request-six-profile-comparison.md)
extends the initial native measurements to 8K. This is still one observation
per profile and does not validate the full app's admission policy.

`Invoke-AwakeNativeMemoryStudy.ps1` is an optional Windows launcher for these
long 8K request checks. It holds a temporary system/display execution request
on a dedicated thread and releases it in `finally`; no permanent power-plan
setting changes. It pins the E2A87587 diagnostic hash, retains the 900-second
long deadline and writes a separate `WorkRoot/power-guards/<run ID>.json` with
wrapper/runner hashes and release status. Its footprint is included in the
same sampled PowerShell process. Keep the charger connected and lid open;
the guard cannot override explicit sleep, lid closure or all system policy.
Session 010 validated its use through both completed profiles and release.

Use `-ValidateOnly -WorkRoot <local root>` to check guard acquisition and
release without loading a model or creating a run. The launcher is implemented
using [SetThreadExecutionState](https://learn.microsoft.com/en-us/windows/win32/api/winbase/nf-winbase-setthreadexecutionstate).

Use 64-bit PowerShell 7 on Windows. Keep `WorkRoot` outside the repository's
immutable raw-results folders. It holds `prepared.json`, the staged runtime,
captures and local results. Never add the staged executables, DLLs or models
to Git. `ResultsRoot` optionally changes where new session folders are created.

For a new device, supply the actual installed package and existing model paths:

```powershell
./Invoke-NativeMemoryStudy.ps1 -Action Prepare -WorkRoot C:\granite-study `
  -PackageRoot '<installed 1.0.5.2 package directory>' `
  -Q2Path '<existing Q2_K GGUF>' -Q3Path '<existing Q3_K_M GGUF>'
./Invoke-NativeMemoryStudy.ps1 -Action Capture -WorkRoot C:\granite-study
./Invoke-NativeMemoryStudy.ps1 -Action Validate -WorkRoot C:\granite-study
```

`Capture` watches app-launched CPU servers; manually operate the app to obtain
the four Q2/Q3 × 2K/4K settings. It does not start a model itself. `Validate`
checks runtime hashes, unchanged model metadata, helper APIs and the server's
version command without loading model weights. Full model hashes are checked
during preparation; later metadata checks do not constitute a fresh rehash.

For an existing prepared workspace, use a new session ID:

```powershell
./Invoke-NativeMemoryStudy.ps1 -Action Run -WorkRoot C:\granite-study `
  -SessionId NATIVE-8GB-ALLOC-PILOT-002 -Profiles Q2-2048 `
  -StartupOnly -RequireFreshRestart
```

Close Granite and other model servers first. `RequireFreshRestart` requires
Windows to have booted after preparation, settings capture and modification
of this script. It does not establish a cold file cache. The script retires
only a startup marker matching its own recorded setup session; unrelated
sessions are refused. It uses the repository's existing ownership module.

## What Run records

The command, environment, stdout/stderr, system and process samples, allocation
lines and summaries are saved per session. Memory is sampled approximately
once per second, including the sampler's footprint. Brief spikes can be missed.
System cache bytes do not identify model-file residency. Working set and
private bytes must not be added as separate physical allocations.

New summaries and CSVs add `outputMiB`, `repackMiB`, `repackCaptureStatus`
and `allocationCaptureIssues`. Mapped model, KV, recurrent, compute and
output buffers each require one native line. CPU_REPACK is optional: no
line gives a null value and `not-reported` status, not a measured zero.
Duplicate, missing required or unrecognised buffer allocations produce
`incomplete-needs-review` and stop an otherwise successful sequence.
A successful parse uses `reported-components-extracted`; that status does
not claim complete physical-memory accounting. Older raw summaries with
`four-components-extracted` remain unchanged.

`StartupOnly` waits for health readiness, records the loaded process and stops
the owned server without sending prompts. Pilot 002 validated this mode for
Q2/2K; normal native warmup still runs.
Without it, the script sends fixed short and token-counted near-full-context
requests. These are raw `/completion` diagnostics, not the app's chat-template
or quality evaluation.

Synthetic prompt definitions are retained: `short-prompt-definition.json`
stores the fixed short input and token count; `long-prompt-definition.json`
stores the prefix, repeated unit, repeat count and actual token count.
Generated answer bodies are not retained. Both completion input counts are
checked against `/tokenize` with special tokens included. Requests are
independent, with `cache_prompt=false`, in one server process. After-short
snapshots and client-observed completion-request wall durations are added
to the summary; these non-streamed requests do not measure first-token time.

For `notes-explanation`, the suffix participates in tokenization and the
128-token output allowance participates in the context-budget check. The
saved definition records prefix, repeated unit, suffix, repeat count, output
cap and coverage threshold. Normal EOS behaviour is retained. An output
below the declared coverage minimum gives
`completed-decode-coverage-insufficient`, stops the sequence and preserves
the actual response metadata. This distinguishes a completed request from
a useful long-input decode measurement.

The stop rules retain 512 MiB available memory and 30 seconds to health
readiness. Tokenizer requests have a 30-second deadline; short completions
have 120 seconds. `LongPromptDeadlineSeconds` defaults to 180 seconds and is
explicitly recorded in the environment and long-prompt definition. This
Q2/2K pilot allowance is based on pilot 001's 88.3-second long prefill and
is not a student-facing latency target. Review the request protocol before
using larger contexts; do not interpret a deadline as an OOM.

The [request-time pilot protocol](../../protocols/8gb-windows-laptop/native-request-time-pilot.md)
defines the workload used in pilot 004. Prepare any revised script before Restart;
historical tool hashes and results must retain their original values.

Existing run folders are refused. A failed request, low-memory stop or missing
allocation breakdown stops the sequence. Cleanup terminates only the process
tree created by that run. There is no automatic retry.

## Validation

`New-NativeEstimatorComparison.ps1` is a separate offline audit tool. It reads
the active C# policy constants, recorded Granite hybrid dimensions and preserved
native logs to produce a component CSV, profile JSON, input-hash provenance and
a readable comparison. It starts no models and changes no application policy.
The hybrid KV/recurrent calculations are structural; compute is an empirical
2K/4K fit with an unvalidated 8K extrapolation. It does not claim a calibrated
total or minimum RAM requirement.

```powershell
./experiments/scripts/8gb-windows-laptop/New-NativeEstimatorComparison.ps1
```

The default destination is the campaign's processed-results
`native-estimator-comparison` folder. Existing derived outputs are refused unless
`-ReplaceDerived` is supplied; raw results are only read. The corresponding
`NativeEstimatorComparison.Tests.ps1` checks the source-policy reconstruction,
independent reference arithmetic and recorded recurrent layout without models.
The [8K protocol](../../protocols/8gb-windows-laptop/native-8k-trend-checks.md)
defines the next gated native measurements using the unchanged diagnostic.

Run `tests/testing/8gb/NativeMemoryStudy.Tests.ps1` from the repository. It
checks quoted paths, rejected configurations, four saved-log allocation
fixtures, missing/duplicate/unrecognised buffers, locale-independent decimal
parsing, the 512 MiB boundary, deadline handling and actual owned-child
cleanup without loading models. CI runs this
test separately from the app build. The working script and local evidence
remain separate until results are reviewed and exported with checksums.

## Native 4K repetitions

The [repetition protocol](../../protocols/8gb-windows-laptop/native-4k-repetitions.md)
reuses the unchanged native diagnostic. Its awake launcher now supports 4K
(360-second long deadline) as well as the historical 8K defaults (900 seconds).
Use `-RunManifestPath` for planned 4K repetitions: this checks the declared ID,
profile, tool/capture identity, fresh unused boot, settling interval and AC power.
Only one profile runs per repetition session. The launcher retains a separate
power/boot record, releases its lock and power request on failure, and refuses
to overwrite a run. `-ValidateOnly` starts no inference and writes no run record.

Run `tests/testing/8gb/NativeRepetition.Tests.ps1` for launcher, restart, manifest,
no-overwrite and real failure-path cleanup checks without model inference.
Historical session 010 retains its original launcher SHA and source revision;
the new manifests identify the revised launcher separately. No application
policy, model or native diagnostic change is part of repetition preparation.

`New-NativeRepetitionComparison.ps1` calculates the completed cohort's means
and min–max values from checksummed raw files. It gives each numbered run equal
weight, excludes first-use/historical references from pooling, keeps unreported
REPACK values null and includes phase-specific sampled peaks. It starts no
inference and writes only derived outputs. Run it from the repository; use
`-ReplaceDerived` to refresh the existing comparison. Its focused calculation
tests are `tests/testing/8gb/NativeRepetitionComparison.Tests.ps1`.

## Smaller-model compatibility preparation

`Invoke-NativeSmallModelCheck.ps1` provides `Predict`, `Validate`, `Prepare`
and `Run` for the exact official candidates in the
[Step 3 protocol](../../protocols/8gb-windows-laptop/native-small-model-compatibility.md).
It reuses hash-pinned sampling/request helpers with separate planned manifests.
Download weights outside Git; the tool does not download them. Predictions and
model-free validation do not establish runtime compatibility.

`-RequestFormat chat` uses the app's chat/count endpoints with a user-only
message, while retaining deterministic native diagnostic sampling parameters.
The plain completion mode remains explicit. Preparation files include the
format and source-hash prefix, so a revised tool does not overwrite earlier
model-verification records. Resolve the local request-format diagnostic before
formal checks 018/019.

`NativeSmallModelCheck.Tests.ps1` checks independent arithmetic, official source
identity, invalid layouts, size/hash rejection and independent cleanup after
injected disposal errors. Real startup/request behaviour remains subject to
the planned target-device checks.

## REPACK on/off pilot

`Invoke-NativeRepackComparison.ps1` reuses the pinned native sampler, request
and workload functions plus the independent resource-cleanup helper. It leaves
both earlier collectors unchanged. `Validate` checks local inputs without
inference; `Prepare` verifies Q3 before Restart and saves a source-specific
record; `Run -RepackMode on|off` requires its planned manifest and a fresh boot.

The [REPACK protocol](../../protocols/8gb-windows-laptop/native-repack-comparison.md)
defines runs 020/021, plain-completion workloads and the matched 600-second
long-request bounds. `NativeRepackComparison.Tests.ps1` checks one-flag-only
arguments, quoted paths, manifest identity/mode/deadline and missing-versus-zero
buffer reports without models. No application rebuild or download is required.

`compare_repack_repetitions.py` is an offline Python 3 standard-library analysis
of the six predefined sessions. It verifies all 108 original hashes and matching
inputs, excludes the pilot and exports per-run values, paired differences,
mean/min/max, CSV and input provenance. Use `--output <new-directory>` to
regenerate without replacing existing results. The focused model-free arithmetic
checks are `tests/testing/8gb/test_repack_statistics.py`.

### Read-only GGUF REPACK audit

`inspect_gguf_repack.py --model "Q3=PATH_TO_VERIFIED_GGUF" --output NEW_JSON`
reads GGUF v3 metadata and tensor descriptors without loading weights into an
inference engine. Repeat `--model LABEL=PATH` for each verified input. Its bounded
AVX2 candidate filter and operator checks are documented in the
[source/tensor audit](../../processed-results/8gb-windows-laptop/native-repack-tensor-audit/README.md).

### Memory calculation from GGUF headers

`predict_gguf_memory.py --candidates REGISTER_JSON --models FOLDER --output NEW_JSON`
reads each GGUF header and calculates the engine memory at 4K with repacking on
and off. It loads no weights and starts no engine, so a copy of the file cut
after the header is enough. The rules cover the pinned engine on an AVX2 CPU
with Granite 4.0 hybrid models only. They never count a second copy of the word
table. That is right for the 11 recorded files, but too low for a file that
stores this table as Q4_K or Q4_0. See the
[predictions](../../protocols/8gb-windows-laptop/memory-predictions.md).

`check_memory_formulas.py --facts FACTS_JSON --output NEW_DIRECTORY --through-run 84` compares
those rules with the saved native runs. `--from-run` sets the first run. See the
[results](../../processed-results/8gb-windows-laptop/native-memory-formula-check/README.md).

### Comparison with other memory estimates

`capture_memory_tools.py --register REGISTER_JSON --headers FOLDER --engine LLAMA_SERVER --parser GGUF_PARSER --output NEW_JSON`
saves the estimates of gguf-parser and the engine's own `--fit` option. It uses
the GGUF headers with an empty tail, so no weights are needed or loaded. It needs
Windows. For each file in `memory-tool-files.json`, save the first 4,000,000 bytes
under its filename: `curl.exe -L -r 0-3999999 -o FILENAME DOWNLOAD_URL`.

`compare_memory_tools.py --register REGISTER_JSON --facts FACTS_JSON --tools TOOLS_JSON --sessions SESSIONS_CSV --output NEW_DIRECTORY`
adds the llmfit, RAMP and app formulas and compares them all with the saved runs.
`predict_gguf_memory.py` writes the facts from the same register and headers. See the
[results](../../processed-results/8gb-windows-laptop/native-tool-comparison/README.md).

`capture_compute_sizes.py --register REGISTER_JSON --headers FOLDER --engine LLAMA_SERVER --output NEW_JSON`
saves the compute buffer size that `--fit` reports for three models, three contexts
and two micro-batches, with flash attention off and on. See the
[results](../../processed-results/8gb-windows-laptop/native-compute-sizes/README.md).

`extract_chat_requests.py --output NEW_CSV` lists every chat request in the saved engine
logs, with the checkpoints that the engine restored, erased, dropped and saved. The tests of the
chat forecast use it. `--sessions` takes the table of other runs. See the
[results](../../processed-results/8gb-windows-laptop/native-chat-requests/README.md).

## E11 native Q3/4K conversation reuse

Runs 028-035 cover checkpoint limits, replay, live conversation history
and a separate title request. See the [protocol](../../protocols/8gb-windows-laptop/native-chat-reuse.md),
[runner](../../scripts/8gb-windows-laptop/Invoke-NativeChatReuse.ps1)
and [comparison with per-run evidence](../../processed-results/8gb-windows-laptop/native-chat-reuse/README.md).
Each run preserves its own runner and planned manifest under provenance.

### E4/E10 batch and Flash Attention

See the [protocol](../../protocols/8gb-windows-laptop/native-batch-flash.md)
and [results](../../processed-results/8gb-windows-laptop/native-batch-flash/README.md).
The thread runner uses the settings block to select the fixed pair. Each
evidence directory preserves its own runner and planned manifest. The
completed manifests describe historical runs and cannot be replayed in place.

### E9 part C, model weight residency

[Invoke-NativeRepackResidency.ps1](Invoke-NativeRepackResidency.ps1) uses
[NativeResidencyMemory.cs](NativeResidencyMemory.cs) to sample the owned
server and trim its working set between two identical chat requests. See
the [protocol](../../protocols/8gb-windows-laptop/native-repack-residency.md)
and [results](../../processed-results/8gb-windows-laptop/native-repack-residency/README.md).
The archived plans identify the settings and source hashes used in each run.
