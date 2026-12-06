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
and extraction on Q2/2K with the versioned tool. The corrected prompt path,
other profiles and generation-time allocations remain unvalidated. Passing
the model-free tests alone is not an allocation-study result.

## Inputs and local outputs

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

`StartupOnly` waits for health readiness, records the loaded process and stops
the owned server without sending prompts. Pilot 002 validated this mode for
Q2/2K; normal native warmup still runs.
Without it, the script sends fixed short and token-counted near-full-context
requests. These are raw `/completion` diagnostics, not the app's chat-template
or quality evaluation. Prompt and answer bodies are not retained.

The stop rules remain 512 MiB available memory, 30 seconds to health readiness,
and 120 seconds per prompt. They are diagnostic rules, not deployment limits.
Pilot 001's 1,631-token prefill took 88.3 seconds, so review the long-prompt
protocol before using larger contexts; do not interpret a deadline as an OOM.

Existing run folders are refused. A failed request, low-memory stop or missing
allocation breakdown stops the sequence. Cleanup terminates only the process
tree created by that run. There is no automatic retry.

## Validation

Run `tests/testing/8gb/NativeMemoryStudy.Tests.ps1` from the repository. It
checks quoted paths, rejected configurations, the 512 MiB boundary, deadline
handling and actual owned-child cleanup without loading models. CI runs this
test separately from the app build. The working script and local evidence
remain separate until results are reviewed and exported with checksums.
