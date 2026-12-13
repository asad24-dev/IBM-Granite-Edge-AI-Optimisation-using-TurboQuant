# Native smaller-model compatibility checks

Prepared on 13 December 2026. Formal checks 018 and 019 completed; their
manifests and raw records contain the observed results. The local request-format
diagnostic was reviewed and user-only chat selected. This follows the completed
[4K repetitions](native-4k-repetitions.md). The question is whether the same
pinned CPU engine can load two smaller official Granite models, allocate the
predicted attention/recurrent state and complete one short request. Quality,
sustained reliability and packaged-app admission thresholds are outside this check.

## Candidates and independent predictions

The [candidate register](small-model-candidates.json) pins IBM's official GGUF
revisions, file sizes, SHA-256 values, licences and source configurations.
Configuration files retain their original bytes. Predictions use those source
dimensions; startup evidence must establish whether the GGUF/runtime agrees.

| Run suffix | Candidate | Quantisation | Context | Predicted KV | Predicted base recurrent state |
| --- | --- | --- | --- | --- | --- |
| `H1B-Q4-4K-COMPAT-018` | Granite 4.0 H 1B | Q4_K_M | 4,096 | 32 MiB | 55.37109375 MiB |
| `H350M-Q4-4K-COMPAT-019` | Granite 4.0 H 350M | Q4_K_M | 4,096 | 16 MiB | 21.57421875 MiB |

Both run IDs start with `NATIVE-8GB-`. Both models have four attention layers;
1B has 36 recurrent layers and 350M has 28. For F16 K/V and the pinned runtime's
single-cell F32 recurrent layout:

```
KV bytes = attention layers × context × KV heads × head dimension × 4
inner = mamba heads × mamba head dimension
R bytes = recurrent layers × (convolution width - 1) × (inner + 2 × groups × state size) × 4
S bytes = recurrent layers × inner × state size × 4
base recurrent bytes = R + S
```

This excludes request checkpoint copies. REPACK, compute, resident weights and
total process memory are measured or left unreported, rather than assumed zero.
Compare KV/base state within 0.0051 MiB for native two-decimal log rounding.
Preserve disagreements for investigation; do not rewrite predictions to match.

## Fixed method

Use `Invoke-NativeSmallModelCheck.ps1`: `Predict` calculates dimensions;
`Validate` checks pinned local helpers/runtime without inference; `Prepare`
verifies the full official model hash and freezes metadata; `Run` checks the
planned manifest and unchanged prepared metadata without re-reading all weight
bytes immediately before measurement. Download weights outside Git and keep
them unchanged after preparation.

The checker reuses hash-pinned native sampling/request/cleanup functions and
Windows power helpers, without invoking the old entry points or changing their
H Micro allow-list. It has its own source SHA-256 in each planned manifest.

- Engine: AtomicBot `519f0c594a8e31467d2e2f2cf17054c9e7e11536`;
  server SHA-256 `D7629CEDF44EFA2F0ED0B7A5E700B4A05B890728F18C436979E0770D1CF09917`.
- Reuse captured Q2/4K arguments, replacing model, port and context, with log
  verbosity 4. Keep F16 K/V, eight threads, batch/effective microbatch 128,
  flash attention off, one slot, cache RAM 0, fit off, offline operation,
  no context shift and normal warmup.
- Windows **Restart** after final preparation; settle at least three minutes;
  confirmed AC; one attempt per boot. Keep the same power mode and lid open.
  Close Granite, its observer, VS Code, browser and optional apps. Leave the
  command terminal open. Do not disable security services or clear caches.
  File cache is not verified cold; the script holds an idle sleep request.
- Sample available RAM, system commit/cache, server/runner working set, private
  bytes and cumulative CPU time about once per second. Short peaks can be
  missed. Working set and private bytes are distinct and must not be summed.
- Stop below 512 MiB available RAM. Bounds: startup 30 s, tokenizer 30 s,
  short request 120 s. These are experiment bounds; timeout does not prove OOM.
- Short user question: `Explain what a computer network is in three sentences.`
  The revised request uses structured user-only chat, with
  `/v1/chat/completions/input_tokens` and `/v1/chat/completions`, temperature 0,
  seed 42, non-streamed, `cache_prompt=false`, normal EOS and up to 128 predicted
  tokens. The local diagnostic confirmed a nonempty user-chat response on the
  pinned 1B model. Count templated input; do not impose a plain-text token count.
  No minimum decode length is imposed on this short compatibility request.
- Save evaluated/predicted tokens, engine timings, wall time, nonempty-answer
  status and stop metadata. Do not save answer text or score quality here.

The local results include command, environment, prompt definition, timing,
samples, native stdout/stderr, allocations, prediction comparison, summary and
session/power records. Cleanup independently attempts server, sampler, HTTP
client and power-request disposal. Cleanup errors require review; existing
IDs are refused. There is no automatic retry or long request.

## Execution and review gate

1. Review the [request-format audit](native-request-format-audit.md) and run the
   separate local diagnostic before freezing the formal request format. Review
   source, protocol and planned manifests; pass model-free tests and `Validate`.
2. Download the exact two files outside Git (1,123,824,768 bytes combined),
   after checking disk space. Run `Prepare` for both before Restart.
3. Once the diagnostic is resolved, Restart, settle and execute 018 alone. Review model/runtime identity,
   startup logs, samples/gaps, outcome and predicted/reported components.
4. Once 018 is interpretable, use another Restart before 019. Preserve and
   investigate failures or prediction mismatches before continuing.
5. Export unchanged raw bytes with checksums; complete each manifest and
   readable log/index. Retain source/protocol/pre-run manifest provenance,
   following the established campaign evidence structure.

The output is a two-candidate compatibility/component table on this engine.
Supported candidates can enter later estimator, quality and workload studies.
No app policy change, release or automatic recommendation follows yet.
