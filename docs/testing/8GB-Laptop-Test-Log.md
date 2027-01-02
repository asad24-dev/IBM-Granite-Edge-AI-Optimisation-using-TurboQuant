# 8 GB laptop test log

## Purpose and rules

This is the running physical-device record for Granite on the target 8 GB
Windows laptop. It distinguishes an application screen or prediction from a
successful local-inference run. Do not change a recommendation, memory reserve,
or supported configuration based on a single record.

For every model run, retain the exact error text and useful screenshots or logs.
A run is successful only if the model loads, answers the fixed short prompt,
remains responsive, and leaves reasonable Windows headroom.

This readable log is paired with the structured campaign records in
[`experiments/manifests/8gb-windows-laptop/`](../../experiments/manifests/8gb-windows-laptop/README.md).
The campaign uses its own identifiers and does not alter or reuse the frozen
16 GB route-campaign records.

## Device baseline

| Field | Observed value |
| --- | --- |
| Device | Lenovo 82QC |
| Operating system | Windows 11 Home, version 10.0.22631, build 22631, 64-bit |
| CPU | 12th Gen Intel(R) Core(TM) i3-1215U; 6 cores, 8 logical processors |
| Installed RAM | 8,301,043,712 bytes (7.73 GiB) |
| Graphics | Intel(R) UHD Graphics; driver 32.0.101.6129 |
| Repository clone | `C:\Users\Asad\src\granite` |
| Repository commit | `489a6f0d393c8a7c5e800a367c4d889099f40bcd` |
| Packaged application | Granite 1.0.4.0 setup package; bundle hashes and dependency signatures passed before installation |

The reported graphics adapter-memory value is not treated as proof of dedicated
or usable inference VRAM. Initial testing is CPU-oriented.

## Run records

### APP-8GB-BASE-001 — packaged application launch baseline

| Field | Record |
| --- | --- |
| Date/time | 2026-10-20 12:38:12 Europe/London |
| Windows last boot | 2026-10-20 10:44:02 |
| Available RAM before model load | 1,147 MiB |
| Free storage on C: | 19.28 GiB |
| Application action | `Setup-Granite.ps1 -Step Launch` in ordinary PowerShell |
| Result | Passed: Granite visibly opened to **Choose a model**. |
| Model loaded | No — no model was downloaded, imported, or loaded. |
| Selected configuration | None. The displayed catalogue initially showed Granite 4.0 H Micro, `Q4_K_M`, Balanced, 1.94 GB. |
| Screenshot evidence | Opening screen captured in the session record. |
| Interpretation | Application launch only. This is not evidence of model inference or 8 GB configuration support. |

### Preflight for APP-8GB-HM-Q2-001

| Field | Record |
| --- | --- |
| Date/time | 2026-10-20 13:40:24 Europe/London |
| Windows last boot | 2026-10-20 13:38:55 |
| Available RAM | 2,024 MiB |
| Free storage on C: | 19.43 GiB |
| Interpretation | A post-reboot measurement. Available RAM increased by 877 MiB compared with `APP-8GB-BASE-001`; it is not a model-load or inference measurement. |

## APP-8GB-HM-Q2-001 — H Micro Q2_K inspection attempt

| Field | Intended value |
| --- | --- |
| Test ID | `APP-8GB-HM-Q2-001` |
| Model | IBM Granite 4.0 H Micro GGUF, `Q2_K` (Maximum efficiency) |
| Expected file size | 1,226,247,840 bytes (~1.14 GiB) |
| Backend | CPU-oriented; record the exact backend shown by Granite |
| Cache/context | Record only the configuration actually offered and selected; start with a small context |
| Fixed prompt | `Explain what a computer processor does in two sentences.` |
| Success condition | Loads, returns a coherent short response, remains responsive, and does not leave Windows obviously memory-starved. |

**Observed result:** the app reached **Model inspection** after the in-app Q2_K
download flow, then stopped with **Inspection could not be completed**,
diagnostic code `INSPECT-OP-001`, status **RESULT UNKNOWN**, and the detail
**No model data was changed.** Hardware fit, configuration, model load and chat
were not reached. This is an operational inspection failure, not a measured
8 GB memory-fit result.

After the failure, the locally stored GGUF was independently checked: its
1,226,247,840-byte length and SHA-256
`e60b313fc0ce2a0a2c3903f4399ac61fe1048c38f219bcbd9f7a708e168b8ead`
match the pinned catalogue entry. The installed package is version `1.0.4.0`,
and all 44 files required by its ModelInspection worker manifest also matched
their pinned lengths and SHA-256 hashes. These checks rule out a damaged model
download or altered/missing packaged inspection-worker file; they do not yet
identify the operational failure cause.

### APP-8GB-HM-Q2-002 — controlled local-file inspection retry

| Field | Record |
| --- | --- |
| Test control | Granite was restarted; the already verified local Q2_K GGUF was selected through **Use a local model**. No new download or configuration change was made. |
| Result | Reproduced failure: **Inspection could not be completed**; status **RESULT UNKNOWN**; diagnostic code `INSPECT-OP-001`; **No model data was changed.** |
| Workflow reached | Model inspection only. Hardware fit, configuration, model load and chat were not reached. |
| Evidence | Screenshot captured in the session record. |
| Interpretation | The same error on the local-file route makes the original in-app download path unlikely to explain the failure. This remains an application inspection blocker; it is not evidence that the 8 GB hardware cannot run the model. |
| Next safe action | Pause model-selection retries. Investigate the packaged app's inspection path/version and collect a maintainable diagnostic trace before attempting a different model or configuration. |

### APP-8GB-HM-Q2-003 — short-path hard-link inspection test

| Field | Record |
| --- | --- |
| Test control | Granite selected `C:\Users\Asad\AppData\Local\GraniteDiagnostics\HMicro-Q2K.gguf` through **Use a local model**. This is a hard link to the same independently verified Q2_K bytes, not a new download or copy. |
| Result | Reproduced failure immediately: **Inspection could not be completed**; status **RESULT UNKNOWN**; diagnostic code `INSPECT-OP-001`; **No model data was changed.** |
| Visible stage | **Check model package**, 0 of 5 checks complete, 0%. |
| Workflow reached | Model inspection only. Hardware fit, configuration, model load and chat were not reached. |
| Interpretation | The failure also occurs from a short ordinary local path using the exact same bytes. The original package-local path and path length are unlikely explanations. This remains a packaged-app inspection blocker, not an 8 GB hardware-fit result. |
| Next safe action | Stop path/model-selection retries. Use an approved instrumented/development build or maintainable packaged-app diagnostic trace to obtain the hidden worker failure details. |

### DIAG-8GB-HM-Q2-001 — source VocabOnly inspection diagnostic

| Field | Record |
| --- | --- |
| Date | 2026-10-26 Europe/London |
| Scope | One read-only source-runtime inspection of the exact verified H Micro Q2_K GGUF. This is not an application chat/inference run. |
| Diagnostic route | Checked-out `VocabOnlyModelProbe` through the matched LLamaSharp CPU runtime; no context, KV cache, generation, GPU offload, conversion or quantisation. |
| Result | **Succeeded**. Granite 4.0 H Micro opened; tokenizer smoke passed; native handle closed successfully. |
| Timing | 10,982 ms total; 597 ms native model load. |
| Inspection-only working set | 23,842,816 bytes before; 80,502,784-byte peak; 46,940,160 bytes after disposal. These figures are not inference memory measurements. |
| Model integrity | Post-probe SHA-256 remained `e60b313fc0ce2a0a2c3903f4399ac61fe1048c38f219bcbd9f7a708e168b8ead`. |
| Interpretation | The current source inspection runtime can open this exact model on the Lenovo. The repeated packaged-app `INSPECT-OP-001` is therefore narrowed to the package's worker-launch/client/protocol/environment boundary, not proof of a corrupt model or an 8 GB memory-fit failure. |
| Next safe action | Do not call this an end-to-end success. Obtain package/source provenance or add privacy-safe worker-result diagnostics in a future instrumented build before retrying model/configuration experiments. |

### DIAG-8GB-HM-Q2-002 — source protected-worker/client inspection diagnostic

| Field | Record |
| --- | --- |
| Date | 2026-10-26 Europe/London |
| Scope | One read-only inspection of the exact verified H Micro Q2_K GGUF through the checked-out source's real `InspectionWorkerClient` and its separately staged, source-built worker. This is not the installed packaged app. |
| Diagnostic coverage | The source client resolved the fixed worker layout, launched the protected worker, completed its handshake and protocol exchange, received trusted terminal evidence, and observed a normal worker exit. |
| Result | **Completed**; client failure code `none`; worker failure code `none`; exit code `0`; no forced termination, retained stderr or secondary diagnostics. |
| Model integrity | Post-run SHA-256 remained `e60b313fc0ce2a0a2c3903f4399ac61fe1048c38f219bcbd9f7a708e168b8ead`. |
| Interpretation | The current checked-out source worker/client route works end-to-end on this laptop and model. The installed 1.0.4.0 app failure is thereby further narrowed to its package/source-version or package-specific environment boundary. This does not make the installed app pass. |
| Next safe action | Do not delete the verified model merely to create development space. Continue source-level diagnostics without Visual Studio where possible; an actual instrumented WinUI/MSIX app build still needs more storage, the development workload and matching packaging provenance. |

### DIAG-8GB-HM-Q2-003 — staged installed-worker comparison

| Field | Record |
| --- | --- |
| Date | 2026-10-26 Europe/London |
| Scope | One read-only comparison using a temporary copy of the installed 1.0.4.0 package's verified `ModelInspection\\Worker` folder. The original WindowsApps package and model were not changed. |
| Diagnostic route | The staged shipped worker was invoked through the same protected-client diagnostic used for `DIAG-8GB-HM-Q2-002`. |
| Result | **Completed**; client failure code `none`; worker failure code `none`; exit code `0`; no forced termination, retained stderr or secondary diagnostics. |
| Interpretation | The shipped worker executable and its staged dependencies can inspect the verified model on this device. Because staging does not reproduce the installed app's package context, this does not contradict the app failure. It narrows the remaining cause to installed-app composition, package-context launch/environment, or a source/package client-version boundary. |
| Next safe action | Preserve the installed package and model. Do not claim app success. The useful remaining target is the installed app's worker composition/launch boundary, which requires either package-specific telemetry/provenance or a rebuilt instrumented app. |

### SRC-8GB-HM-Q2-001 — source CPU inference configuration check

| Field | Record |
| --- | --- |
| Date | 2026-10-26 Europe/London |
| Scope | First bounded source-runtime inference attempt; not a packaged-app run. |
| Intended configuration | H Micro Q2_K; CPU only; 512-token context; Q4_0 key/value cache; 4 threads; batch size 32; Flash Attention **off**; 32-token output cap. |
| Available memory before / after | 1,840 MiB / 1,845 MiB. No peak process measurement was captured. |
| Result | Failed before generation with Windows exit code `-1073741819` (native access violation). |
| Relevant native diagnostic | `V cache quantization requires flash_attn`. |
| Interpretation | Q4_0 value-cache quantisation with Flash Attention disabled is an invalid runtime combination. This is a configuration finding, not evidence of a corrupted model or insufficient 8 GB hardware. |
| Model integrity after run | SHA-256 remained `e60b313fc0ce2a0a2c3903f4399ac61fe1048c38f219bcbd9f7a708e168b8ead`. |

### SRC-8GB-HM-Q2-002 — first bounded source CPU prompt-and-response run

| Field | Record |
| --- | --- |
| Date | 2026-10-26 Europe/London |
| Scope | One controlled source-runtime response; not a packaged-app success. |
| Configuration | H Micro Q2_K; CPU only; 512-token context; Q4_0 key/value cache; 4 threads; batch size 32; Flash Attention **on**; 32-token output cap. |
| Prompt | `Explain what a computer processor does in two short sentences.` |
| Available memory before / after | 1,815 MiB / 2,039 MiB. No peak process/system memory was captured. |
| Load / execution result | `G1READY`, `G1RESPONSE`, and normal exit code `0`. Total process time: 21.16 seconds. This is not a time-to-first-token or generation-rate measurement. |
| Output observation | The model produced a coherent response beginning: `A computer processor, also known as a "CPU" (Central Processing Unit), is the primary component that enables a computer to execute instructions and process data. It` |
| Completion | `G1DONE length`: the response was intentionally cut off by the 32-token cap, so it does not meet the two-sentence prompt requirement and is not yet a response-quality pass. |
| Model integrity after run | SHA-256 remained `e60b313fc0ce2a0a2c3903f4399ac61fe1048c38f219bcbd9f7a708e168b8ead`. |
| Interpretation | The exact H Micro Q2_K model can load, create a small CPU context, and generate text on the Lenovo under this exact bounded source-runtime configuration. This is the first local inference evidence, but it does not unblock or validate the packaged application. |
| Next safe action | Repeat after a clean baseline with a modestly larger output cap, record peak memory and timing per stage, then test a short second turn before changing context/model/quantisation variables. |

### SETUP-8GB-LLMFIT-001 — pinned LLM Fit provisioning

| Field | Record |
| --- | --- |
| Date | 2026-11-18 Europe/London |
| Purpose | Make the optional LLM Fit evidence route available to the installed packaged app without weakening its hardware-compatibility policy. |
| Candidate | LLM Fit `1.1.9`; `llmfit.exe` SHA-256 `db82bcb17f065b7ff7528ffe9904b2b0e1cce0c843fcd659b4ee1432a2e72e19`. |
| Acquisition | The repository's existing acquisition script downloaded and verified the pinned candidate without executing it. |
| Provisioned inventory | An administrator placed only `llmfit.exe`, `LICENSE`, and `README.md` in the machine-wide folder expected by the app. |
| Result | The subsequent app hardware report listed LLM Fit among its information sources. |
| Interpretation | This is a local test dependency setup result, not a Granite model or inference result. The binary and machine-wide copy are not repository artifacts. |

### APP-8GB-HM-Q2-004 — post-release packaged compatibility check

| Field | Record |
| --- | --- |
| Date | 2026-11-18 Europe/London |
| App package | Granite `1.0.5.0` (`GraniteEdgeAI.Asad.Development`). |
| Model | Existing verified Granite 4.0 H Micro `Q2_K` GGUF; 1,226,247,840 bytes; SHA-256 `e60b313fc0ce2a0a2c3903f4399ac61fe1048c38f219bcbd9f7a708e168b8ead`. |
| Workflow reached | Model inspection and hardware inspection completed. The hardware report used LLM Fit, Windows, DXGI, neural-processor and llama.cpp evidence. |
| Compatibility result | Rejected before configuration: 2.7 GiB estimated peak memory, 669 MiB safe memory, 4K context. |
| Model loaded / chat | No / no. |
| Interpretation | This validates that the repaired packaged app can move past the former inspection blocker. It was performed during setup activity, so its memory values are not the clean baseline. |

### APP-8GB-HM-Q2-005 — fresh-restart minimal-workload compatibility baseline

| Field | Record |
| --- | --- |
| Date/time | 2026-11-18 12:21:52 UTC |
| Windows last boot | 2026-11-18 12:19:55 local time |
| App package | Granite `1.0.5.0` (`GraniteEdgeAI.Asad.Development_1.0.5.0_x64__mzyd3a5swg3k4`). |
| Test control | Fresh Windows restart. The preflight's largest-process list contains Windows components, Windows Terminal and PowerShell, but not Chrome, Visual Studio Code, Teams or SkillsBuild. |
| Preflight free physical RAM / C: free storage | 3,620,900 KiB / 20,912,185,344 bytes. |
| Model | Existing verified Granite 4.0 H Micro `Q2_K` GGUF; SHA-256 `e60b313fc0ce2a0a2c3903f4399ac61fe1048c38f219bcbd9f7a708e168b8ead`. |
| Offered route | llama.cpp; 4K context; cache not reported. |
| App memory assessment | 2.9 GiB available now, 512 MiB safety reserve, 2.4 GiB safe memory, 2.7 GiB estimated peak memory, 334 MB shortfall. |
| Result | **Blocked before configuration and chat:** `Not enough free RAM`. |
| Evidence | `experiments/raw-results/8gb-windows-laptop/APP-8GB-HM-Q2-005/`. |
| Interpretation | The current packaged Q2_K profile at its offered 4K context does not meet the app's safety threshold even under the recorded clean-start condition. This is not an inference, response-quality, or stability result. |
| Next safe action | Investigate a bounded lower-context profile before trying another model, quantisation, or workload. |

### APP-8GB-HM-Q2-006 — first 2K-context packaged-app chat observation

| Field | Record |
| --- | --- |
| Date / preflight timestamp | 2026-11-21 / `2026-11-21T18:21:35.4146675+00:00` |
| App package | `GraniteEdgeAI.Asad.Context2048Experiment` `1.0.5.1`, x64; SHA-256 `1BE1668875A9B5344E062AE4C731F137133FC31D179F234F36B3A65678193174`. Operator-reported Authenticode result: Valid; signer `CN=Granite Edge AI Development`; certificate thumbprint `D6B842420C0F0FBC36758CAC7F22B52D39CAD911`. |
| Device / preflight | Windows 11 Home `10.0.22631` build `22631`; 12th Gen Intel Core i3-1215U; 6 physical cores / 8 logical processors; 8,301,043,712 bytes physical memory. Preflight free physical memory: 3,697,740 KiB; C: free: 14,563,500,032 bytes. |
| Model | Existing local Granite 4.0 H Micro `Q2_K` GGUF. The model hash is carried forward from the previous verified record; it was not rechecked in this run. |
| Inspections | Model inspection and hardware inspection completed, as reported by the run operator. |
| Displayed setup | Q2_K; llama.cpp; 2,048-token context; 3.5 GB free RAM now; 3 GB RAM available to the model; 2.5 GB estimated current-setup peak RAM; 512 MB safety reserve; no warning observed on the supplied configuration screen. These are displayed estimates/rounded values, not measured peak inference memory. |
| Chat route and cache | Chat screen displayed `llama.cpp · CPU` and `F16 cache (selected)`. |
| Turn 1 | Prompt: `Explain what a computer processor does in two short sentences`<br>Response: `A computer processor, also known as an "processor" or "CPU" (Central Processing Unit), is the main component in a computer that performs most of a computer's main tasks. It does this by executing instructions stored in computer memory.` |
| Turn 2 | Prompt: `What is one difference between a processor and memory?`<br>Response: `A processor is the part of the computer that executes instructions and performs calculations, while memory is the part of the computer that stores data and instructions temporarily or permanently.` |
| Measurements not captured | No formal response-time, generation-rate, or peak-inference-memory measurement was supplied. |
| Result | **One observed two-turn packaged-app chat session completed.** |
| Comparison with APP-8GB-HM-Q2-005 | The 4K baseline was blocked at 2.7 GiB estimated peak against 2.4 GiB safe memory. This run passed the displayed fit check at 2.5 GB estimated peak and 3 GB RAM available to the model. Context changed, but available safe memory also differed; this does **not** establish that context reduction alone caused the pass. |
| Evidence | `experiments/raw-results/8gb-windows-laptop/APP-8GB-HM-Q2-006/`; structured manifest; and `docs/testing/8GB-Laptop-Q2-2K-Code-Evidence.md`. |
| Interpretation / next safe action | This is an observed success for one session, not repeated stability, measured performance, or a complete response-quality evaluation. Repeat separately recorded sessions and capture timing and memory before making a student recommendation. |

### APP-8GB-HM-Q3-001 — exploratory packaged-app Q3_K_M 4K chat observation

| Field | Record |
| --- | --- |
| Date / scope | 2026-11-21. Unplanned exploratory observation after APP-8GB-HM-Q2-006; not a controlled repeat or Q2-versus-Q3 comparison. |
| Device | Lenovo 82QC; Windows 11 Home `10.0.22631` build `22631`; Intel Core i3-1215U; 8 GB RAM. |
| App package | Postflight package inventory lists the existing `GraniteEdgeAI.Asad.Context2048Experiment` `1.0.5.1` package. Package verification is linked to APP-8GB-HM-Q2-006; no new package verification, code change, build, or release is claimed. |
| Model | Granite 4.0 H Micro `Q3_K_M` GGUF; 1,555,472,032 bytes; SHA-256 `BB684177D546A2C6D3AEC9CC591FC8FA75D9C16A27E798CBB2400FE52D9B7E29`. Q3_K_M is a higher-precision quantisation of the same 3B H Micro base model as Q2_K, not a larger-parameter model. |
| Displayed compatibility result | Q3_K_M; llama.cpp; 4,096-token context; 4 GB free RAM now; 3.5 GB available to the model; 3 GB estimated current-setup peak RAM; **Yes — this model should run**. These are displayed estimates/rounded values, not measured inference memory. |
| Chat route and cache | Chat screen displayed llama.cpp and `F16 cache (selected)`. |
| Turn 1 | Prompt: `Explain what a computer processor does in two short sentences.`<br>Response: `A computer processor, or CPU, executes instructions from software programs to perform tasks, and manages data flow within the computer system.` |
| Turn 2 | Prompt: `What is one difference between a processor and memory?`<br>Response: `A processor, or CPU, is responsible for executing instructions and processing data, while memory (RAM) is used to temporarily store data that the processor needs for immediate access.` |
| Postflight snapshot | Captured after chat at `2026-11-21T18:49:24.9749042+00:00`: `llama-server` working set 2,079.5 MiB; free physical memory 1,936,504 KiB; C: free storage 12,989,845,504 bytes. This is not a clean-start baseline or a peak-memory measurement. |
| Measurements not captured | No formal response-time, generation-rate, model-load-duration, or peak-inference-memory measurement was captured. |
| Result | **One exploratory two-turn packaged-app chat observation completed successfully.** |
| Comparison limit | APP-8GB-HM-Q2-005 was blocked at 2.4 GB safe memory against a 2.7 GiB estimate. This run displayed 3.5 GB available to the model against a 3.0 GB estimate. The live available-memory conditions differed materially, so this does not disprove the Q2 4K block or establish a quantisation comparison. |
| Evidence | `experiments/raw-results/8gb-windows-laptop/APP-8GB-HM-Q3-001/` and `experiments/manifests/8gb-windows-laptop/runs/APP-8GB-HM-Q3-001.run-manifest.json`. |
| Next safe action | Do not download another model yet. Plan a controlled Q2/Q3 × 2K/4K matrix with fresh preflight before each run, fixed prompts, the same CPU/F16-cache route, and repeat sessions. |

Before starting this run, reboot if practical and record date/time, available RAM,
free storage, app version/build, exact model hash and file size, selected
backend/cache/context, load result, time to first response where available,
generation speed where available, process/system memory, response observation,
stability, and full errors.

## APP-8GB-HM-Q3-002 — instrumented Q3_K_M / 4K session

On 1 December 2026, the experimental 1.0.5.2 package inspected the Q3_K_M model on the Lenovo 82QC. The pre-run Q3 hash was confirmed to match, and the app recorded the expected hash; the command output was not saved. Hardware inspection completed with unspecified warnings. The first fit assessment was blocked with 3,675,492,352 bytes available. After PowerShell was closed and inspection repeated, the fit assessment passed with 3,789,643,776 bytes available. The screenshot shows 4,096 tokens and the CPU route; the runtime request recorded F16 cache.

Both fixed prompts completed. Time to first text was 2.52 and 4.10 seconds; completion was 5.46 and 9.04 seconds. Sampled peak server working set during the two prompt windows was 2,175,606,784 and 2,180,558,848 bytes; sampled minima for available system memory were 1,511,976,960 and 1,501,077,504 bytes. The sampler averaged 1.323 seconds between snapshots, with a maximum gap of 3.135 seconds. The summary flagged `process_sample_unavailable` during process exits.

This is one instrumented session with a blocked fit followed by a successful two-turn chat after the background workload changed. It is not an unchanged-condition repeat or proof of stability. See `experiments/manifests/8gb-windows-laptop/runs/APP-8GB-HM-Q3-002.run-manifest.json` and the corresponding raw-results folder.

## APP-8GB-HM-Q3-003 — Q3/4K fit blocked

On 2 December 2026, the expected Q3 model hash was confirmed in pasted PowerShell output and app events. Three fit assessments in one session returned `NoEstimatedSafeConfiguration`, with 3,604,811,776; 3,601,379,328; and 3,558,002,688 bytes available. The model did not load and chat was not attempted. The machine was powered on after shutdown the previous day; Windows reported last boot on 1 December at 14:43:02. The screenshot showed a 141 MB shortfall. These are three checks, not three independent sessions. Hardware inspection recorded `CompletedWithWarnings` without warning details; the observer summary flagged `process_sample_unavailable`.

## APP-8GB-HM-Q3-004 — Q3/4K two-turn chat after Restart

On 2 December 2026, pasted preflight reported Windows last boot at 11:23:17 and the expected Q3 SHA-256. The first fit assessment passed with 3,805,896,704 bytes available. The app recorded a 4,096-token CPU/F16 runtime request and both fixed prompts completed. Time to first text was 2.19 and 2.75 seconds; completion time was 4.27 and 6.71 seconds. Sampled peak server working set in the prompt windows was 2,175,602,688 and 2,180,562,944 bytes; sampled minimum available system memory was 1,878,323,200 and 1,865,621,504 bytes. The observer captured 97 snapshots, mean cadence 1.251 seconds, and reported no summary issues. Hardware inspection completed with unspecified warnings. This is one session, not proof of stability.

For both runs, see their manifests and `experiments/raw-results/8gb-windows-laptop/` folders. Comparisons must account for differing available memory and starting conditions; sampled memory can miss peaks.

### DEMO-8GB-Q2-2K-001 — progress demonstration

The 29 November 2026 demonstration used experimental package 1.0.5.2 with
Q2_K, requested 2,048-token context, CPU and F16 cache. Its existing harness
session recorded an initial blocked fit followed by a compatible fit and two
completed responses. First response text took 4.413 and 7.615 seconds;
completion took 12.134 and 14.214 seconds. The observer recorded 561 snapshots
with a mean interval of 1.616 seconds and reported `process_sample_unavailable`.

This retrospective index entry preserves the original demo exports. Six load
sequences occurred, and the process tree includes Task Manager. The run is
not a controlled matrix result or an independent repeatability session. No
answer-quality score is inferred from completion events. See the
[manifest](../../experiments/manifests/8gb-windows-laptop/runs/DEMO-8GB-Q2-2K-001.run-manifest.json)
and [raw evidence](../../experiments/raw-results/8gb-windows-laptop/DEMO-8GB-Q2-2K-001/README.md).

### SETUP-8GB-NATIVE-RUNTIME-001 — verified runtime and live settings

On 5 December 2026, both model hashes matched the pinned Q2_K and Q3_K_M
files, and all staged CPU runtime files matched package 1.0.5.2. The staged
server's version command identified AtomicBot commit `519f0c5`. Live server
command lines were captured for Q2/2K, Q2/4K, Q3/4K and Q3/2K. All use CPU,
F16 key/value cache, 8 threads, batch 128 and flash attention off. Aside from
model, context and port, the captured arguments match.

The initial Q2/2K fit was blocked before VS Code was closed; chat then became
ready. The other three setup profiles reached chat on their first attempt
after unnecessary applications were closed. No user prompts were sent for
the captures. This verifies setup and requested native arguments, not actual
buffer allocation, performance or repeated stability. See the
[manifest](../../experiments/manifests/8gb-windows-laptop/runs/SETUP-8GB-NATIVE-RUNTIME-001.run-manifest.json)
and [raw evidence](../../experiments/raw-results/8gb-windows-laptop/SETUP-8GB-NATIVE-RUNTIME-001/README.md).

### NATIVE-8GB-ALLOC-PILOT-001 — requests completed; allocation capture incomplete

On 6 December 2026, the Q2/2K standalone diagnostic completed both requests
after Windows Restart. Health readiness took 2.081 seconds. The short request
predicted 128 tokens at 10.188 tokens/s. The long request processed 1,631 input
tokens in 88.307 seconds, matching its tokenizer count, but its one-token
generation timing is unsuitable for a generation-rate comparison.

The observer recorded 101 samples at a mean interval of 1.044 seconds, maximum
1.108 seconds. Minimum sampled available memory was 1,781,313,536 bytes; peak
sampled server working set was 1,497,088,000 bytes. No server remained at review.
Default log verbosity omitted the four allocation components, so their null
summary fields are not zero. The raw log additionally reports 73.794 MiB
checkpoints and V-cache padding; their allocation implications remain under
investigation. See the [manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-ALLOC-PILOT-001.run-manifest.json)
and [unchanged exports](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-ALLOC-PILOT-001/README.md).

The corrected experimental tool enables trace logging, records termination
metadata, qualifies generation rates, flags incomplete allocation extraction
and supports startup-only checks. Its model-free tests passed locally; the
startup-only target-device check is recorded below. The corrected prompt
handling and other profiles have not yet been exercised on the target device.

### NATIVE-8GB-ALLOC-PILOT-002 — successful Q2/2K allocation logging

On 6 December 2026, the versioned tool completed a startup-only diagnostic
using the existing 1.0.5.2 CPU runtime. Trace verbosity 4 exposed the model,
KV, recurrent and compute allocations, which matched the four extracted
summary fields. Health readiness took 1.787 seconds. No user prompts were
sent, normal native warmup remained enabled, and the server was cleaned up.

| Native-reported buffer | MiB |
| --- | ---: |
| Memory-mapped model tensors | 1,166.03 |
| KV cache | 16.00 (K 8.00; V 8.00) |
| Recurrent state | 73.79 (R 1.79; S 72.00) |
| Compute working space | 37.50 |
| Output buffer | 0.38 |

The output buffer and subdivisions are retained in the raw log and manifest;
the current automatic CSV has four component columns. The log additionally
reports an auxiliary token-to-piece cache, V-cache padding and enabled
checkpoint capacity. It does not enumerate every host allocation or measure
checkpoint growth during user requests.

Three startup snapshots recorded a minimum of 2,004,926,464 available bytes.
At readiness, working set was 1,374,470,144 bytes and private memory was
263,499,776 bytes. Buffer totals, resident pages and private committed bytes
are different quantities; they are not added into a physical-RAM requirement.
Boot-to-session time was 143.828 seconds, shorter than the planned 180-second
settling interval. Cache state was not verified cold. These observations
support the predicted KV and recurrent sizes for this exact profile, without
establishing generation peaks, application overhead or minimum RAM.

See the [completed manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-ALLOC-PILOT-002.run-manifest.json)
and [raw evidence](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-ALLOC-PILOT-002/README.md).

### NATIVE-8GB-ALLOC-STARTUP-003 — four-profile startup comparison

On 9 December 2026, the standalone diagnostic completed Q2/2K, Q2/4K,
Q3/2K and Q3/4K sequentially after Windows Restart. The session began
about 274.9 seconds after boot. CPU, F16 K/V, eight threads,
batch/microbatch 128, flash attention off and one slot were retained.
Normal internal warmup ran; no user requests were sent.

All four automatic allocation fields matched their raw native logs.
Q2/2K reproduced pilot 002's buffer values. Across both quantisations,
KV grew from 16 to 32 MiB and compute from 37.50 to 70.50 MiB at 4K;
base recurrent memory stayed at 73.79 MiB. The combined reported-buffer
increase was 49 MiB, rather than the KV increase alone.

Q3 additionally reported a 352.12 MiB CPU_REPACK model buffer. The
automatic summary omits this buffer and the 0.38 MiB output buffer, so
the reviewed manifest and comparison extract them separately without
changing the original exports. At matching context, Q3's reported sum
was 666.09 MiB above Q2's, including mapped tensors and REPACK.

All four servers reached readiness, no sampled memory-floor stop occurred,
and no native server remained at review. Two or three snapshots per
profile cannot establish generation peaks. Sequential file caching and
different starting RAM prevent a controlled cold-load timing comparison.
This run measures native startup allocations, not full-app admission,
answer quality or the chat repeatability matrix.

See the [completed manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-ALLOC-STARTUP-003.run-manifest.json),
[unchanged evidence](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-ALLOC-STARTUP-003/README.md)
and [component comparison](../../experiments/processed-results/8gb-windows-laptop/native-startup-allocation-comparison.md).

### Native diagnostic parser update — offline validation

On 9 December 2026, the diagnostic script was updated to include output
and CPU_REPACK buffers in future summaries. The four original startup
logs remain unchanged. No new model or packaged-app run was performed.

Model-free tests passed for all four source-derived buffer fixtures,
including Q3's 352.12 MiB REPACK allocation and each 0.38 MiB output
buffer. Tests also covered missing output, duplicate REPACK, conflicting
KV lines, unfamiliar allocations and locale-independent decimal parsing.
Existing configuration guards, memory-floor, deadline and owned-process
cleanup checks also passed. These tests validate extraction and guards;
they do not validate the updated request-time path on the target device.

The [fixture provenance](../../tests/testing/8gb/fixtures/native-allocations/provenance.json)
identifies the original logs. The [offline replay record](../../experiments/processed-results/8gb-windows-laptop/native-startup-parser-validation.json)
compares the parser with the reviewed allocation values from session 003.

### NATIVE-8GB-REQUEST-PILOT-004 — Q2/2K request-time measurements

On 9 December 2026, both planned independent native requests completed after
Windows Restart, with the planned script hash and CPU/F16 settings. The
session began 415.135 seconds after boot. Short and long tokenizer counts
matched the completion endpoint: 11 and 1,631 input tokens respectively.

The short request predicted 128 tokens, reached the output limit and took
15.762 seconds wall time. Native generation reported 8.393 tokens/second.
The long request took 91.209 seconds, including 91.158 seconds of prefill,
then returned EOS after one predicted token. Its qualified generation rate
is null; the raw sub-resolution million-token/second figure is not a useful
sustained-generation measurement. Neither response was marked truncated.

Working set increased from 1,310.87 MiB after load to 1,387.94 MiB after the
short request and 1,427.71 MiB after the long request. Private memory was
251.44, 326.66 and 341.14 MiB at those snapshots. The log records a 73.794 MiB
checkpoint created for the short request, invalidated before the long input,
and replaced near the end of long prefill. These observations do not assign
all process growth to checkpoints or establish accumulated-chat memory.

All 110 samples were retained. Mean monotonic interval was 1.013 seconds,
maximum 1.104 seconds; the minimum sampled available RAM was 1.794 GiB.
Startup allocations matched session 003, including output 0.38 MiB and
REPACK not reported. No timeout or sampled low-memory stop occurred, and
no native server remained at review.

This validates the revised request measurement path and long-prefill
sampling for one Q2/2K run. Sustained generation with a long input,
full-app/browser overhead, quality and deployment thresholds remain outside
the result. All 13 original exports are preserved unchanged with checksums.

See the [completed manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-REQUEST-PILOT-004.run-manifest.json),
[raw evidence](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-REQUEST-PILOT-004/README.md)
and [phase review](../../experiments/processed-results/8gb-windows-laptop/native-request-pilot-004-review.json).

### NATIVE-8GB-REQUEST-PILOT-005 — long-input decode coverage met

On 9 December 2026, both independent Q2/2K requests completed with the
planned `notes-explanation` workload, CPU/F16 settings and script hash.
The session began 239.206 seconds after Windows boot. The long input's
1,635-token count included the suffix and matched the completion endpoint.

Both requests predicted 128 tokens and stopped at their output caps without
reported truncation. Short request wall time was 11.816 seconds. The long
request took 110.851 seconds: 91.981 seconds of native prefill and 18.844
seconds of native generation, reporting 6.793 tokens/second for generation.
This exceeded the predeclared 32-token decode coverage minimum, unlike
pilot 004's one-token EOS. The changed wording and output cap make this a
coverage probe, not a one-variable comparison between the two pilots.

Working set at after-load, after-short and after-long snapshots was
1,310.90, 1,387.98 and 1,421.52 MiB; private bytes were 251.46, 326.69 and
341.30 MiB. The native log records a 73.794 MiB checkpoint for the short
request, its invalidation and a replacement near the end of long prefill.
These observations do not isolate all allocation causes or establish
accumulated-conversation memory.

All 123 samples were retained. Mean monotonic interval was 1.031 seconds,
maximum 1.303 seconds; minimum sampled available RAM was 1.523 GiB. Startup
buffers matched the earlier Q2/2K reference. No deadline or sampled
low-memory stop occurred and no native server remained at review.

All 13 original exports are preserved unchanged with checksums. This run
provides initial long-input generation coverage and request measurements,
not a quality, repeatability, app admission or minimum-RAM conclusion.
See the [completed manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-REQUEST-PILOT-005.run-manifest.json),
[raw evidence notes](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-REQUEST-PILOT-005/README.md)
and [phase review](../../experiments/processed-results/8gb-windows-laptop/native-request-pilot-005-review.json).

### NATIVE-8GB-REQUEST-Q2-4K-006 — Q2/4K request profile completed

On 9 December 2026, Q2/4K completed both independent native requests using
the unchanged pilot-005 script and `notes-explanation` workload. CPU, F16
K/V, eight threads, batch/microbatch 128, flash attention off and one slot
were retained. The session began 380.841 seconds after Windows boot.

The short input contained 11 tokens and the long input 3,274; both counts
matched the tokenizer. Both predicted 128 tokens and stopped at their
output caps with no reported truncation. Wall durations were 10.405 seconds
and 188.213 seconds respectively. Long prefill took 176.129 seconds and
generation 12.021 seconds, reporting 10.648 tokens/second. Decode coverage
was met within the predeclared 360-second long-request deadline.

Startup allocations matched the Q2/4K reference: mapped weights 1,166.03 MiB,
KV 32 MiB, base recurrent 73.79 MiB, compute 70.50 MiB and output 0.38 MiB,
with REPACK not reported. After-load/short/long working sets were 1,328.02,
1,405.11 and 1,479.57 MiB; private bytes were 300.74, 376.03 and 402.23 MiB.
The log records a short-request checkpoint, invalidation and replacement
near the end of long prefill, each reporting 73.794 MiB.

There were 197 samples, mean monotonic interval 1.030 seconds and maximum
1.091 seconds. Minimum sampled available memory was 1.832 GiB. No timeout
or sampled low-memory stop occurred and no native server remained at review.
All 13 original exports are preserved unchanged with checksums.

This is one complete-profile measurement; context and long-input length
both increased relative to 2K. Background variation and single-run timing
differences do not establish a context-caused speed benefit. The result
does not calibrate app admission or assess quality, browser workload or
repeatability. See the [completed manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-REQUEST-Q2-4K-006.run-manifest.json),
[raw evidence](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-REQUEST-Q2-4K-006/README.md)
and [Q2 profile comparison](../../experiments/processed-results/8gb-windows-laptop/native-q2-request-profile-comparison.md).

### NATIVE-8GB-REQUEST-Q3-2K-007 — Q3/2K request profile completed

On 9 December 2026, both independent Q3/2K requests completed using the
unchanged E2A87587 diagnostic and planned explanation workload. CPU/F16,
eight threads, batch/microbatch 128, flash attention off and one slot were
retained. The session began 459.386 seconds after Windows boot.

Both tokenizer counts matched the completion endpoint: 11 short-input and
1,635 long-input tokens. Short output ended at EOS after 82 predicted tokens
in 7.123 seconds wall time. Long output ended at EOS after 90 predicted
tokens in 121.743 seconds, including 107.200 seconds of prefill and 14.483
seconds of generation. Long generation reported 6.214 tokens/second and
met the declared 32-token coverage minimum. Neither response was marked
truncated. Output lengths differ from Q2's capped 128-token results.

Native startup allocations matched the Q3/2K reference, including the
352.12 MiB REPACK buffer, 1,480.00 MiB mapped tensors, 16 MiB KV,
73.79 MiB base recurrent state, 37.50 MiB compute and 0.38 MiB output.
After-load/short/long working sets were 1,976.99, 2,053.95 and 2,093.84 MiB;
private bytes were 604.97, 680.20 and 694.66 MiB. Checkpoint messages showed
a 73.794 MiB creation, invalidation and replacement across the two requests,
not 32 observed copies or accumulated-conversation testing.

All 130 samples were retained. Mean monotonic interval was 1.028 seconds,
maximum 1.690 seconds and minimum sampled available RAM 1.483 GiB. No
deadline or sampled low-memory stop occurred; no native server remained at
review. All 13 original exports are preserved unchanged with checksums.

This records initial native Q3/2K generation coverage and memory use. It
does not establish answer quality, matched-output speed, repeated stability,
browser behaviour, app admission accuracy or minimum RAM. See the
[completed manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-REQUEST-Q3-2K-007.run-manifest.json),
[raw evidence notes](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-REQUEST-Q3-2K-007/README.md)
and [phase review](../../experiments/processed-results/8gb-windows-laptop/native-request-q3-2k-007-review.json).

### NATIVE-8GB-REQUEST-Q3-4K-008 — initial native request set completed

On 9 December 2026, both independent Q3/4K requests completed using the
unchanged E2A87587 diagnostic and planned explanation workload. CPU/F16,
eight threads, batch/microbatch 128, flash attention off and one slot were
retained. The session began 425.492 seconds after Windows boot.

Both tokenizer counts matched the completion endpoint: 11 short-input and
3,274 long-input tokens. Short output ended at EOS after 82 predicted tokens
in 7.606 seconds wall time. Long output ended at EOS after 122 predicted
tokens in 236.523 seconds, including 221.398 seconds of prefill and 15.095
seconds of generation. Long generation reported 8.082 tokens/second, meeting
the 32-token coverage minimum within the 360-second deadline. Neither
response was marked truncated.

Native startup buffers matched the Q3/4K reference: mapped weights
1,480.00 MiB, REPACK 352.12 MiB, KV 32 MiB, base recurrent 73.79 MiB,
compute 70.50 MiB and output 0.38 MiB. After-load/short/long working sets
were 1,994.48, 2,071.22 and 2,145.78 MiB; private bytes were 654.36, 729.59
and 755.77 MiB. Checkpoint messages showed a 73.794 MiB creation,
invalidation and replacement across the independent requests.

All 240 samples were retained. Mean monotonic interval was 1.039 seconds,
maximum 1.752 seconds and minimum sampled available RAM 1.368 GiB. No
deadline or sampled low-memory stop occurred; no native server remained
at review. All 13 original exports are preserved unchanged with checksums.

This completes one native request observation per Q2/Q3 and 2K/4K profile,
with all four meeting decode coverage. It does not establish the repeated
packaged-app matrix, answer quality, accumulated-chat memory, browser support
or a minimum-RAM policy. See the [completed manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-REQUEST-Q3-4K-008.run-manifest.json),
[raw evidence notes](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-REQUEST-Q3-4K-008/README.md)
and [four-profile comparison](../../experiments/processed-results/8gb-windows-laptop/native-request-four-profile-comparison.md).

### NATIVE-8GB-ALLOC-8K-TREND-009 — both 8K startup profiles completed

On 12 December 2026, Q2-8192 and Q3-8192 completed in that order using the
unchanged E2A87587 diagnostic and staged 1.0.5.2 CPU runtime. The session
began 236.660 seconds after Windows boot. Both native logs confirm context
8,192, F16 K/V, eight threads, batch/microbatch 128, flash attention off
and one slot. Normal warmup ran; no completion requests were sent.

Both profiles reported 64 MiB KV, 73.79 MiB base recurrent state, 136.50 MiB
compute and 0.38 MiB output. The predeclared KV/state calculations and the
compute extrapolation matched at log precision. Mapped tensors remained
1,166.03 MiB for Q2 and 1,480.00 MiB for Q3; Q3 also reported 352.12 MiB
CPU_REPACK. Relative to the earlier 4K logs, KV increased by 32 MiB and
compute by 66 MiB. This 98 MiB difference is reported buffer growth, not
an established change in the full app's minimum RAM.

Health readiness was recorded after 1.998 seconds for Q2 and 2.633 seconds
for Q3. After-load working sets were 1,360.56 and 2,026.70 MiB; private
bytes were 399.64 and 752.78 MiB. Three Q2 and four Q3 snapshots were
retained, with minimum sampled available RAM of 1.960 and 1.411 GiB.
No deadline or sampled memory stop occurred, and no server remained at review.

All 15 original exports are preserved unchanged with checksums. These are
startup observations from one boot, with no verified cold-cache condition
or generation-time measurement. The separate 8K request-time session 010
remains planned. See the [completed manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-ALLOC-8K-TREND-009.run-manifest.json),
[raw evidence](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-ALLOC-8K-TREND-009/README.md)
and [component comparison](../../experiments/processed-results/8gb-windows-laptop/native-estimator-comparison/README.md).

### NATIVE-8GB-REQUEST-8K-TREND-010 — both 8K request profiles completed

On 12 December 2026, Q2-8192 and Q3-8192 completed both independent requests
using the frozen E2A87587 diagnostic and F160E6A5 keep-awake wrapper. The
native session began 399.243 seconds after Windows boot. Effective 8K
context, CPU/F16, eight threads, batch/microbatch 128, flash attention off
and one slot were verified in both commands/logs.

Short inputs contained 11 tokens. Q2 predicted 128 tokens in 12.359 seconds
wall time; Q3 ended at EOS after 82 predicted tokens in 9.973 seconds.
Both long inputs contained 6,552 tokens, matching the completion endpoint.
Q2 predicted 128 tokens to its limit in 376.938 seconds, including 364.158
seconds prefill and 12.716 seconds generation. Q3 reported EOS after 128
predicted tokens in 471.776 seconds, including 455.398 seconds prefill and
16.329 seconds generation. Both met decode coverage within the 900-second
deadline; neither response was flagged truncated.

Startup buffers matched session 009: KV 64 MiB, recurrent state 73.79 MiB,
compute 136.50 MiB and output 0.38 MiB. Mapped tensors remained 1,166.03
MiB for Q2 and 1,480.00 MiB for Q3, with Q3's additional 352.12 MiB REPACK.
Each log recorded checkpoint creation, invalidation and replacement near
the end of long prefill, not 32 observed concurrent checkpoint copies.

After-load/long working sets were 1,360.35/1,590.14 MiB for Q2 and
2,026.45/2,255.67 MiB for Q3. Private bytes were 399.13/526.38 MiB and
752.41/880.08 MiB respectively. Minimum sampled available RAM was 1.708
and 1.514 GiB. Q2 retained 379 samples and Q3 469; maximum intervals were
1.366 and 1.458 seconds. No deadline or sampled low-memory stop occurred.
The guard released, no native server remained, and the filtered System-log
check found no matching standby/sleep events during the wrapper interval.

All 23 original native exports and the original guard record are preserved
unchanged with checksums. The initial native 2K/4K/8K request trend set is
complete, with one observation per profile. The 8K profiles ran in one boot
through a power wrapper absent from earlier request sessions; its memory is
included in the sampler footprint. These observations do not establish
matched-condition speed rankings, full-app admission, answer quality,
browser support or repeated stability. See the [completed manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-REQUEST-8K-TREND-010.run-manifest.json),
[raw record](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-REQUEST-8K-TREND-010/README.md)
and [six-profile comparison](../../experiments/processed-results/8gb-windows-laptop/native-request-six-profile-comparison.md).

### NATIVE-8GB-REQUEST-Q3-4K-FIRST-011 — restart-first-use reference completed

On 13 December 2026, Q3-4096 completed both fixed native requests through the
2AC9E756 awake launcher and unchanged E2A87587 diagnostic. The launcher began
224.702 seconds after Windows boot, with AC power and the Balanced scheme
recorded. Effective context 4,096, CPU/F16 K/V, eight threads, batch/microbatch
128, flash attention off and one slot were verified. File-cache state was not
verified cold; normal native warmup remained enabled.

The 11-token short input produced 82 tokens at EOS in 7.065 seconds wall time.
The 3,274-token long input produced 122 tokens at EOS in 244.949 seconds,
including 224.040 seconds prefill and 20.871 seconds generation. Both input
counts matched the tokenizer, neither response was truncated, and long decode
coverage was met within the 360-second bound.

Startup buffers matched the Q3/4K reference: mapped weights 1,480.00 MiB,
REPACK 352.12 MiB, KV 32 MiB, base recurrent state 73.79 MiB, compute 70.50 MiB
and output 0.38 MiB. All 248 samples were retained, with maximum interval
1.664 seconds and minimum available RAM 1.551 GiB. No sampled low-memory stop
or deadline occurred. The power request released and no native server remained
at review. The filtered sleep-event query found no matching events.

Thirteen native exports, the original guard and four provenance files are
preserved unchanged with checksums. This is the separate first-use reference,
outside the three numbered repetitions per model; six repetition attempts remain
planned. See the [completed manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-REQUEST-Q3-4K-FIRST-011.run-manifest.json),
[raw record](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-REQUEST-Q3-4K-FIRST-011/README.md)
and [derived review](../../experiments/processed-results/8gb-windows-laptop/native-q3-4k-first-011-review.json).

### NATIVE-8GB-REQUEST-Q2-4K-REPEAT-012 — Q2 repetition 1 completed

On 13 December 2026, Q2-4096 completed both requests through the unchanged
E2A87587 diagnostic and 2AC9E756 awake launcher. The launcher began 195.482
seconds after Windows boot, with AC power and the Balanced scheme recorded.
Effective 4K context, CPU/F16 K/V, eight threads, batch/microbatch 128, flash
attention off and one slot matched the declared protocol.

The 11-token short input produced 128 tokens in 10.759 seconds wall time.
The 3,274-token long input produced 128 tokens in 198.746 seconds, including
180.927 seconds prefill and 17.735 seconds generation. Both ended at the output
limit without a truncation flag; tokenizer counts matched and long decode
coverage was met within the 360-second deadline.

Allocations matched the Q2/4K reference: mapped weights 1,166.03 MiB, KV 32 MiB,
base recurrent state 73.79 MiB, compute 70.50 MiB and output 0.38 MiB. REPACK
was not reported. After-load/long working sets were 1,328.34/1,472.33 MiB;
private bytes were 301.06/402.50 MiB. Minimum sampled available RAM was
1.927 GiB. All 208 samples were retained; maximum interval was 1.098 seconds.
No sampled low-memory stop or deadline occurred, the power request released
and no server remained at review. The filtered sleep-event query found no matches.

Thirteen native exports, the guard and four provenance files are preserved
unchanged with checksums. This is Q2 repetition 1 of 3; no three-run statistic
is reported yet. See the [completed manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-REQUEST-Q2-4K-REPEAT-012.run-manifest.json),
[raw record](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-REQUEST-Q2-4K-REPEAT-012/README.md)
and [derived review](../../experiments/processed-results/8gb-windows-laptop/native-q2-4k-repeat-012-review.json).

### NATIVE-8GB-REQUEST-Q3-4K-REPEAT-013 — Q3 repetition 1 completed

On 13 December 2026, Q3-4096 completed both requests through the unchanged
E2A87587 diagnostic and 2AC9E756 awake launcher. The launcher began 212.177
seconds after a new Windows boot, with AC power and the Balanced scheme
recorded. Effective 4K context, CPU/F16 K/V, eight threads, batch/microbatch
128, flash attention off and one slot matched the protocol.

The 11-token short input produced 82 tokens at EOS in 8.513 seconds wall time.
The 3,274-token long input produced 122 tokens at EOS in 251.673 seconds,
including 230.915 seconds prefill and 20.681 seconds generation. Both tokenizer
counts matched, neither response was truncated, and long decode coverage was
met within the 360-second deadline.

All six reported buffers matched the Q3/4K reference: mapped weights
1,480.00 MiB, REPACK 352.12 MiB, KV 32 MiB, base recurrent state 73.79 MiB,
compute 70.50 MiB and output 0.38 MiB. After-load/long working sets were
1,994.16/2,138.89 MiB; private bytes were 654.36/756.97 MiB. All 257 samples
were retained, with maximum interval 1.681 seconds and minimum available RAM
1.531 GiB. No sampled memory-floor or deadline stop occurred. The power request
released, no server remained at review, and the filtered sleep-event query found
no matching events.

Thirteen native exports, the guard and four provenance files are preserved
unchanged with checksums. This is Q3 repetition 1 of 3, separate from first-use
reference 011. No three-run range is reported yet. See the
[completed manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-REQUEST-Q3-4K-REPEAT-013.run-manifest.json),
[raw record](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-REQUEST-Q3-4K-REPEAT-013/README.md)
and [derived review](../../experiments/processed-results/8gb-windows-laptop/native-q3-4k-repeat-013-review.json).

### NATIVE-8GB-REQUEST-Q2-4K-REPEAT-014 — Q2 repetition 2 completed

On 13 December 2026, Q2-4096 completed both fixed requests through the unchanged
E2A87587 diagnostic and 2AC9E756 awake launcher. The launcher began 280.417
seconds after a new Windows boot, with AC power and the Balanced scheme
recorded. Effective 4K context, CPU/F16 K/V, eight threads, batch/microbatch
128, flash attention off and one slot matched the protocol.

The 11-token short input produced 128 tokens in 10.462 seconds wall time.
The 3,274-token long input produced 128 tokens in 204.996 seconds, including
187.436 seconds prefill and 17.507 seconds generation. Both outputs reached
the token cap without a truncation flag. Tokenizer counts matched and long
decode coverage was met within the 360-second bound.

Buffers matched the earlier Q2/4K runs: mapped weights 1,166.03 MiB, KV 32 MiB,
base recurrent state 73.79 MiB, compute 70.50 MiB and output 0.38 MiB. REPACK
was not reported. After-load/long working sets were 1,328.25/1,472.20 MiB;
private bytes were 300.67/402.02 MiB. All 213 samples were retained, with maximum
interval 1.129 seconds and minimum available RAM 1.912 GiB. No sampled memory
stop or deadline occurred. The power request released, no server remained at
review and the filtered sleep-event query found no matching events.

Thirteen native exports, the guard and four provenance files are preserved
unchanged with checksums. This is Q2 repetition 2 of 3; its three-run analysis
remains pending. See the [completed manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-REQUEST-Q2-4K-REPEAT-014.run-manifest.json),
[raw record](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-REQUEST-Q2-4K-REPEAT-014/README.md)
and [derived review](../../experiments/processed-results/8gb-windows-laptop/native-q2-4k-repeat-014-review.json).

### NATIVE-8GB-REQUEST-Q3-4K-REPEAT-015 — Q3 repetition 2 completed

On 13 December 2026, Q3-4096 completed both requests through the unchanged
E2A87587 diagnostic and 2AC9E756 awake launcher. The launcher began 535.027
seconds after a new Windows boot, with AC power and the Balanced scheme
recorded. Effective 4K context, CPU/F16 K/V, eight threads, batch/microbatch
128, flash attention off and one slot matched the protocol.

The 11-token short input produced 82 tokens at EOS in 7.034 seconds wall time.
The 3,274-token long input produced 122 tokens at EOS in 230.732 seconds,
including 215.727 seconds prefill and 14.982 seconds generation. Neither output
was truncated, tokenizer counts matched and long decode coverage was met within
the 360-second bound.

All six reported buffers matched the Q3/4K reference: mapped weights
1,480.00 MiB, REPACK 352.12 MiB, KV 32 MiB, base recurrent state 73.79 MiB,
compute 70.50 MiB and output 0.38 MiB. After-load/long working sets were
1,994.23/2,145.66 MiB; private bytes were 654.26/756.11 MiB. All 234 samples
were retained, with maximum interval 1.555 seconds and minimum available RAM
1.540 GiB. No sampled memory-floor or deadline stop occurred. The power request
released, no server remained at review and the filtered sleep-event query found
no matching events.

Thirteen native exports, the guard and four provenance files are preserved
unchanged with checksums. This is Q3 repetition 2 of 3; reference 011 remains
outside that group. See the [completed manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-REQUEST-Q3-4K-REPEAT-015.run-manifest.json),
[raw record](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-REQUEST-Q3-4K-REPEAT-015/README.md)
and [derived review](../../experiments/processed-results/8gb-windows-laptop/native-q3-4k-repeat-015-review.json).

### NATIVE-8GB-REQUEST-Q2-4K-REPEAT-016 — Q2 repetition 3 completed

On 13 December 2026, Q2-4096 completed both fixed requests through the unchanged
E2A87587 diagnostic and 2AC9E756 awake launcher. The launcher began 393.203
seconds after a new Windows boot, with AC power and the Balanced scheme
recorded. Effective 4K context, CPU/F16 K/V, eight threads, batch/microbatch
128, flash attention off and one slot matched the protocol.

The 11-token short input produced 128 tokens in 9.197 seconds wall time.
The 3,274-token long input produced 128 tokens in 202.970 seconds, including
185.376 seconds prefill and 17.579 seconds generation. Both reached the output
cap without a truncation flag. Tokenizer counts matched and long decode
coverage was met within the 360-second bound.

Reported buffers matched the earlier Q2/4K runs: mapped weights 1,166.03 MiB,
KV 32 MiB, base recurrent state 73.79 MiB, compute 70.50 MiB and output
0.38 MiB; REPACK was not reported. After-load/long working sets were
1,328.20/1,479.83 MiB; private bytes were 300.87/402.49 MiB. All 210 samples
were retained, with maximum interval 1.096 seconds and minimum available RAM
1.832 GiB. No sampled memory-floor or deadline stop occurred. The power request
released, no server remained at review and the filtered sleep-event query found
no matching events.

Thirteen native exports, the guard and four provenance files are preserved
unchanged with checksums. All three numbered Q2 attempts are complete; the
pooled comparison follows completion of Q3 repetition 3. See the
[completed manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-REQUEST-Q2-4K-REPEAT-016.run-manifest.json),
[raw record](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-REQUEST-Q2-4K-REPEAT-016/README.md)
and [derived review](../../experiments/processed-results/8gb-windows-laptop/native-q2-4k-repeat-016-review.json).

### NATIVE-8GB-REQUEST-Q3-4K-REPEAT-017 — Q3 repetition 3 completed

On 13 December 2026, Q3-4096 completed both requests through the unchanged
E2A87587 diagnostic and 2AC9E756 awake launcher. The launcher began 269.094
seconds after a new Windows boot, with AC power and the Balanced scheme
recorded. Effective 4K context, CPU/F16 K/V, eight threads, batch/microbatch
128, flash attention off and one slot matched the protocol.

The 11-token short input produced 82 tokens at EOS in 8.126 seconds wall time.
The 3,274-token long input produced 122 tokens at EOS in 253.989 seconds,
including 233.154 seconds prefill and 20.800 seconds generation. Neither output
was truncated, tokenizer counts matched and long decode coverage was met within
the 360-second bound.

All six reported buffers matched the Q3/4K reference: mapped weights
1,480.00 MiB, REPACK 352.12 MiB, KV 32 MiB, base recurrent state 73.79 MiB,
compute 70.50 MiB and output 0.38 MiB. After-load/long working sets were
1,994.24/2,138.06 MiB; private bytes were 654.37/755.80 MiB. All 258 samples
were retained, with maximum interval 1.586 seconds and minimum available RAM
1.450 GiB. No sampled memory-floor or deadline stop occurred. The power request
released, no server remained at review and the filtered sleep-event query found
no matching events.

Thirteen native exports, the guard and four provenance files are preserved
unchanged with checksums. This completes three numbered attempts for each
model; all six met the comparison gates. First-use reference 011 is not pooled.
The [three-run comparison](../../experiments/processed-results/8gb-windows-laptop/native-4k-repetition-comparison/README.md)
reports Q2 long-request mean 202.237 seconds (198.746–204.996) and Q3 mean
245.465 seconds (230.732–253.989), with matching named allocations across each
model's repetitions. This supports initial native repeatability, not a full-app
RAM threshold or long-term reliability claim. See the
[completed manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-REQUEST-Q3-4K-REPEAT-017.run-manifest.json),
[raw record](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-REQUEST-Q3-4K-REPEAT-017/README.md)
and [derived review](../../experiments/processed-results/8gb-windows-laptop/native-q3-4k-repeat-017-review.json).

### NATIVE-8GB-H1B-Q4-4K-COMPAT-018 — H 1B Q4_K_M, 4K chat compatibility

On 13 December 2026, the verified 1B file completed native startup and one
user-only chat-formatted request after Windows Restart. The 41-token templated
input produced 100 tokens with nonempty text and normal stop in 5.698 seconds
wall time. Health readiness was 2.133 seconds; engine generation was reported
at 19.382 tokens/s. No answer-quality score or repeatability claim is made.

Mapped/REPACK buffers were 853.47/632.55 MiB. KV 32 MiB and base recurrent state
55.37 MiB matched structural predictions; compute/output were 29.50/0.38 MiB.
Eleven samples retained at least 1.838 GiB available RAM, with maximum interval
1.178 seconds. No sampled memory-floor or deadline stop occurred. Cleanup and
power-request release succeeded. Eighteen unchanged originals are checksummed.
See the [manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-H1B-Q4-4K-COMPAT-018.run-manifest.json)
and [raw evidence](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-H1B-Q4-4K-COMPAT-018/README.md).
The next gated check is 350M Q4_K_M/4K, with another Restart.

### NATIVE-8GB-H350M-Q4-4K-COMPAT-019 — H 350M Q4_K_M, 4K chat compatibility

On 13 December 2026, the verified 350M model completed native startup and one
short user-only chat request after Windows Restart. Its 41-token templated
input produced 63 tokens with nonempty text and normal stop in 1.138 seconds.
Health readiness was 0.924 seconds; reported generation was 63.498 tokens/s.

Mapped/REPACK buffers were 208.31/127.33 MiB. KV 16 MiB and base recurrent
state 21.57 MiB matched independent structural predictions; compute/output
were 27.75/0.38 MiB. Five samples retained at least 2.732 GiB available RAM,
with maximum interval 1.069 seconds. No memory-floor or deadline stop occurred.
Cleanup and power-request release succeeded. Eighteen originals are checksummed.
See the [manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-H350M-Q4-4K-COMPAT-019.run-manifest.json)
and [raw evidence](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-H350M-Q4-4K-COMPAT-019/README.md).

Both smaller-model startup/short-request checks are complete. These are native
compatibility observations with matched structural predictions, not full-app,
output-quality or repeated-reliability results. Their chat-formatted timings
must not be pooled with the earlier plain-completion Q2/Q3 cohort.

### NATIVE-8GB-Q3-4K-REPACK-ON-020 — enabled control for the REPACK pilot

On 13 December 2026, Q3/4K completed independent short/long plain-completion
requests with explicit `--repack`. The 11-token short input produced 82 tokens
in 7.381 seconds; the 3,274-token long input produced 122 in 251.516 seconds.
Both were nonempty, stopped at EOS and were not truncated. Engine long-input
prefill/generation were 230.642/20.835 seconds. Decode coverage was met.

REPACK 352.12 MiB agreed with the 352.125 MiB source-derived prediction.
Other named buffers matched the Q3/4K reference. The 254 samples retained at
least 1.403 GiB available RAM, with maximum interval 1.661 seconds. Cleanup
and power-request release succeeded. Eighteen originals are checksummed in the
[raw record](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-REPACK-ON-020/README.md);
the [manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-REPACK-ON-020.run-manifest.json)
records observations separately from the preserved pre-run definition.
Run 021 is still required before interpreting the on/off trade-off.

### NATIVE-8GB-Q3-4K-REPACK-OFF-021 — disabled condition and initial pair review

On 13 December 2026, Q3/4K completed both fixed requests with `--no-repack`.
The short input produced 76 tokens in 9.687 seconds; the 3,274-token long input
produced 110 in 264.217 seconds. Both were nonempty and ended at EOS without
truncation. No REPACK allocation was reported. KV/recurrent and other named
buffers matched 020. The 269 samples retained at least 1.665 GiB available RAM,
with maximum interval 1.705 seconds. Cleanup and power-request release succeeded.

The [manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-REPACK-OFF-021.run-manifest.json)
and [raw record](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-REPACK-OFF-021/README.md)
retain 18 checksummed originals. The
[pilot comparison](../../experiments/processed-results/8gb-windows-laptop/native-repack-pilot/README.md)
verifies identical prompt definitions and commands differing only by the flag
and port. Disabled sampled peak working set/private bytes were 351.90/352.66
MiB lower, while long prefill took 15.252 seconds longer. Starting RAM and
generated output lengths differed; this pair does not establish repeatable
savings, output equivalence or a default-policy recommendation.

### NATIVE-8GB-Q3-4K-REPACK-OFF-REPEAT-022 — pair 1, disabled condition

On 13 December 2026, the first planned repetition completed with REPACK off.
The short input produced 76 tokens in 8.907 seconds; the 3,274-token long input
produced 110 in 261.208 seconds. Both were nonempty and ended at EOS without
truncation. Long prefill/generation were 242.982/18.182 seconds. No REPACK
buffer was reported; KV/recurrent allocations matched predictions.

After-load private bytes were 301.168 MiB. The 264 samples retained at least
1.701 GiB available RAM, with maximum interval 1.317 seconds. Cleanup and
power-request release succeeded. The
[manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-REPACK-OFF-REPEAT-022.run-manifest.json)
and [raw record](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-REPACK-OFF-REPEAT-022/README.md)
retain 18 checksummed originals. Pair 1 awaits enabled run 023; pilot results
remain excluded from primary pooling.

### NATIVE-8GB-Q3-4K-REPACK-ON-REPEAT-023 — pair 1, enabled condition

On 13 December 2026, Q3/4K completed the enabled member of pair 1. Short/long
requests produced 82/122 tokens in 8.027/237.645 seconds. Long prefill and
generation were 222.553/15.058 seconds. Both responses were nonempty and ended
at EOS without truncation. REPACK 352.12 MiB matched the prediction.

The 241 samples retained at least 1.377 GiB available RAM, with maximum
interval 1.668 seconds. Cleanup and power release succeeded. Eighteen originals
are checksummed in the [raw record](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-REPACK-ON-REPEAT-023/README.md);
the [manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-REPACK-ON-REPEAT-023.run-manifest.json)
contains the reviewed measurements. Parsed prompt definitions and normalised
command arguments match 022, allowing the flag and port. Pair 1 is complete;
no pooled effect estimate is made before the remaining scheduled pairs.

### NATIVE-8GB-Q3-4K-REPACK-ON-REPEAT-024 — pair 2, enabled condition

On 13 December 2026, pair 2's enabled condition completed after Windows
Restart, with AC and Balanced power recorded. The short input produced 82
tokens in 10.034 seconds; the 3,274-token long input produced 122 in 253.996
seconds. Engine long prefill/generation were 232.891/21.071 seconds. Both
outputs were nonempty and ended at EOS without truncation; decode coverage
was met. REPACK 352.12 MiB and other named buffers matched predictions.

The 259 samples retained at least 1.540 GiB available RAM, with maximum
interval 1.767 seconds. No memory-floor/deadline stop occurred. Cleanup and
power-request release succeeded; no server remained at review. Eighteen
originals are checksummed, including the executed source and original planned
manifest. Input definitions matched 023. Pair 2 awaits disabled run 025.

Known local model/runtime paths remain in originals. No weights or executables
are included. No pooled effect estimate or quality/reliability claim is made.

See the [manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-REPACK-ON-REPEAT-024.run-manifest.json)
and [raw evidence](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-REPACK-ON-REPEAT-024/README.md).

### NATIVE-8GB-Q3-4K-REPACK-OFF-REPEAT-025 — pair 2, disabled condition

On 13 December 2026, pair 2's disabled condition completed after Windows
Restart, with AC and Balanced power recorded. Short/long requests produced
76/110 tokens in 8.439/267.686 seconds. Long prefill/generation were
248.864/18.757 seconds. Both outputs were nonempty and ended at EOS without
truncation; decode coverage was met. No REPACK buffer was reported; KV and
recurrent allocations matched predictions.

Across 271 samples, minimum available RAM was 1.638 GiB and maximum
interval 1.713 seconds. No memory/deadline stop occurred. Cleanup and power
release succeeded; no server remained at review. Eighteen unchanged originals
are checksummed, with source/pre-run manifest hashes matching the power record.
Prompt definitions and normalised commands match 024, allowing flag and port.
Pair 2 is complete; pair 3 remains before primary pooled analysis.

See the [manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-REPACK-OFF-REPEAT-025.run-manifest.json)
and [raw record](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-REPACK-OFF-REPEAT-025/README.md).

### NATIVE-8GB-Q3-4K-REPACK-OFF-REPEAT-026 — pair 3, disabled condition

On 13 December 2026, pair 3's disabled condition completed after Windows
Restart, with AC and Balanced power recorded. Short/long requests produced
76/110 tokens in 9.819/286.332 seconds. Long prefill/generation were
269.208/17.072 seconds. Both were nonempty and ended at EOS without truncation;
long decode coverage was met. No REPACK buffer was reported; other named
buffers matched predictions. Prompt definitions matched the preceding off run.

Across 289 samples, minimum available RAM was 1.599 GiB and maximum
interval 1.503 seconds. No memory/deadline stop occurred. Cleanup and power
release succeeded; no server remained at review. Eighteen unchanged originals
are checksummed, including source and pre-run manifest matching power-record
hashes. Pair 3 awaits enabled run 027; no pooled effect estimate is made yet.

See the [manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-REPACK-OFF-REPEAT-026.run-manifest.json)
and [raw record](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-REPACK-OFF-REPEAT-026/README.md).

### NATIVE-8GB-Q3-4K-REPACK-ON-REPEAT-027 — pair 3, enabled condition

On 13 December 2026, pair 3's enabled condition completed after Windows
Restart, with AC and Balanced power recorded. Short/long requests produced
82/122 tokens in 9.908/265.573 seconds. Long prefill/generation were
243.806/21.736 seconds. Both outputs were nonempty and ended at EOS without
truncation; long decode coverage was met. REPACK 352.12 MiB and other named
buffers matched predictions.

Across 271 samples, minimum available RAM was 1.242 GiB and maximum
interval 1.566 seconds. No memory/deadline stop occurred. Cleanup and power
release succeeded; no server remained at review. Eighteen unchanged originals
are checksummed; source and planned-manifest hashes match power records.
Parsed input definitions and normalised commands matched 026. All three pairs
are complete; primary pooling excludes exploratory pilot 020/021.

See the [manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-REPACK-ON-REPEAT-027.run-manifest.json)
and [raw record](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-REPACK-ON-REPEAT-027/README.md).

### REPACK paired cohort 022–027 — completed comparison

All six scheduled sessions completed, with three observations per mode and
three matched pairs. Pilot 020/021 remains excluded. The
[derived comparison](../../experiments/processed-results/8gb-windows-laptop/native-repack-repetitions/README.md)
verified 108 original-file hashes, matching command/prompt definitions and
six separate boots. REPACK off reduced after-load private bytes by a paired
mean 352.960 MiB (352.473–353.277 MiB reductions) and increased long prefill
by 20.601 seconds (15.972–25.401). Sampled peak working-set reductions averaged
355.207 MiB. Output lengths differed (off 110, on 122 long-output tokens), so
wall-time/generation differences are not identical generated work. Starting RAM,
cache, thermal and clock conditions vary. No app-policy or universal-RAM claim
is made. Source-based REPACK sizing is supported by these native observations;
full-app and workload evaluation remain required.

### NATIVE-8GB-Q3-4K-CHAT-REUSE-028

22 December 2026. Eight uninterrupted student chat turns completed on a single
native Q3/4K slot with REPACK enabled, cache RAM zero and the default limit of
32 checkpoints. No title request ran. Turns 2-8 evaluated 183 of 5,353 total
formatted input tokens across requests. Five 73.794 MiB checkpoints appeared
on turns 1, 3, 5, 7 and 8. Server private memory rose from 654.35 MiB after
loading to 1,028.68 MiB after turn eight. The 368.97 MiB total checkpoint size
is calculated from log lines. The contribution of checkpoints to memory and
reuse needs a controlled comparison.

[Raw evidence](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-CHAT-REUSE-028/README.md) | [Manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-CHAT-REUSE-028.run-manifest.json)

### NATIVE-8GB-Q3-4K-CHAT-CP4-029

22 December 2026. With the checkpoint limit set to four, all eight requests
and reconstructed replies matched 028. On turn eight the engine evicted
the oldest checkpoint and saved a replacement. Private bytes rose by
0.27 MiB from turn seven to eight and ended 74.19 MiB below 028.
Both sessions evaluated 183 and reused 5,170 of 5,353 formatted tokens
across turns 2-8, confirmed by prompt_n and cache_n in the final SSE events.
Summed prefill took 13.58 s versus 14.62 s in 028. One run per condition
cannot establish a speed advantage. Neither session included a title request.

[Raw evidence](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-CHAT-CP4-029/README.md) | [Manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-CHAT-CP4-029.run-manifest.json)

#### E11 checkpoint memory estimate from runs 028 and 029

For the pinned CPU engine and H Micro Q3_K_M at 4,096 tokens with F16 cache,
each context checkpoint in these two logs reported 73.794 MiB. Estimate the
retained checkpoint payload at time $t$ as

$$
M_{\mathrm{checkpoints}}(t) \approx N_{\mathrm{retained}}(t) \times 73.794\ \mathrm{MiB}.
$$

Count creations less evictions and invalidations in the active slot. The
configured limit caps the count. It does not allocate every checkpoint at
startup. For checkpoints of different sizes, sum the retained sizes.

| After turn 8 | Limit | Retained | Calculated payload (MiB) | Measured server private memory (MiB) |
| --- | ---: | ---: | ---: | ---: |
| 028 | 32 | 5 | 368.970 | 1,028.68 |
| 029 | 4 | 4 | 295.176 | 954.49 |

The calculated difference was 73.794 MiB. The observed private-memory
difference was 74.19 MiB. These are retrospective checks on two sessions.
The formula excludes live inference state, other allocations and changes in
physical residency. Predicting the retained count before a chat remains open.

In 029, task 1114 logged 1,327 cached tokens before removing the checkpoint
at token 38 and saving one at 1,351. The final stream event reported 1,327
cached and 28 evaluated tokens. This turn did not test recovery after the
eviction. Check lower limits and a separate title request before choosing a
default. See the [pinned server implementation](https://github.com/AtomicBot-ai/atomic-llama-cpp-turboquant/blob/519f0c594a8e31467d2e2f2cf17054c9e7e11536/tools/server/server-context.cpp#L3039).

### NATIVE-8GB-Q3-4K-CHAT-CP1-030

22 December 2026. All eight requests and replies matched 028. With one
checkpoint allowed, the server created five and replaced the previous one
on turns 3, 5, 7 and 8. On turn 4, after the first replacement, it reused
556 of 585 input tokens. Across turns 2-8 it reused 5,170 tokens and processed
183 in 13.32 s of prompt evaluation. The counts matched 028 and 029.

Server private memory rose from 730.74 MiB after turn 1 to 732.86 MiB
after turn 8. The final working set was 2,081.25 MiB. The 163 samples
recorded a minimum of 1,197.52 MiB available system memory. The longest
sampling interval was 1.80 s. Shorter peaks may have gone unobserved.

[Raw evidence](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-CHAT-CP1-030/README.md) | [Manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-CHAT-CP1-030.run-manifest.json)

#### E11 live state and saved checkpoints

The engine can use the state of an ongoing conversation to continue a
matching sequence. A checkpoint saves an earlier position for a possible
return to it. Run 030 shows that replacing older checkpoints did not increase
the number of input tokens processed in this uninterrupted chat.

The estimate above gives 4 x 73.794 = 295.176 MiB less checkpoint payload
for 030 than 028 at turn 8. The measured difference in server private memory
was 295.82 MiB. This agreement covers one chat per setting.

Hypothesis for 031, recorded before execution: with zero saved checkpoints,
the live state alone may support the same token reuse. Compare cache_n,
prompt_n and prompt_ms against 028 on each turn. A separate title request
could interrupt the single slot. None of these three runs tested that case.

### NATIVE-8GB-Q3-4K-CHAT-CP0-031

22 December 2026. The engine confirmed context checkpoints disabled.
All eight requests matched 028. Turn 1 produced the same answer. Turn 2
reused 222 tokens and evaluated 24, then produced a different answer.
From turn 3 the replay supplied the answers from 028 instead of continuing
031's own replies. The engine logged six full prompt reprocessing warnings
and reported zero cached tokens on each of turns 3-8.

Across turns 2-8 the engine processed 5,131 tokens in 360.76 s of prompt
evaluation. Turn 8 alone took 95.52 s to process 1,355 input tokens.
Final server private memory was 667.24 MiB and working set was 2,003.22 MiB.
Available system memory stayed above the 512 MiB floor in all 503 samples
(minimum 1,327.03 MiB, longest interval 1.42 s). Cleanup completed.

This measures fixed replay with diverging history. It leaves open whether
zero checkpoints can sustain reuse when each request includes the engine's
own previous replies. No title request was sent.

[Raw evidence](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-CHAT-CP0-031/README.md) | [Manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-CHAT-CP0-031.run-manifest.json)

#### E11 fixed replay comparison

| Run | Limit | Retained at end | Final private MiB | Cached tokens | Evaluated tokens | Prompt evaluation (s) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 028 | 32 | 5 | 1,028.68 | 5,170 | 183 | 14.62 |
| 029 | 4 | 4 | 954.49 | 5,170 | 183 | 13.58 |
| 030 | 1 | 1 | 732.86 | 5,170 | 183 | 13.32 |
| 031 | 0 | 0 | 667.24 | 222 | 5,131 | 360.76 |

Token counts and time sum cache_n, prompt_n and prompt_ms (converted to
seconds) from the final stream events for turns 2-8. Private memory uses
the after_8 sample. Run 030 saved 295.82 MiB relative to 028 with matching
answers and reuse. Run 031 saved another 65.63 MiB. Only 031 diverged from
the replay history, so these runs cannot isolate the cost of disabling
checkpoints in a continuous chat. Test zero with live replies before
introducing a title request. Each limit has one observation on this device.

### NATIVE-8GB-Q3-4K-CHAT-CP0-LIVE-032

22 December 2026. With checkpoints disabled, all eight requests used the
same student questions as 028 and included this session's own earlier
answers. I checked each history against the reconstructed response streams.
The first two replies matched 031 exactly. At turn 3, run 031 supplied the
answer from 028 and evaluated all 431 tokens in 28.94 s. Run 032 continued
with its own answer, reused 424 tokens and evaluated 24 in 1.79 s.

Across turns 2-8 the engine reused 5,564 of 5,747 input tokens (96.82%)
and evaluated 183 in 13.40 s. There were no forced full rereads. Server
private memory rose from 654.35 MiB after load to 659.48 MiB after turn 8.
Final working set was 2,008.58 MiB. The minimum available system memory
across 196 samples was 1,536.53 MiB. The longest sampling gap was 1.38 s.
Cleanup completed and the power guard was released.

[Raw evidence](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-CHAT-CP0-LIVE-032/README.md) | [Manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-CHAT-CP0-LIVE-032.run-manifest.json)

#### E11 live history comparison

The result supports the hypothesis recorded after 030. This engine reused
the ongoing conversation without saved checkpoints. The history mismatch
in 031 helps explain its full rereads. The initial difference in wording
between 028 and 031 remains unexplained.

Final private memory was 369.20 MiB below 028. Five retained checkpoints
in 028 imply 368.97 MiB of payload. This comparison concerns end-of-chat
private bytes. After load both runs measured 654.35 MiB. Input lengths
and answers differed, and neither run included a title request. Test the
effect of an intervening title on the single slot before choosing a limit.

### NATIVE-8GB-Q3-4K-CHAT-TITLE-033

22 December 2026. The native server used the default 32-checkpoint limit.
One independent title request produced "Local Network PDF Sharing" in
15.62 s wall time, including 15.09 s of prompt evaluation. The title and
turn 2 each restored the same 38-token checkpoint (tasks 140 and 148).
All eight chat histories matched this run's own replies and excluded the title.

The first two user requests matched 028 exactly, including the first reply
in the second request. At turn 2, 033 reused 38 and evaluated 208 tokens
in 14.30 s. Without the title, 028 reused 222 and evaluated 24 in 1.73 s.
The extra 184 evaluated tokens corresponded to 12.57 s more reading time
in this pair. Turn 3 reused 438 of 462 tokens. Turns 3-8 evaluated 159
tokens in total. No forced full rereads occurred.

Across turns 2-8, excluding the title, prompt evaluation took 25.90 s.
Five checkpoints remained at turn 8. Final server private memory was
1,030.59 MiB and working set was 2,382.46 MiB. The minimum available
system memory across 202 samples was 1,678.05 MiB. The longest sampling
gap was 1.44 s. This single sequential test does not measure UI delay
or the behaviour of a user sending a message while a title is pending.

[Raw evidence](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-CHAT-TITLE-033/README.md) | [Manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-CHAT-TITLE-033.run-manifest.json)

### NATIVE-8GB-Q3-4K-CHAT-CP0-TITLE-034

22 December 2026. The CPU server confirmed zero context checkpoints.
The title request matched 033 and produced "Local Network PDF Sharing".
It evaluated all 286 tokens in 17.36 s and finished in 17.84 s wall time.
The engine logged forced full processing for the title and turn 2 only.

The turn 2 request matched 032 and 033. With no title, 032 evaluated
24 of 246 tokens in 1.59 s. With a title, 034 evaluated all 246 in
16.84 s. Run 033 restored 38 tokens and evaluated 208 in 14.30 s.
Turn 3 in 034 reused 492 of 516 tokens. Turns 3-8 evaluated 159 tokens
in total. Each saved chat request included its own previous replies.

Across turns 2-8, excluding the title, 034 reused 5,845 tokens and
evaluated 405 in 28.40 s. Server private memory was 654.35 MiB after
load and 660.75 MiB after turn 8. Final working set was 2,013.62 MiB.
Minimum available system memory was 1,581.20 MiB across 231 samples.
The longest sampling interval was 1.79 s. Cleanup completed.

Final private memory was 369.83 MiB lower than 033. The five checkpoints
in 033 account for an estimated 368.97 MiB of payload. Answer lengths
varied, and each condition ran once. Title wall time and prompt evaluation
are separate measures. The test did not measure time waiting in the UI.

[Raw evidence](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-CHAT-CP0-TITLE-034/README.md) | [Manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-CHAT-CP0-TITLE-034.run-manifest.json)

### NATIVE-8GB-Q3-4K-CHAT-CP1-TITLE-035

22 December 2026. The title and turn 2 each restored the 38-token
checkpoint. All eight chat requests, the title request and their reconstructed
replies matched 033. The title took 16.91 s wall time. Turn 2 evaluated 208
tokens in 14.53 s. Turn 3 reused 438 of 462 tokens. The engine created five
checkpoints and evicted four, leaving one after turn 8.

Server private memory was 654.21 MiB after load and 734.61 MiB after turn 8.
Final working set was 2,087.13 MiB. Minimum available system memory was
1,593.90 MiB across 214 samples. The longest sampling gap was 1.30 s.
Cleanup completed and the power guard was released.

[Raw evidence](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-CHAT-CP1-TITLE-035/README.md) | [Manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-CHAT-CP1-TITLE-035.run-manifest.json) | [E11 comparison](../../experiments/processed-results/8gb-windows-laptop/native-chat-reuse/README.md)

### NATIVE-8GB-Q3-4K-THREADS-P8-D8-PILOT-036

23 December 2026. [Manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P8-D8-PILOT-036.run-manifest.json) and [evidence checksums](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-THREADS-P8-D8-PILOT-036/SHA256SUMS.txt). Restart on AC, Balanced power plan, normal warmup. Native Q3_K_M at 4096 with REPACK on and eight threads per phase.

The server processed all 3276 tokens without reuse in 210.205 s and generated 91 tokens in 11.660 s. The client received text after 210.323 s and finished after 221.953 s. The response described file sharing and stopped normally. Two 73.794 MiB checkpoints appeared in the log.

Across 212 samples the maximum gap was 1.510 s. Server working set and private bytes peaked at 2222.3 and 831.3 MiB respectively. Minimum available memory was 1497.6 MiB. Reported MHz stayed constant. Relative performance varied. Cleanup succeeded. Exclude this instrumentation pilot from comparisons. Redacted local paths in evidence copies. Original hashes are under provenance.

### NATIVE-8GB-Q3-4K-THREADS-P8-D8-R1-037

23 December 2026. [Manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P8-D8-R1-037.run-manifest.json) and [checksums](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-THREADS-P8-D8-R1-037/SHA256SUMS.txt). The first invocation stopped at the AC check before server launch. The recorded run started on AC with Balanced power and finished normally.

Block 1, Q3_K_M at 4096, REPACK on, eight threads per phase. The request and answer text matched pilot 036. Prompt processing took 222.665 s for 3276 tokens with zero reuse. Generation took 15.542 s for 91 tokens. Client first text arrived at 222.766 s and completion at 238.318 s. The log records two 73.794 MiB checkpoints.

Across 226 samples the longest gap was 1.591 s. Sampled server peaks were 2222.0 MiB working set and 830.6 MiB private bytes. Minimum available RAM was 1323.0 MiB. This is the first formal observation.

### NATIVE-8GB-Q3-4K-THREADS-P4-D8-R1-038

23 December 2026. [Manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P4-D8-R1-038.run-manifest.json) and [checksums](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-THREADS-P4-D8-R1-038/SHA256SUMS.txt). Block 1, Q3_K_M at 4096, REPACK on, four prompt and eight answer threads. Restart on AC, Balanced power. The request and answer text matched 037. The server processed 3276 tokens without reuse in 258.352 s and generated 91 tokens in 15.731 s. First text arrived after 258.451 s and the request finished after 274.156 s. Two 73.794 MiB checkpoints were logged.

The 264 samples had a maximum gap of 1.600 s. Sampled server peaks were 2221.4 MiB working set and 830.0 MiB private bytes. Minimum available RAM was 1544.3 MiB. Between the first and last prefill samples, server CPU seconds divided by elapsed seconds averaged 3.24 logical processors versus 7.38 in 037. Prompt processing took 35.69 s longer. The remaining blocks will test repeatability.

### NATIVE-8GB-Q3-4K-THREADS-P2-D8-R1-039

23 December 2026. [Manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P2-D8-R1-039.run-manifest.json) and [checksums](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-THREADS-P2-D8-R1-039/SHA256SUMS.txt). Block 1, Q3_K_M at 4096, REPACK on, two prompt and eight answer threads. Restart on AC, Balanced power. The request and answer text matched 037 and 038. The server processed 3276 tokens without reuse in 314.774 s and generated 91 tokens in 10.667 s. First text arrived after 314.898 s and the request finished after 325.557 s. Two 73.794 MiB checkpoints were logged.

Across 314 samples the longest gap was 1.700 s. Sampled server peaks were 2221.4 MiB working set and 830.3 MiB private bytes. Minimum available RAM was 1053.5 MiB. Server CPU seconds divided by elapsed seconds between the first and last prefill samples averaged 1.42 logical processors. Prompt processing took 92.11 s longer than in 037. Generation was faster despite the unchanged eight answer threads. The cause remains unresolved.

### NATIVE-8GB-Q3-4K-THREADS-P6-D8-R1-040

23 December 2026. [Manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P6-D8-R1-040.run-manifest.json) and [checksums](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-THREADS-P6-D8-R1-040/SHA256SUMS.txt). Block 1, Q3_K_M at 4096, REPACK on, six prompt and eight answer threads. Restart on AC, Balanced power. The request and answer text matched 037 through 039. The server processed 3276 tokens without reuse in 240.933 s and generated 91 tokens in 12.959 s. First text arrived after 241.042 s and the request finished after 253.959 s. Two 73.794 MiB checkpoints were logged.

Across 249 samples the longest gap was 1.672 s. Sampled server peaks were 2222.0 MiB working set and 830.4 MiB private bytes. Minimum available RAM was 1495.0 MiB. Server CPU seconds divided by elapsed seconds between the first and last prefill samples averaged 4.98 logical processors. Six prompt threads took 18.27 s longer than eight in block 1. Two further blocks remain.

### NATIVE-8GB-Q3-4K-THREADS-P4-D8-R2-041

23 December 2026. [Manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P4-D8-R2-041.run-manifest.json) and [checksums](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-THREADS-P4-D8-R2-041/SHA256SUMS.txt). Block 2, Q3_K_M at 4096, REPACK on, four prompt and eight answer threads. Restart on AC, Balanced power. The request and answer text matched 038. The server processed 3276 tokens without reuse in 249.182 s and generated 91 tokens in 12.918 s. First text arrived after 249.257 s and the request finished after 262.194 s. Two 73.794 MiB checkpoints were logged.

Across 252 samples the longest gap was 1.539 s. Sampled server peaks were 2222.0 MiB working set and 831.6 MiB private bytes. Minimum available RAM was 1497.6 MiB. Server CPU seconds divided by elapsed seconds between the first and last prefill samples averaged 3.04 logical processors. Prompt processing took 9.17 s less than in 038 with the same thread settings.

### NATIVE-8GB-Q3-4K-THREADS-P6-D8-R2-042

23 December 2026. [Manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P6-D8-R2-042.run-manifest.json) and [checksums](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-THREADS-P6-D8-R2-042/SHA256SUMS.txt). Block 2, Q3_K_M at 4096, REPACK on, six prompt and eight answer threads. Restart on AC, Balanced power. The request and answer text matched 040. The server processed 3276 tokens without reuse in 230.915 s and generated 91 tokens in 12.018 s. First text arrived after 231.027 s and the request finished after 243.031 s. Two 73.794 MiB checkpoints were logged.

Across 234 samples the longest gap was 1.467 s. Sampled server peaks were 2221.5 MiB working set and 830.1 MiB private bytes. Minimum available RAM was 1423.3 MiB. Server CPU seconds divided by elapsed seconds between the first and last prefill samples averaged 5.09 logical processors. Prompt processing took 10.02 s less than in 040 with the same thread settings.

### NATIVE-8GB-Q3-4K-THREADS-P8-D8-R2-043

23 December 2026. [Manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P8-D8-R2-043.run-manifest.json) and [checksums](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-THREADS-P8-D8-R2-043/SHA256SUMS.txt). Block 2, Q3_K_M at 4096, REPACK on, eight prompt and eight answer threads. Restart on AC, Balanced power. The request and answer text matched 037 and 042. The server processed 3276 tokens without reuse in 226.227 s and generated 91 tokens in 11.734 s. First text arrived after 226.299 s and the request finished after 238.051 s. Two 73.794 MiB checkpoints were logged.

Across 229 samples the longest gap was 1.634 s. Sampled server peaks were 2221.4 MiB working set and 829.9 MiB private bytes. Minimum available RAM was 1151.7 MiB. Server CPU seconds divided by elapsed seconds between the first and last prefill samples averaged 7.48 logical processors. Eight prompt threads saved 4.69 s relative to six in block 2, compared with 18.27 s in block 1.

### NATIVE-8GB-Q3-4K-THREADS-P2-D8-R2-044

23 December 2026. [Manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P2-D8-R2-044.run-manifest.json) and [checksums](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-THREADS-P2-D8-R2-044/SHA256SUMS.txt). Block 2, Q3_K_M at 4096, REPACK on, two prompt and eight answer threads. Restart on AC, Balanced power. The request and answer text matched 037 through 043. The server processed 3276 tokens without reuse in 283.111 s and generated 91 tokens in 14.058 s. First text arrived after 283.176 s and the request finished after 297.218 s. Two 73.794 MiB checkpoints were logged.

Across 286 samples the longest gap was 1.754 s. Sampled server peaks were 2221.3 MiB working set and 830.1 MiB private bytes. Minimum available RAM was 1395.3 MiB. Server CPU seconds divided by elapsed seconds between the first and last prefill samples averaged 0.94 logical processors. Prompt processing took 31.66 s less than in 039, but two threads remained slowest in both blocks.

### NATIVE-8GB-Q3-4K-THREADS-P6-D8-R3-045

23 December 2026. [Manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P6-D8-R3-045.run-manifest.json) and [checksums](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-THREADS-P6-D8-R3-045/SHA256SUMS.txt). Block 3, Q3_K_M at 4096, REPACK on, six prompt and eight answer threads. Restart on AC, Balanced power. The request and answer text matched 040 and 042. The server processed 3276 tokens without reuse in 241.540 s and generated 91 tokens in 11.675 s. First text arrived after 241.635 s and the request finished after 253.285 s. Two 73.794 MiB checkpoints were logged.

Across 248 samples the longest gap was 1.765 s. Sampled server peaks were 2222.3 MiB working set and 830.7 MiB private bytes. Minimum available RAM was 1381.5 MiB. Server CPU seconds divided by elapsed seconds between the first and last prefill samples averaged 4.98 logical processors. Across 040, 042 and 045, median prompt processing time was 240.93 s (range 230.92 to 241.54 s).

### NATIVE-8GB-Q3-4K-THREADS-P2-D8-R3-046

23 December 2026. [Manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P2-D8-R3-046.run-manifest.json) and [checksums](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-THREADS-P2-D8-R3-046/SHA256SUMS.txt). Block 3, Q3_K_M at 4096, REPACK on, two prompt and eight answer threads. Restart on AC, Balanced power. The request and answer text matched 039 and 044. The server processed 3276 tokens without reuse in 294.403 s and generated 91 tokens in 11.030 s. First text arrived after 294.476 s and the request finished after 305.561 s. Two 73.794 MiB checkpoints were logged.

Across 295 samples the longest gap was 1.602 s. Sampled server peaks were 2214.5 MiB working set and 830.8 MiB private bytes. Minimum available RAM was 1497.2 MiB. Server CPU seconds divided by elapsed seconds between the first and last prefill samples averaged 0.94 logical processors. Across 039, 044 and 046, median prompt processing time was 294.40 s (range 283.11 to 314.77 s).

### NATIVE-8GB-Q3-4K-THREADS-P4-D8-R3-047

23 December 2026. [Manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P4-D8-R3-047.run-manifest.json) and [checksums](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-THREADS-P4-D8-R3-047/SHA256SUMS.txt). Block 3, Q3_K_M at 4096, REPACK on, four prompt and eight answer threads. Restart on AC, Balanced power. The request and answer text matched 038 and 041. The server processed 3276 tokens without reuse in 273.414 s and generated 91 tokens in 10.877 s. First text arrived after 273.487 s and the request finished after 284.411 s. Two 73.794 MiB checkpoints were logged.

Across 275 samples the longest gap was 1.811 s. Sampled server peaks were 2214.2 MiB working set and 830.5 MiB private bytes. Minimum available RAM was 1368.2 MiB. Server CPU seconds divided by elapsed seconds between the first and last prefill samples averaged 3.11 logical processors. Across 038, 041 and 047, median prompt processing time was 258.35 s (range 249.18 to 273.41 s).

### NATIVE-8GB-Q3-4K-THREADS-P8-D8-R3-048

23 December 2026. [Manifest](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P8-D8-R3-048.run-manifest.json) and [checksums](../../experiments/raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-THREADS-P8-D8-R3-048/SHA256SUMS.txt). Block 3, Q3_K_M at 4096, REPACK on, eight threads per phase. Restart on AC, Balanced power. The server processed 3276 tokens without reuse in 214.805 s and generated 91 tokens in 10.839 s. First text arrived after 214.884 s and the request finished after 225.712 s. Two 73.794 MiB checkpoints were logged.

Across 215 samples the longest gap was 1.568 s. Sampled server peaks were 2222.5 MiB working set and 830.8 MiB private bytes. Minimum available RAM was 1245.4 MiB. The [12-run comparison](../../experiments/processed-results/8gb-windows-laptop/native-threads/README.md) selects eight prompt threads for the generation study.

### E10 generation pilot, 23 December 2026

Runs [050](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P8-D8-PILOT-050.run-manifest.json) and [051](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P8-D6-PILOT-051.run-manifest.json) used the same boot on AC and separate server processes (14056 and 10140). The second guard started 60.52 s after the first ended. Both processed 139 tokens without reuse and generated identical text up to the 384-token limit. Both answers were truncated. This pilot checks throughput and cleanup only.

| Run | Answer threads | Generation s | Tokens/s | Minimum available MiB | Samples | Maximum gap s |
|---|---:|---:|---:|---:|---:|---:|
| 050 | 8 | 45.395 | 8.459 | 1600.0 | 56 | 1.115 |
| 051 | 6 | 47.146 | 8.145 | 1634.1 | 55 | 1.073 |

Both guards released without cleanup errors. Exclude both runs from formal estimates. Proceed with the three shared-boot blocks in the protocol.

### E10 generation block 1, 23 December 2026

Four distinct servers on one AC-powered boot with eight prompt threads. The first session began 181 s after boot. Each subsequent session followed at least 60 s of cooldown. All four requests matched and produced identical text truncated at 384 tokens from 139 input tokens. Cleanup completed for each server.

| Run | Answer threads | Generation s | Tokens/s | Minimum available MiB | Samples | Maximum gap s |
|---|---:|---:|---:|---:|---:|---:|
| [052](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P8-D6-R1-052.run-manifest.json) | 6 | 49.466 | 7.763 | 1532.1 | 58 | 1.552 |
| [053](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P8-D2-R1-053.run-manifest.json) | 2 | 61.256 | 6.269 | 1571.3 | 68 | 1.074 |
| [054](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P8-D4-R1-054.run-manifest.json) | 4 | 48.005 | 7.999 | 1845.4 | 55 | 1.069 |
| [055](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P8-D8-R1-055.run-manifest.json) | 8 | 42.831 | 8.965 | 1845.3 | 51 | 1.082 |

Eight threads were fastest in this block and ran last. Compare the rotated blocks before selecting a setting.

### E10 generation block 2, 25 December 2026

Four distinct servers on one AC-powered boot with eight prompt threads. The first session began 181.66 s after boot. Each subsequent session followed at least 60 s of cooldown. All four requests matched and produced identical text truncated at 384 tokens from 139 input tokens. Cleanup completed for each server.

| Run | Answer threads | Generation s | Tokens/s | Minimum available MiB | Samples | Maximum gap s |
|---|---:|---:|---:|---:|---:|---:|
| [056](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P8-D2-R2-056.run-manifest.json) | 2 | 46.586 | 8.243 | 1683.8 | 56 | 1.221 |
| [057](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P8-D8-R2-057.run-manifest.json) | 8 | 47.866 | 8.022 | 1569.2 | 56 | 1.078 |
| [058](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P8-D6-R2-058.run-manifest.json) | 6 | 49.897 | 7.696 | 1564.3 | 58 | 1.083 |
| [059](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P8-D4-R2-059.run-manifest.json) | 4 | 46.244 | 8.304 | 1694.2 | 54 | 1.094 |

Four threads finished 0.34 s ahead of two. The last setting ran fastest in both blocks, with different thread counts. Order effects remain possible.

### E10 generation block 3, 28 December 2026

Four distinct servers on one AC-powered boot with eight prompt threads. The first session began 181.94 s after boot. Each subsequent session followed at least 60 s of cooldown. All requests matched and produced identical text truncated at 384 tokens from 139 input tokens. Cleanup completed for each server.

| Run | Answer threads | Generation s | Tokens/s | Minimum available MiB | Samples | Maximum gap s |
|---|---:|---:|---:|---:|---:|---:|
| [060](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P8-D4-R3-060.run-manifest.json) | 4 | 43.183 | 8.892 | 1639.1 | 51 | 1.679 |
| [061](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P8-D6-R3-061.run-manifest.json) | 6 | 46.229 | 8.307 | 1596.2 | 54 | 1.085 |
| [062](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P8-D8-R3-062.run-manifest.json) | 8 | 45.996 | 8.349 | 1418.2 | 55 | 1.098 |
| [063](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P8-D2-R3-063.run-manifest.json) | 2 | 51.581 | 7.445 | 1707.6 | 58 | 1.091 |

Four threads ran first and finished fastest. See the [generation comparison](../../experiments/processed-results/8gb-windows-laptop/native-threads/README.md#generation-thread-comparison).

### E9 H-1B Q4 at 4K, repacking pilots (28 December 2026)

Runs 064 and 065 used separate restarts. Runs 066 and 067 shared a restart with fresh servers and a 61-second gap. All four native chat requests completed. The last two used the messages from E10 run 037 with streaming disabled. Each pair ran with repacking enabled first.

| Run | Repack | Input tokens | Read s | Output tokens | Output tokens/s | Peak private MiB | Peak working set MiB |
|---|---|---:|---:|---:|---:|---:|---:|
| [064](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-H1B-Q4-4K-REPACK-ON-PILOT-064.run-manifest.json) | on | 41 | 0.494 | 100 | 18.20 | 931.63 | 1693.03 |
| [065](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-H1B-Q4-4K-REPACK-OFF-PILOT-065.run-manifest.json) | off | 41 | 0.599 | 99 | 19.95 | 297.19 | 1060.15 |
| [066](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-H1B-Q4-4K-REPACK-ON-LONG-PILOT-066.run-manifest.json) | on | 3276 | 44.300 | 60 | 16.89 | 997.83 | 1774.02 |
| [067](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-H1B-Q4-4K-REPACK-OFF-LONG-PILOT-067.run-manifest.json) | off | 3276 | 77.048 | 85 | 12.77 | 363.81 | 1141.47 |

Peaks are sampled server values. The log reported a 632.55 MiB repack buffer when enabled and no corresponding line when disabled. Disabling repacking reduced sampled peak private bytes by 634.44 MiB on the short request and 634.02 MiB on the long request. Reading the long prompt took 32.75 seconds longer. Starting available RAM was 235.87 MiB higher in 067. Order and differing answer lengths limit the timing comparison. Exclude these pilots from the formal paired summaries.

For configuration selection, test whether a lower-memory profile can preserve the safety reserve when the faster profile cannot fit. Use separate estimates for the two modes. The observed server difference alone cannot establish a safe application launch threshold.

### E9 H-1B Q4 at 4K, paired long-input runs (28 December 2026)

Three separate boots, two fresh servers per boot, AC connected at each start and at least 60 seconds between servers. Each request processed all 3,276 input tokens with zero cached tokens. All six completed. The 402 samples stayed above the 512 MiB floor. The longest sampling gap was 1.19 seconds rounded up. Memory columns show sampled server peaks and minimum system availability in MiB.

| Run | Block | Repack | Read s | Output tokens | Output tokens/s | Private | Working set | Available |
|---|---|---|---:|---:|---:|---:|---:|---:|
| [068](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-H1B-Q4-4K-REPACK-OFF-LONG-R1-068.run-manifest.json) | R1 | off | 72.032 | 85 | 17.65 | 363.70 | 1141.41 | 2323.31 |
| [069](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-H1B-Q4-4K-REPACK-ON-LONG-R1-069.run-manifest.json) | R1 | on | 44.893 | 60 | 16.78 | 997.87 | 1773.95 | 1997.73 |
| [070](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-H1B-Q4-4K-REPACK-ON-LONG-R2-070.run-manifest.json) | R2 | on | 46.378 | 60 | 16.96 | 997.82 | 1774.05 | 1891.11 |
| [071](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-H1B-Q4-4K-REPACK-OFF-LONG-R2-071.run-manifest.json) | R2 | off | 71.368 | 85 | 16.11 | 363.75 | 1141.34 | 2768.47 |
| [072](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-H1B-Q4-4K-REPACK-OFF-LONG-R3-072.run-manifest.json) | R3 | off | 71.005 | 85 | 17.37 | 363.96 | 1141.49 | 2625.83 |
| [073](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-H1B-Q4-4K-REPACK-ON-LONG-R3-073.run-manifest.json) | R3 | on | 57.315 | 60 | 12.67 | 998.63 | 1774.33 | 1841.98 |

| Block | Read time off/on | Extra s with off | Private saved at load / after reply (MiB) | Working set saved at load / after reply (MiB) |
|---|---:|---:|---:|---:|
| R1 | 1.605 | 27.14 | 634.11 / 634.17 | 632.50 / 632.54 |
| R2 | 1.539 | 24.99 | 634.05 / 634.07 | 632.67 / 632.71 |
| R3 | 1.239 | 13.69 | 634.71 / 634.61 | 632.89 / 632.84 |

The median paired reduction in sampled peak private memory was 634.17 MiB. The corresponding working set reduction was 632.71 MiB. The engine reported a 632.55 MiB repack buffer only when enabled. Median paired reading time increased by 24.99 seconds with repacking disabled (median ratio 1.539). Run 073 took longer to read than 069 or 070. The records do not establish why. Retain all three pairs and exclude the pilots.

Output length differed consistently by mode, so total response time mixes reading cost with answer length. Starting RAM varied and the second server could benefit from cached files. Test the lower-memory mode under pressure before setting a fallback threshold. These native runs establish neither packaged application headroom nor answer quality.

### E9 H-1B Q5_K_M at 4K (28 December 2026)

[074](../../experiments/manifests/8gb-windows-laptop/runs/NATIVE-8GB-H1B-Q5-4K-REPACK-CHECK-074.run-manifest.json) used the same short chat request as 064 and 065. With repacking enabled, the engine reported 996.57 MiB mapped and no separate CPU_REPACK buffer line. This agrees with the descriptor filter finding no eligible Q4_K tensors among 506. The request processed 41 uncached tokens in 0.793 seconds and generated 100 tokens at 17.89 tokens/s with a normal stop. Minimum sampled system availability was 2,380.93 MiB.

| Run | H-1B mode | Private after load / reply (MiB) | Working set after load / reply (MiB) |
|---|---|---:|---:|
| 064 | Q4_K_M on | 874.75 / 931.63 | 1632.36 / 1693.03 |
| 065 | Q4_K_M off | 240.33 / 297.19 | 999.63 / 1060.15 |
| 074 | Q5_K_M on | 240.70 / 297.57 | 1140.27 / 1200.75 |

After the reply, Q5 used 492.28 MiB less resident memory than Q4 with repacking enabled and 140.60 MiB more than Q4 with it disabled. The latter comparison differs by only 0.38 MiB in private bytes. Keep both measures separate when estimating fit. One native request per condition leaves quality and behaviour under pressure open.

### Memory formula check on runs 002-074 (29 December 2026)

Offline check of saved logs and samples. No new inference. The [comparison](../../experiments/processed-results/8gb-windows-laptop/native-memory-formula-check/README.md) covers 77 sessions. Calculated buffers matched the engine log within rounding. In the 47 sessions not used to set the fixed private amount, private memory after loading was within 3.5 MiB. The checkpoint save rule gave the logged positions in all 70 sessions with token records.

This follows up the E11 question about the number of checkpoints kept. The replay still uses token counts and invalidations from each log, so it does not forecast a new chat. The larger H-Micro files not run yet (E6, see the [experiment labels](../../experiments/protocols/8gb-windows-laptop/memory-predictions.md#experiment-labels)) will test the calculation on new data.

### Checkpoint rule corrected and other tools compared (29 December 2026)

Offline work on saved runs. No new inference and no model loaded.

- The [formula check](../../experiments/processed-results/8gb-windows-laptop/native-memory-formula-check/README.md) now covers runs 002-084 (87 sessions). Runs 077-079, 082 and 083 showed that its checkpoint rule was wrong when batch and micro-batch differ. With the rule corrected, all 80 sessions with token records match. The results for runs 002-074 did not change.
- The [tool comparison](../../experiments/processed-results/8gb-windows-laptop/native-tool-comparison/README.md) sets gguf-parser, the engine's `--fit` option, llmfit, RAMP and the app's estimate next to the measured values. None of them counts the repacked copy. It also records every estimate for the E6 files before they are run.
- The [compute sizes](../../experiments/processed-results/8gb-windows-laptop/native-compute-sizes/README.md) list the engine's own compute buffer size for 36 settings. The formula for flash attention off gives the same values. With flash attention on, the size is 2 bytes per context token and micro-batch token plus a fixed amount.
- The [chat requests](../../experiments/processed-results/8gb-windows-laptop/native-chat-requests/README.md) list what the engine did with its checkpoints in all 161 saved requests. A chat forecast that gets only the token counts, and how much of each input was already known, gives the same checkpoints. It works out which ones are erased instead of taking that from the log.

### Memory forecast tool (30 December 2026)

Offline work. No new inference and no model loaded. The [memory forecast tool](../../tools/GraniteEdgeAI.MemoryForecast/README.md) prints the calculated memory for a model file and the chosen settings. The [saved forecasts](../../experiments/processed-results/8gb-windows-laptop/native-memory-forecast/README.md) cover 11 published files at 4K, with the app's current settings and with micro-batch 64 and flash attention on. RAM after loading is the same as in the tool comparison.

## Run template

### RUN-<ID> — <model/configuration>

| Field | Record |
| --- | --- |
| Date/time and operator | |
| Device/Windows/build | |
| Available RAM and free storage before start | |
| App build/commit | |
| Model source, filename, SHA-256, size, weight quantisation | |
| Backend/runtime and cache/TurboQuant option | |
| Context limit and other settings | |
| Prompt and output limit | |
| Load result and duration | |
| First response / generation speed | |
| Peak process/system memory | |
| Output-quality observation | |
| Stability/headroom observation | |
| Result and full error text | |
| Screenshot/log paths | |
| Interpretation and next safe action | |

### E4/E10 Q3 at 4K, 29 December 2026

The [ten native sessions](../../experiments/processed-results/8gb-windows-laptop/native-batch-flash/README.md)
used the same 3,276-token input. Runs 075–078 were pilots. Three fresh boots
covered the comparisons 079/080, 081/082 and 083/084. Each request completed
with two checkpoints and a non-empty answer. The engine confirmed all
settings. The lowest sampled available memory was 807.7 MiB in 075.

The 64/on configuration reduced sampled peak server private memory by 87.8,
87.2 and 87.3 MiB. The engine reported a 9.30 MiB compute buffer, compared
with 70.50 MiB at 128/off. Average prompt rates were 14.85 and 14.79 tokens/s
respectively. Generation averaged 6.92 and 8.24 tokens/s. The candidate
produced 115 tokens per answer and the baseline produced 91. Use the measured
buffers for these profiles and retain the original predictions for comparison.

### E9 part C, 31 December 2026

[Runs 085–108](../../experiments/processed-results/8gb-windows-laptop/native-repack-residency/README.md)
covered eight fresh boots and 48 completed chats. Each model had a pilot and
three rotated blocks. The server processed all 57 input tokens on both requests.
All 24 trims succeeded. The minimum sampled available memory was 1,267.89 MiB.

Across the repeats, repacking reduced the non-private working set that returned
after the trim by 352.00 MiB for Q3 and 631.94 MiB for H-1B. This matches the
predicted size of the original weight pages that the engine could leave behind.
The total working set after the second chat stayed near 1,663 MiB for Q3 and
999 MiB for H-1B across all settings. Changes in available system memory
varied by block. The forced trim tests page reuse under controlled conditions.

### E11 delayed title, 31 December 2026

[Runs 109–114](../../experiments/processed-results/8gb-windows-laptop/native-chat-reuse/late-title.md)
used six fresh boots with Q3 at 4K. The one-checkpoint setting completed
all three sessions. The default completed two. Run 111 stopped during
turn 12 at 455.35 MiB available. All six produced identical answers
through turn 11. At that point one checkpoint saved about 370 MiB of
server private memory in every pair. The title processed 286 tokens
with one checkpoint and 248 with the default. Both settings processed
686 of 724 tokens on the next turn. The system memory drop in 111
occurred while server private memory was steady.

### E4/E10 settings confirmation, 31 December 2026

[Runs 115–122](../../experiments/processed-results/8gb-windows-laptop/native-batch-flash/README.md)
completed on five boots. All requests used seed 42. The new Q3 pairs
balanced the order of the earlier three. Across all six, 64/on saved
87.15–87.82 MiB in sampled peak private memory. Its median paired
generation speed was 11.09% lower, so the 10% rule retains 128/off for E6.

At 64/on the H-1B and H-350M compute buffers matched the frozen forecasts
at 7.15 and 3.93 MiB. Private memory after loading was 853.24 and 274.65
MiB, respectively, compared with forecasts of 852.45 and 277.44 MiB.

### Calculator frozen for E6, 1 January 2027

Offline work. No new inference and no model loaded.

- The [formula check](../../experiments/processed-results/8gb-windows-laptop/native-memory-formula-check/README.md#runs-085-122-made-after-the-rules-were-written)
  has a second table for runs 085-122, which were made after the rules were written.
  Private memory after loading is within 2.8 MiB in all 38 sessions.
- The chat forecast gives the same checkpoints as the log for the 139 requests of these
  runs. Measured growth was 1.2 to 4.0 MiB above the forecast.
- One checkpoint is planned for the app and used for E6. The app itself has not changed. The
  [new E6 predictions](../../experiments/protocols/8gb-windows-laptop/memory-predictions.md#e6-with-one-checkpoint)
  were written before any E6 file was run. The earlier ones are kept.

### E6 forecasts, 1 January 2027

[Runs 123–127](../../experiments/processed-results/8gb-windows-laptop/native-e6-forecast/README.md)
used five separate boots. All five Fits predictions matched completed
requests. Run 125 reached the 128-token cap. Private memory after loading
differed from the forecast by at most 1.36 MiB, working set by 0.36 MiB
and sampled growth by 2.97 MiB. H-Micro Q5_K_M finished with at least
1,532.80 MiB available. The remaining conditions are pending.

### E6 Q8_0, 1 January 2027

[Run 128](../../experiments/processed-results/8gb-windows-laptop/native-e6-forecast/README.md)
finished at the 128-token cap. The frozen rule predicted Does not fit at
3,767.62 MiB available. The minimum of 538.66 MiB stayed 26.66 MiB above
the stop. This is an incorrect fit prediction. Private memory, working set
and peak growth differed from their forecasts by +2.60, −0.20 and +2.39
MiB respectively. Run 129 remains available for the repacking comparison.

### E6 Q4_K_M repacking comparison, 1 January 2027

[Run 129](../../experiments/processed-results/8gb-windows-laptop/native-e6-forecast/README.md)
finished with the Tight classification and a minimum of 645.71 MiB
available. Compared with 126, repacking raised the post-load working set
by 1,420.12 MiB and shortened the request from 188.81 to 128.08 s.
The answers contained 94 and 119 tokens respectively.

All seven E6 sessions finished. Five Fits predictions were correct,
one Does not fit prediction was wrong and one Tight result was unscored.
All seven memory comparisons stayed within the frozen tolerances.

### Other tools on the E6 files, 2 January 2027

Offline work. No new inference. The estimates that six methods gave on 29 December are now
[next to the E6 results](../../experiments/processed-results/8gb-windows-laptop/native-tool-comparison/README.md#results-on-the-new-files-mib).
For RAM after loading, our calculator was within 1 MiB on all six files. The largest errors
of the others were between 877 MiB (llmfit) and 2,826 MiB (`--fit`). None of them
counts the repacked copy. Our calculator was made for these models and this engine.
