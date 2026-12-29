# Model/hardware compatibility core

**Status:** Byte arithmetic, planning context, phase composition, safety policy, fit
classification, candidate vocabulary and the GGUF resource estimator implemented and tested.
A second GGUF estimate for Granite 4.0 hybrid models is implemented but not used yet.
Support matrix, candidate generation, mode selection, orchestration, screens and owner adapters
remain later gates.
**Last reviewed:** 2026-12-29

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
  This assumes that the originals of copied weights are not needed again, which is
  still to be confirmed on the 8 GB laptop.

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
- **What the runs cover:** 5 files and 14 setups, and 49 sessions are the same one
  (H-Micro Q3_K_M at 4K). H-350M has one session, with the largest errors. H-1B was
  measured only at 4K. Flash attention on and a micro-batch of 64 were measured only for
  H-Micro Q3_K_M at 4K. Q4_0 has not been measured. The other accepted combinations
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
this library does not depend on a file format. A later change will map one to the other.

It is a central estimate, up to 1.6 MiB below the measured private memory, and not an
upper limit. The section on conservative numbers below is about version 1.

None of the totals includes memory added during a chat, the app itself or a safety margin.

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
