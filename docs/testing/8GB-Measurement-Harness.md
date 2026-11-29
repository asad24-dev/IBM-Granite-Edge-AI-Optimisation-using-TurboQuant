# 8 GB measurement harness — work in progress

This is an experimental, opt-in harness. It is not yet validated for formal
campaign runs. A compile-only build and isolated script checks do not prove
that the packaged application, its worker process, and the sampler work together.

## Package identity and local data

The planned experimental MSIX is `GraniteEdgeAI.Asad.Context2048Experiment`
version `1.0.5.2`. It has the same identity and publisher as the earlier
experimental `1.0.5.1` package. If Windows accepts it as an update, it replaces
that experimental package rather than installing a second copy, and its local
data is expected to be retained. Verify installation and data preservation;
do not assume rollback to an older version will work. The stable 1.0.5.0 fork
package has the separate `GraniteEdgeAI.Asad.Development` identity. Version
1.0.5.2 was installed alongside the stable package and used for five local
development-laptop pilots. The final schema-v2 run completed app events,
process sampling, prompt attribution, summary generation and normal-exit
handling without reported issues. That establishes local side-by-side operation, not
clean-machine or target-device validation. Do not assume rollback to an older
experimental version will work.

## Event and measurement boundaries

- `prompt_accepted`: the chat coordinator has accepted a request and set its
  generating state, before it saves the user and pending assistant messages.
- `first_response_text`: the first non-empty runtime text delta observed by the
  adapter. It is not a guarantee that text is already rendered on screen.
- `model_load_started`: the runtime client is about to be called with the
  recorded context, model hash, backend and cache types. `model_load_ready`
  means the client returned a ready session; this is evidence of the supplied
  context, not independent verification of the native engine's internal state.
- Fit configuration is recorded from the inspection-bound authority; the
  summary checks that a runtime request matches a recorded fit configuration.
- System available memory and individual process working set and private
  committed bytes are different measures. Sampling is requested once per
  second but collection work adds overhead, so the summary reports observed
  cadence. Sampled peaks can miss shorter spikes. Process working sets may
  include shared pages and must not be presented as a unique sum of model
  memory.
- `processSampleRows` counts process records, while `snapshotCount` counts
  distinct collection times. A snapshot can contain the app and several child
  processes, so these values are intentionally different.
- Process CPU is derived from CPU-time change divided by elapsed wall time.
  `100` means one logical processor was fully occupied during the interval;
  multi-threaded processes can exceed `100`. The summary reports sampled
  per-process and process-tree CPU values without treating them as total-system
  utilization.
- Prompt-window records separately report the server identities observed while
  each prompt was active, available system memory, and sampled server working
  set, private bytes and CPU. Zero or multiple server identities are explicit
  attribution issues rather than silently selecting a process.

Events and samples are identified by run and owner IDs. The event log is local
and does not include prompt or response contents. Missing, malformed or
foreign evidence is recorded as a summary issue. Review run files for local
paths and personal data before any commit.
The summary rejects event records missing required fields or valid clock and
process numbers, and rejects samples missing required columns or valid memory
values. Raw files are retained so excluded data can still be investigated.

The summary also flags a fit or runtime context that differs from the session
selection. Such a mismatch can be legitimate for an unsupported model or a
lower declared model limit, but it means the run is not evidence for the
requested matrix cell without further investigation.

If the monitor's PID or start time was not recorded, `Stop` retains the
activation marker and evidence and requests manual inspection. This avoids
assuming a watcher is gone, but automated recovery for that interrupted-start
case has not yet been implemented. Monitor-status records are accepted only
when their owner ID matches the current session.

Closing the verified app before `Stop` is a normal `root_exited` observation.
A live process reusing the recorded PID is a distinct `root_reused` issue.
Short-lived child exits remain visible because they can create gaps in process
measurements, but normal root exit is not reported as a sampling failure.

`Start` records non-personal machine facts, installed executable hash, hashes
of all four harness scripts, workload-profile ID and prompt-suite ID. For a
formal run, supply stable identifiers rather than leaving the two protocol IDs
as `unspecified`. Prompt and response contents remain outside telemetry and
must be preserved separately when response-quality evidence is required.

From the repository root, a formal session uses the same run ID for both
actions:

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\scripts\testing\8gb\Experiment.ps1 `
  -Action Start -RunId <RUN-ID> -ContextTokens 2048 `
  -WorkloadProfile clean-start-v1 -PromptSuiteId student-baseline-v1

# Open the experimental app, complete the prescribed procedure, then close it.

powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\scripts\testing\8gb\Experiment.ps1 `
  -Action Stop -RunId <RUN-ID>
```

The run directory is never overwritten. Review `summary.json`, the raw event
and sample files, and any separately captured response-quality evidence before
accepting a result.

## Development-laptop pilots

The separate [pilot log](Measurement-Harness-Pilot-Log.md) records the early
observer failures, the malformed-process-row diagnostic and the final clean
schema-v2 development validation. These are tool-validation pilots, not formal
8 GB campaign results.

## Validation still required

On the 8 GB target, pilot observer overhead and recovery before collecting
formal results. Then verify all four Q2/Q3 and 2K/4K combinations through
estimator and runtime admission, including insufficient-memory decisions. No
formal 8 GB matrix results are claimed by this implementation.
