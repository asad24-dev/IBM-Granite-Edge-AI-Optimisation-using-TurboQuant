# Native allocation pilot 001

On 6 December 2026, Q2_K at 2,048 tokens completed the two diagnostic
requests after Windows Restart. This was a standalone CPU server using the
verified package 1.0.5.2 runtime, F16 cache, 8 threads, batch 128 and flash
attention off. The app was not running as part of this diagnostic.

The pilot validated request execution, token counting, process sampling and
cleanup, but **did not capture the allocation breakdown**. Default native
verbosity 3 omitted the weights, KV, recurrent and compute allocation lines.
Those fields remain null in the original summary. Its `completed` outcome
describes request execution, not completion of the allocation study.

| Measurement | Observed |
| --- | ---: |
| Last boot / session start, UTC | 10:23:50.5 / 10:29:19.6 |
| Start sequence to health ready | 2.081 s |
| Available RAM before launch / minimum sampled | 3,279,269,888 / 1,781,313,536 bytes |
| Sampled peak server working set / private bytes | 1,497,088,000 / 357,703,680 bytes |
| Samples / mean interval / maximum interval | 101 / 1.044 s / 1.108 s |
| Short request | 11 input tokens; 128 predicted; 10.188 generation tokens/s |
| Long request | 1,631 input tokens; 88.307 s prefill; 18.470 prefill tokens/s |

The long request's tokenizer and server token counts agree. Its single
predicted token and 0.001 ms timing produce an unusable raw rate of 1,000,000
tokens/s; this is not sustained generation performance. The original tool did
not retain termination metadata, so no definite stopping cause is assigned.

The log reports recurrent checkpoints of 73.794 MiB and a V-cache padding
warning. A checkpoint's size is not the total active recurrent allocation,
and a configured maximum of 32 checkpoints is not 32 observed allocations.
The warnings and all original lines are retained for the allocation audit.

## Evidence and limits

The 12 original exports are unchanged. `environment.json` identifies the
runtime files, captured configuration, preflight and script hash. `Q2-2048/`
contains the command, raw logs, samples, timings, prompt definition and original
derived summary. `provenance/prototype-used.ps1` is the exact local script used,
matching SHA-256 `b18425a2c7723f3fd36e722cae6e776c5afc5e12fb084eae06366785807bc836`.
It is an archived source snapshot: do not execute it inside this evidence
folder. `SHA256SUMS.txt` covers the 13 retained source files.

The diagnostic process itself reached a sampled peak working set of
202,436,608 bytes; this is not a controlled overhead comparison. Resident
working set and private committed bytes are distinct, and must not be added.
The available-memory floor stayed above 512 MiB in the samples, but brief
spikes can be missed. Cache state was not verified cold. This run does not
establish a minimum RAM requirement, full-app overhead or answer quality.

The 88.3-second prefill also requires a deliberate review of the 120-second
deadline before larger near-full-context requests. The next pilot is a short
startup-only logging check, not another long request.

See the [completed pilot manifest](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-ALLOC-PILOT-001.run-manifest.json)
and [corrected experimental tool](../../../scripts/8gb-windows-laptop/README.md).
