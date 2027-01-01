# Model/hardware compatibility core

**Status:** Byte arithmetic, planning context, phase composition, safety policy, fit
classification, candidate vocabulary and the GGUF resource estimator implemented and tested.
A second GGUF estimate for Granite 4.0 hybrid models, with a chat forecast, is used by the
[memory forecast tool](../../tools/GraniteEdgeAI.MemoryForecast/README.md) but not by the app.
Support matrix, candidate generation, mode selection, orchestration, screens and owner adapters
remain later gates.
**Last reviewed:** 2027-01-01

## Purpose

This pure `net8.0` project answers one question: given what we know about a model and what we know
about this computer, which configurations could run safely, and how much memory would each need?

```text
Model Inspection handoff  ─┐
                           ├─→  GraniteEdgeAI.ModelHardwareCompatibility.Core  ─→  selected plan
Hardware Inspection handoff┘
```

It selects a plan. It does not collect hardware, parse models, run converters, run inference or
optimise artifacts.

## Owned responsibilities

- checked byte arithmetic with typed unknowns;
- planning-context resolution;
- per-component resource estimation and per-pool peak composition;
- versioned safety and estimator policies with explicit provenance;
- safe-budget comparison and fit classification;
- complete candidate configurations with a deterministic fingerprint.

## Engine memory for Granite 4.0 hybrid models (version 2)

`Routes/Gguf/Hybrid` calculates the memory of the llama.cpp engine right after it
loads a model. **The app does not use it yet.** It still decides with version 1,
`GgufResourceEstimator`, which counts an attention cache for every layer and does
not know about the second copy of some weights.

| Part | Rule |
| --- | --- |
| Second copy | Q4_K and Q4_0 blocks with 2 or 3 dimensions and a row count that divides by 8 |
| Attention cache | 2 x attention layers x cache heads x head size x context x 2 bytes |
| Recurrent state | recurrent layers x (state x inner + (convolution - 1) x (inner + 2 x groups x state)) x 4 bytes |
| Compute buffer, flash attention off | 4 x context x micro-batch x (heads + 1) bytes, plus a fixed amount |
| Compute buffer, flash attention on | 2 x context x micro-batch bytes, plus a fixed amount |
| Output buffer | vocabulary x 4 bytes |
| Bookkeeping | 8 x weight blocks x 21,136 bytes |
| Everything else | 43.4 MiB private, 56 MiB in RAM (fitted) |

The fixed amounts in the compute buffer are read from the engine, not calculated.

The estimate gives three totals, because they answer different questions:

- `PrivateMemory`: belongs to the engine only. Windows cannot simply drop it.
- `RamAfterLoading`: RAM in use on a quiet computer, before the first message.
- `NeededMemory`: private memory plus the weights that are still read from the file.
  The originals of copied weights are left out, because the engine did not read them
  again when this was [measured on the 8 GB laptop](../../experiments/processed-results/8gb-windows-laptop/native-repack-residency/README.md).
  That test used one short chat with H-Micro Q3_K_M and H-1B Q4_K_M: after Windows was
  asked to clear the engine's RAM, the next answer brought back only the other weights. It
  has not been measured while other programs need the memory.

### What it accepts

It returns a problem instead of a number for anything outside this range:

- the pinned engine on a processor with AVX2 and without AVX-512;
- the exact shapes of H-Micro, H-1B and H-350M, with the word table also used for the
  output and not stored as Q4_K or Q4_0. The engine would copy such a table too;
- F16 cache, a micro-batch of 64 or 128, and a context of 2,048 to 8,192 tokens in
  steps of 256, because the engine rounds up to those steps.

The caller must check that the model is a `granitehybrid` model with the usual head
size, and start the engine as in the measured runs: one conversation (slot), a
memory-mapped file, a batch of 128, 8 threads, no prompt cache, no graphics card, no
draft model and no LoRA adapter.

### How it was checked

- **Measured runs:** private memory and RAM after loading are within 5 MiB in all 87
  saved sessions on the 8 GB laptop. The two fitted amounts, and most of the rules, come
  from the same runs, so this is not a test on new data.
- **Later runs:** 30 more sessions, made after the rules were written, are within 5 MiB
  too ([runs 085-122](../../experiments/processed-results/8gb-windows-laptop/native-memory-formula-check/README.md#runs-085-122-made-after-the-rules-were-written)).
  They use three of the same five files.
- **What the first 87 cover:** 5 files and 14 setups, and 49 sessions are the same one
  (H-Micro Q3_K_M at 4K). H-350M has one session, with the largest errors. H-1B was
  measured only at 4K. Flash attention on was measured only for H-Micro Q3_K_M at 4K, and
  in the later runs once each for H-1B and H-350M. Q4_0 has not been measured. The other accepted combinations
  follow from the rules.
- **Engine:** the compute buffer equals the size that the engine reports for 36 settings
  ([compute sizes](../../experiments/processed-results/8gb-windows-laptop/native-compute-sizes/README.md)).
  The fixed amounts, and the rule for flash attention on, were taken from that table, so
  it mainly shows that the size grows with the context as calculated.
- **Python:** at 4K, micro-batch 128 and flash attention off, the parts equal the
  [Python calculator](../../experiments/scripts/8gb-windows-laptop/predict_gguf_memory.py)
  for 11 published files. This checks the code, not the rules, which are the same.
- **Second copy:** the copied blocks are also counted from the real block lists of four
  files.

### Why it has its own types

Version 1 adds up parts per memory pool and phase, so it cannot show private memory, RAM
and needed memory separately, and its model facts have no recurrent layers or weight
blocks. The types look like those of the file reader, `GraniteEdgeAI.GgufFormat`, because
this library does not depend on a file format. The memory
forecast tool maps one to the other.

It is a central estimate, up to 1.6 MiB below the measured private memory, and not an
upper limit. The section on conservative numbers below is about version 1.

None of the totals includes memory added during a chat, the app itself or a safety margin.

### Growth during a chat

`HybridChatForecaster` calculates how much private memory a chat adds on top of that. It
follows the engine request by request, from token counts only.

- **Checkpoints:** the engine saves copies of the recurrent state, so that it can go back
  in a chat without reading everything again. In each request it saves at most one at the
  start of the last user message and one near the end of the input, and only if more than
  256 tokens have passed since the last one. Each is as large as the recurrent state:
  73.8 MiB on H-Micro.
- **Working space for attention scores**, with flash attention off: 2 x heads x new tokens
  x chat length bytes, with at most one micro-batch of new tokens and the length rounded
  up to 256.

It gives two numbers:

- `Growth`: for a known list of requests.
- `LargestPossibleGrowth`: the most that these two parts can add in any chat, for when the
  messages are not known. The checkpoint limit decides most of it. For a 4K context,
  micro-batch 128 and flash attention off (calculated, in MiB):

| Model | Limit 32 (engine default) | Limit 1 |
| --- | ---: | ---: |
| H-Micro | 1,213 | 106 |
| H-1B | 898 | 67 |
| H-350M | 357 | 34 |

**Limit 1 is planned for the app**, which still uses the engine's default of 32. In a
[13-turn chat](../../experiments/processed-results/8gb-windows-laptop/native-chat-reuse/late-title.md)
on H-Micro it saved about 370 MiB by turn 11. The only extra reading was 38 tokens for the
chat title. Going back further in a chat could cost more.

**Both numbers need a margin.** They leave out small parts such as the engine's lists of
tokens and text. Measured growth was 1.2 to 4.2 MiB higher in all 118 saved sessions, with
up to 8 checkpoints. The gap may be larger with more.

The caller must give every request since the engine started, also hidden ones such as a
request for a chat title, because they can erase checkpoints. All counts must be the
engine's own. A 0 for an unknown value makes `Growth` much too low, so use
`LargestPossibleGrowth` when a value is not known. `HybridChatRequest.First` and `Next` fill
in the counts for a chat that simply continues. Count one more token for an answer that was
cut or cancelled, because the chat template adds its end token. The engine's prompt cache must be off
(`--cache-ram 0`), because it keeps whole chats in memory.

The forecast gives the same checkpoints as the engine's log for all 300
[saved requests](../../experiments/processed-results/8gb-windows-laptop/native-chat-requests/README.md),
139 of them from runs made after it was written. How much of each input was already known is
taken from that log. The sessions repeat the same few inputs and never held more than 8
checkpoints, so the largest possible growth has not been measured.

## Forbidden responsibilities

- WinUI, XAML, pages, ViewModels or navigation;
- any reference to Hardware Inspection or Model Inspection production types;
- Windows-only APIs, memory collection or device enumeration;
- any path, filename, model name, hostname, credential or raw tool output.

## Why the numbers are conservative

A false-safe answer crashes the user's machine; a false-unsafe answer is an inconvenience. So every
margin is added to the requirement and never subtracted, equality counts as fitting only after all
mandatory margins are included, and any unknown input collapses a candidate to `NotEstablished`
rather than defaulting to zero.

Both policies currently ship `Provisional` provenance: their values are documented defaults, not
measurements. Every estimate built on them records the limitation. Moving either policy to
`Calibrated` is a code change today, not a data change: both are hardcoded C# factories with
private constructors, and no JSON (or other externally-loadable) asset exists yet. `Calibrated`
itself has no factory. See "Known follow-up, recorded not hidden" in the GGUF resource estimator
plan for what would need to exist first.
