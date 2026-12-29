# Memory predictions for E4/E10, E9 and E6

Recorded 29 December 2026. These are calculations, not measurements. All use the
pinned AtomicBot engine, 4K context, F16 cache, one slot and 8 threads. Values
are MiB.

## Experiment labels

| Label | Experiment |
| --- | --- |
| E4/E10 | Batch size, flash attention and thread count |
| E9 | Weight repacking on and off |
| E6 | Larger H-Micro files on the 8 GB laptop, and H-1B Q4_0 and Q4_1 ([estimates](../../processed-results/8gb-windows-laptop/native-tool-comparison/README.md)) |

These are the labels of the 8 GB experiments. They are not the evidence numbers
in `docs/testing/application-verification`.

## Files and rules

`memory-prediction-candidates.json` fixes the model files. The H-Micro files come
from the October 2025 revision, which has the same Q2 and Q3 hashes as the files
already tested. `memory-predictions.json` is the output of
`predict_gguf_memory.py`, which reads only the GGUF headers.

The E9 page test and the E6 files had not been run when this was recorded. Do not
edit the values after a run. Record misses next to the result.

## Batch size and flash attention (E4/E10)

Calculated on 28 December for H-Micro with a 3,276-token input. "Off" is the
compute buffer plus the attention work buffer that appears while reading.

| Micro-batch | Off | On |
| ---: | ---: | ---: |
| 64 | 35 + 13 = 48 | about 3 |
| 128 (current) | 70.5 + 26 = 96.5 | about 6 |
| 256 | 141 + 52 = 193 | about 12 |
| 512 | 282 + 104 = 386 | about 24 |

This assumes that the small base grows with the micro-batch, which has only been
seen at 128, and that flash attention removes most of the work buffer.

## Original weight pages after repacking (E9)

After loading, clear the engine working set and send another chat. If the engine
no longer reads the original pages of repacked weights, this much file memory
should return, plus about 4 MiB of program files:

| Repacking | H-Micro Q3_K_M | H-1B Q4_K_M |
| --- | ---: | ---: |
| On | 1,128 | 224 |
| Off | 1,480 | 856 |

The prediction is wrong if both settings bring back the same amount. With
repacking on and `--no-mmap`, almost no file memory should return and private
memory after loading should be about 1,782 for H-Micro Q3 and 1,098 for H-1B Q4.

A small pilot on the 16 GB development laptop with H-350M returned 86 MiB with
repacking on and 213 MiB with it off. It is not evidence for the 8 GB laptop.

## Files not yet run (E6)

"Weights plus private" leaves out the original pages of repacked weights.

| File | Private after load | Working set after load | Weights plus private |
| --- | ---: | ---: | ---: |
| H-Micro Q3_K_L | 302 | 1,720 | 1,860 |
| H-Micro Q4_K_M, repacking off | 302 | 2,011 | 2,151 |
| H-Micro Q5_K_M | 302 | 2,327 | 2,466 |
| H-Micro Q8_0 | 302 | 3,399 | 3,539 |
| H-Micro Q4_K_M, repacking on | 1,722 | 3,431 | 2,151 |

Targets: private memory within 25 MiB, working set within 50 MiB and chat growth
within 25 MiB.
