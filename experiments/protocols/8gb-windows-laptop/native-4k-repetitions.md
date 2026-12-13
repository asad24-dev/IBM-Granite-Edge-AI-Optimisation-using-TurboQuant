# Native 4K repetition protocol

Prepared on 13 December 2026. All seven sessions (011–017) completed and were
reviewed that day. The six numbered attempts met the comparison gates; the
[three-run comparison](../../processed-results/8gb-windows-laptop/native-4k-repetition-comparison/README.md)
keeps first-use reference 011 separate. The
[schedule](native-4k-repetition-schedule.json) links their individual manifests.
The original pre-run protocol and schedule are preserved in session 011's raw
provenance. The procedure and analysis groups below remain unchanged.

## Question and frozen inputs

How repeatable are the pinned engine's 4K allocation components, readiness,
request timings and process-memory observations on the target laptop? This
follows the [six-profile study](../../processed-results/8gb-windows-laptop/native-request-six-profile-comparison.md).
It does not find a minimum-RAM threshold for the complete application.

Keep `Invoke-NativeMemoryStudy.ps1` unchanged at SHA-256
`E2A87587A70EAA7DF1C398C6C75BB50D954D38D22D6E3DCEC739749CD85431BE`.
Use the same prepared Q2_K/Q3_K_M files, captured 4K commands and CPU runtime
from package 1.0.5.2. Manifests freeze model, runtime, launcher and capture hashes.
Engine source: AtomicBot `519f0c594a8e31467d2e2f2cf17054c9e7e11536`.

Retain 4,096 context tokens, F16 K/V, eight threads, batch/effective microbatch
128, flash attention off, one slot, cache RAM 0, fit off, normal native warmup,
offline operation and log verbosity 4. Do not tune settings during this cohort.

Send two independent, non-streamed `/completion` requests with temperature 0,
seed 42, `cache_prompt=false` and normal EOS:

- Short: `Explain what a computer network is in three sentences.`, expected
  11 tokenizer-counted input tokens, up to 128 output tokens.
- Long: the existing `notes-explanation` prefix, notes and continuation from
  [the decode protocol](native-long-input-decode-pilot.md). Tokenize the complete
  input, targeting at most 3,276 and at least 3,072 tokens. The reference count
  is 3,274, with up to 128 output tokens. Decode coverage requires at least
  32 predicted tokens and generation time above 0.1 ms.

Keep startup 30 s, each tokenizer call 30 s, short request 120 s and long request
360 s. The long bound matches sessions 006 and 008; it is not a student latency
target. Keep approximately one-second sampling and the 512 MiB available-memory stop.

## Schedule and conditions

| Order | Run ID | Profile | Analysis group |
| --- | --- | --- | --- |
| 1 | `NATIVE-8GB-REQUEST-Q3-4K-FIRST-011` | Q3-4096 | Separate restart-first-use reference |
| 2 | `NATIVE-8GB-REQUEST-Q2-4K-REPEAT-012` | Q2-4096 | Q2 repeat 1 |
| 3 | `NATIVE-8GB-REQUEST-Q3-4K-REPEAT-013` | Q3-4096 | Q3 repeat 1 |
| 4 | `NATIVE-8GB-REQUEST-Q2-4K-REPEAT-014` | Q2-4096 | Q2 repeat 2 |
| 5 | `NATIVE-8GB-REQUEST-Q3-4K-REPEAT-015` | Q3-4096 | Q3 repeat 2 |
| 6 | `NATIVE-8GB-REQUEST-Q2-4K-REPEAT-016` | Q2-4096 | Q2 repeat 3 |
| 7 | `NATIVE-8GB-REQUEST-Q3-4K-REPEAT-017` | Q3-4096 | Q3 repeat 3 |

Use **Windows Restart before every execution**, rather than shutdown/power-on.
Run one profile per boot, after at least three minutes of settling. Keep the
charger connected, lid open and the same Windows power mode selected. Close
Granite, its observer, VS Code, browsers, Notepad and other optional apps before
launching. Leave the one ordinary PowerShell terminal used for the command.
Do not stop Windows/security services or clear memory/file caches.

The launcher checks AC power, records the active power scheme, boot time and
boot-to-start interval, and refuses a boot already present in the local study's
environment or launcher records. The power scheme does not fully describe the
Windows power-mode slider; keep that selection unchanged manually. No full model
hashing, inspection, preview or inference should run between Restart and launch.
Prepared full hashes were checked before this stage; the frozen runner verifies
unchanged model size/modification time and every staged runtime hash at launch.

All seven runs use this procedure. Session 011 is separate to match the requested
first-use check; it is not a fourth pooled Q3 repetition. This is not a controlled
cold-versus-warm benchmark. Normal engine warmup remains enabled and Windows
file-cache state is not verified cold.

Review one session before issuing the next command. Each ID is used once.
Preserve blocked, stopped and incomplete attempts. If a change is necessary,
prepare a new ID and protocol revision rather than changing cohort settings
or replacing earlier evidence.

## Launch and automatic collection

Use `Invoke-AwakeNativeMemoryStudy.ps1` with the new ID, its single profile,
`-RequireFreshRestart` and `-RunManifestPath` pointing to that ID's manifest.
The manifest must match the launcher/runner hashes and local settings capture.
4K defaults to the required 360-second long deadline; 8K still defaults to
900 seconds. Mixed-context and duplicate profiles are rejected.

The launcher holds a temporary idle-sleep/display request and exclusive local
study lock; both are released on completion/error. No permanent power settings
change. Explicit sleep/lid closure can still interrupt the run. `-ValidateOnly`
checks manifest/inputs and acquires/releases the power request without inference
or a run record. Boot freshness, settling and AC enforcement apply to execution.

The runner starts the server, records preflight, sends both requests, samples
memory/CPU, saves logs/timings and closes its owned server. **Do not start the app
or another observer, enter prompts manually or open development apps during a run.**
Screenshots are not required for these standalone sessions.

Originals are under `WorkRoot/results/<ID>/`; the launcher record is
`WorkRoot/power-guards/<ID>.json`. Preserve partial files after interruption.
The launcher reports an unsuccessful native outcome as requiring review.
An ordinary script exit alone does not prove that the experiment passed.

## Review and recording

Check each attempt's identity, effective context/batch/microbatch and conditions;
readiness; tokenizer/evaluated-token agreement; output counts/stop reasons and
decode coverage; every buffer line; checkpoint activity; sampling gaps; memory
and sampler footprint; power-request release and owned-server cleanup.
A deadline is not OOM. Q2 REPACK was not reported in the reference: do not
interpret an absent line as a measured zero. Flag sampling gaps over two seconds
for review, retaining the original data rather than assuming missed peaks are zero.

Export unchanged originals to `experiments/raw-results/8gb-windows-laptop/<ID>/`
with a short README and SHA-256 list. Keep derived reviews in the campaign's
processed-results directory. Complete the manifest, append the readable test-log
entry and update the index from observations. Do not create numerical results,
raw-result folders or success entries before execution.

## Analysis declared before execution

Report three **attempts** per model and the number meeting the comparison gates.
If all qualify, report mean and min–max across those three numbered repetitions;
otherwise state the actual denominator and reason. Never fill missing values,
remove stops from the attempt count or pool session 011 to make three successes.

Aggregate per-run quantities, not all samples pooled: each buffer; readiness;
short/long wall time; native prefill/generation time and rate; after-load/after-long
working set/private bytes; per-phase sampled peaks; minimum available RAM;
sampler footprint and maximum sampling gap. Report output lengths/stop reasons
beside rates. Shorter output can reduce wall time without a faster engine.
Keep 011 and historical 003/006/008 measurements in separate reference columns.

Working set and private bytes overlap and must not be added. Native allocation
sums are not total resident RAM. Non-streamed timings do not measure time to
first visible text. These ranges describe a small quiet-workload set, not
long-term reliability, full-app admission, browser usability or answer quality.
