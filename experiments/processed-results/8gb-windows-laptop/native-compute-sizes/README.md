# Compute buffer sizes reported by the engine

29 December 2026. The pinned engine works out its compute buffer from a GGUF
header, before it loads any weights. This table saves that value for 36 settings.
No weights were stored or loaded and no text was generated. These are the engine's
own estimates, not measurements.

Sizes in MiB, with batch 128:

| Model | Flash attention | Micro-batch | 2K | 4K | 8K | Fixed part |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| H-Micro | off | 64 | 18.75 | 35.25 | 68.25 | 2.25 |
| H-Micro | off | 128 | 37.50 | 70.50 | 136.50 | 4.5 |
| H-Micro | on | 64 | 9.05 | 9.30 | 9.80 | 8.8 |
| H-Micro | on | 128 | 16.55 | 17.05 | 18.05 | 16.05 |
| H-1B | off | 64 | 8.25 | 14.75 | 27.75 | 1.75 |
| H-1B | off | 128 | 16.50 | 29.50 | 55.50 | 3.5 |
| H-1B | on | 64 | 6.90 | 7.15 | 7.65 | 6.65 |
| H-1B | on | 128 | 12.23 | 12.73 | 13.73 | 11.73 |
| H-350M | off | 64 | 7.38 | 13.88 | 26.88 | 0.875 |
| H-350M | off | 128 | 14.75 | 27.75 | 53.75 | 1.75 |
| H-350M | on | 64 | 3.68 | 3.93 | 4.43 | 3.43 |
| H-350M | on | 128 | 6.57 | 7.07 | 8.07 | 6.07 |

## Pattern

- **Off:** `4 x context x micro-batch x (heads + 1)` bytes plus the fixed part.
- **On:** `2 x context x micro-batch` bytes plus the fixed part.

The fixed part is what is left after the first term. It is the same at all three
contexts. The first rule was known before this table; the second was found from it.
The fixed parts for flash attention on have no formula.

The values for H-Micro at 4K match the engine logs of runs 075-084. H-1B and H-350M with
micro-batch 64 and flash attention on were used later, in runs 121 and 122, and match too.
The other settings with flash attention on have not been used in a run.

## Repeat

Use `experiments/protocols/8gb-windows-laptop/memory-tool-files.json`, the saved
headers and the pinned engine with `capture_compute_sizes.py`. See the
[script notes](../../../scripts/8gb-windows-laptop/README.md#comparison-with-other-memory-estimates).
`compute-sizes.json` lists the values and the engine file hashes.
