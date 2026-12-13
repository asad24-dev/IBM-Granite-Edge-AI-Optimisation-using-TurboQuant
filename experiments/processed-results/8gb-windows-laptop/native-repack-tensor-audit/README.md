# Pinned CPU REPACK audit

13 December 2026. Read-only inspection of four existing GGUF files and public
source at AtomicBot commit `519f0c594a8e31467d2e2f2cf17054c9e7e11536`.
This source/tensor inspection did not run inference. The following on/off
experiments are recorded separately in runs 020–027. Public source is linked
and fingerprinted; upstream implementation files are not vendored here.

## Result

The type, shape and CPU-feature rules explain the observed REPACK allocations
for all four files. The rule was derived from source, not fitted as a percentage
of file size. The existing measurements are retrospective cross-checks, not
new held-out validation. Prospective generalisation still needs later testing.

| File | Tensor count | Eligible Q4_K tensors | Calculated REPACK MiB | Logged REPACK MiB |
| --- | ---: | ---: | ---: | ---: |
| H Micro Q2_K | 506 | 0 | 0 | Not reported |
| H Micro Q3_K_M | 506 | 44 | 352.125000 | 352.12 |
| H 1B Q4_K_M | 506 | 186 | 632.548828 | 632.55 |
| H 350M Q4_K_M | 402 | 150 | 127.327148 | 127.33 |

Do not replace Q2's missing log field with a measured zero. Zero is the source-
derived prediction; absence of a reported buffer is the observation.

## Source path

1. `ggml/src/ggml-cpu/ggml-cpu.cpp` registers the REPACK extra buffer when built
   with CPU REPACK support. `src/llama-model.cpp:899` puts enabled extra CPU
   buffers before the ordinary CPU buffer.
2. `src/llama-model-loader.cpp:1038` chooses the first buffer supporting the
   tensor's intended operation. `src/llama-arch.cpp:586` maps token embeddings
   to GET_ROWS; attention, feed-forward and SSM projection tensors map to matrix
   multiplication. Biases follow ADD routes rather than matrix multiplication.
3. `ggml/src/ggml-cpu/repack.cpp:4600` selects Q4_K packing when AVX2 is present
   and the second dimension is divisible by eight. Its Q2_K branch at 4627
   requires AVX-512 on x86. Q3_K has no matching branch; the inspected Q5_K and
   Q6_K branches require ARM features. These statements are for this pinned
   implementation, not every engine version or architecture.
4. `repack.cpp:4774` restricts supported operators to 2D MUL_MAT or 3D MUL_MAT_ID,
   with compatible activation input. Every selected tensor in these four files
   is a 2D projection matrix matching the reviewed operation mappings.
5. `repack.cpp:4828` leaves get_alloc_size null, so allocation defaults to
   ggml_nbytes. The rearranged representation therefore has the same payload
   size for these selected tensors. `ggml/src/ggml-impl.h:44` specifies 32-byte
   alignment; `ggml/src/ggml-alloc.c:1183` pads each allocation accordingly.
   Every selected payload is already a multiple of 32 bytes.

For the tested AVX2 files:

```
selected tensor bytes = product(dimensions) / 256 * 144
REPACK allocation = sum(align_up(selected tensor bytes, 32))
```

Q4_K uses 144 bytes per 256 weights in the pinned GGUF type definitions.
This is a conditional rule, not a blanket rule to repack all Q4-labelled files.
Tensor operation, dimensions, backend build, CPU features, overrides and tied
weights must be considered by a reusable predictor.

## Why Q3_K_M receives it

The filename describes a mixed quantisation recipe, not a uniform tensor type.
Q3 contains 297 F32, one Q6_K, four Q5_K, 160 Q3_K and 44 Q4_K tensors.
Its eligible Q4_K tensors comprise:

- 38 feed-forward down projections: 342 MiB;
- four attention output projections: 9 MiB;
- two attention value projections: 1.125 MiB.

Total: 352.125 MiB. Q2 instead contains 297 F32, one Q6_K, 48 Q3_K and
160 Q2_K tensors: no eligible AVX2 Q4_K tensors. All four files tie output
weights to their Q6_K token embeddings; that duplicated output use adds no
eligible REPACK tensor on this x86 path.

## Evidence and limits

`inspect_gguf_repack.py` reads GGUF v3 headers, metadata and tensor descriptors,
skipping payloads. It checks known type/block sizes and file bounds. Inventory
counts were cross-checked against existing loader logs. `tensor-inventories.json`
retains each name/type/shape/offset/byte count. `comparison.json` identifies
the source logs, and `source-provenance.json` fingerprints downloaded source.
No model file was edited or loaded into an inference engine.

The native startup logs identify AVX2 and REPACK support, without AVX-512.
The Q3 prediction differs from printed output only at the two-decimal rounding
boundary; all reported comparisons agree within 0.0051 MiB.

REPACK allocation is not the same as extra resident RAM. `src/llama-model.cpp`
maps ordinary weight buffers from file spans while allocating REPACK buffers
separately. Mapping length does not establish which original pages remain
resident. Do not claim the working set will fall by the exact REPACK buffer size
when disabling it, or sum file mappings/private bytes as a RAM total.

Next: turn this inspected rule into a bounded, tested predictor and define an
on/off REPACK comparison to measure its real memory/speed trade-off. Do not
change the application's admission policy from this source audit alone.

## Follow-up source checks

The pinned `common/arg.cpp:2039` defines `--repack` / `--no-repack` and sets
`no_extra_bufts`. `common/common.cpp:1539` passes its inverse to model
`use_extra_bufts`. Thus the experiment must document that this switch disables
extra weight buffer types, not assume it is an isolated kernel toggle on every
backend. The tested CPU build's registered extras must remain part of the audit.

Windows-specific detail: `src/llama-mmap.cpp:536` maps the file with
CreateFileMapping/MapViewOfFile and may request PrefetchVirtualMemory. Its
`unmap_fragment` at 580 is a no-op; the mapping closes on destruction. The loader
calls fragment-unmapping for unused outer ranges, but Windows does not release
those fragments through this implementation. This supports retaining mapped-file
residency as a separate concern; it does not prove all mapped pages remain
resident or that RAM savings equal the REPACK allocation.

The next bounded on/off comparison should use one model (Q3/4K), identical
chat/request definitions, context, CPU/cache settings and fresh-start conditions.
Check that the REPACK log disappears, while measuring working set, private bytes,
available/committed memory, health readiness, prefill and generation. Do not
compare new chat timings directly with the earlier plain-completion cohort.
Only after this rule and trade-off are characterised should the estimator be
implemented and validated against fresh full-app observations.

- [REPACK selection, operations and buffer sizing](https://github.com/AtomicBot-ai/atomic-llama-cpp-turboquant/blob/519f0c594a8e31467d2e2f2cf17054c9e7e11536/ggml/src/ggml-cpu/repack.cpp#L4528).
- [Tensor-to-buffer selection](https://github.com/AtomicBot-ai/atomic-llama-cpp-turboquant/blob/519f0c594a8e31467d2e2f2cf17054c9e7e11536/src/llama-model-loader.cpp#L1038).
- [Allocation padding](https://github.com/AtomicBot-ai/atomic-llama-cpp-turboquant/blob/519f0c594a8e31467d2e2f2cf17054c9e7e11536/ggml/src/ggml-alloc.c#L1183).
- [GGUF quantisation block sizes](https://github.com/AtomicBot-ai/atomic-llama-cpp-turboquant/blob/519f0c594a8e31467d2e2f2cf17054c9e7e11536/gguf-py/gguf/constants.py#L4592).

## Reproduction

Use Python 3 and existing verified model files. The reader inspects descriptors,
not tensor payloads, and does not execute inference. Pass each of Q2, Q3, H1B
and H350M using repeated `--model LABEL=PATH` arguments and a new `--output`
file to `experiments/scripts/8gb-windows-laptop/inspect_gguf_repack.py`.
Compare the resulting JSON with `tensor-inventories.json`. The model hashes
are recorded in the linked source run manifests; this reader does not replace
model acquisition/hash verification. Its AVX2 Q4_K candidate flag still needs
the operator/backend checks described above; it is not an admission estimator.
The CLI is a publication wrapper around the original local descriptor reader.
