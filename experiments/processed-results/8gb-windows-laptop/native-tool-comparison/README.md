# Memory estimates compared with saved runs

29 December 2026. How close do existing tools get to the memory the engine uses
at 4K on the 8 GB laptop? No new inference. The measured values are medians of
saved runs with the app's current settings: micro-batch 128, flash attention
off, repacking on. Results for six new files were added on 2 January 2027.

## RAM after loading (MiB)

Our calculator was fitted on these runs, so its small error is expected. The fair
comparison is on the [files run later](#results-on-the-new-files-mib) in E6.

| File | Runs | Measured | Our calculator | gguf-parser | Engine `--fit` | llmfit | RAMP | App today |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| H-Micro Q2_K | 5 | 1,328 | 1,328 | 1,569 | 1,342 | 1,958 | 1,703 | 1,717 |
| H-Micro Q3_K_M | 49 | 1,994 | 1,994 | 1,883 | 1,304 | 2,293 | 2,080 | 2,040 |
| H-1B Q4_K_M | 6 | 1,632 | 1,632 | 1,200 | 340 | 1,640 | 1,331 | no estimate |
| H-1B Q5_K_M | 1 | 1,140 | 1,140 | 1,340 | 1,113 | 1,780 | 1,500 | no estimate |
| H-350M Q4_K_M | 1 | 426 | 430 | 441 | 146 | 828 | 555 | no estimate |
| Lowest error | | | 0 | -432 | -1,292 | 8 | -301 | 46 |
| Highest error | | | 4 | 241 | 14 | 640 | 375 | 388 |
| Pairs in the wrong order | | | 0 of 10 | 2 of 10 | 3 of 10 | 2 of 10 | 2 of 10 | 0 of 1 |

Errors are estimate minus measured. A pair is in the wrong order when the tool
says the file that needs less memory needs more.

- **The large underestimates come from the repacked copy.** None of the other
  methods counts it. H-1B Q4_K_M has the largest copy for its size, and there
  gguf-parser, `--fit` and RAMP are about 300 to 1,290 MiB too low.
- **`--fit` leaves out the copy and the original pages of the same weights.** Its log
  lists the copy (`CPU_REPACK`, 632 MiB for H-1B Q4_K_M), but not in the total.
  Adding twice the copy brings `--fit` within 28 MiB on all five files.
- **llmfit and the app count too much cache.** Both count all 40 layers (32 for
  H-350M), but only 4 use the attention cache. llmfit has no layer details for
  Granite. This hides the missing copy, so llmfit is close on H-1B Q4_K_M and the
  app on Q3.
- **Without a copy, gguf-parser, llmfit and RAMP are 200 to 640 MiB too high**
  (Q2_K and Q5_K_M).
- **The app has no estimate for H-1B and H-350M**, because it only knows the number
  of cache heads for the H-Micro files in its catalogue.

## Estimates saved before E6 (MiB)

Saved on 29 December, before any of these files had been run on the 8 GB laptop.
They have not been changed since.

| File | Our calculator | gguf-parser | Engine `--fit` | llmfit | RAMP | App today |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| H-Micro Q3_K_L | 1,720 | 1,961 | 1,734 | 2,597 | 2,174 | no estimate |
| H-Micro Q4_K_M | 3,431 | 2,252 | 605 | 2,597 | 2,523 | 2,420 |
| H-Micro Q5_K_M | 2,327 | 2,568 | 2,341 | 2,902 | 2,902 | 2,745 |
| H-Micro Q8_0 | 3,399 | 3,688 | 3,413 | 4,028 | 4,188 | 3,849 |
| H-1B Q4_0 | 1,669 | 1,169 | 240 | 1,640 | 1,294 | no estimate |
| H-1B Q4_1 | 1,046 | 1,246 | 1,019 | 1,640 | 1,387 | no estimate |

H-1B Q4_0 and Q4_1 are new here. The calculator expects a 701 MiB copy for Q4_0
and none for Q4_1. Our H-Micro values repeat the
[earlier predictions](../../../protocols/8gb-windows-laptop/memory-predictions.md).

## Results on the new files (MiB)

[E6](../native-e6-forecast/README.md) ran each file once on 1 January 2027, with
repacking on. The table shows RAM after loading. Each error is the saved estimate minus
the measured value.

| Run | File | Measured | Our calculator | gguf-parser | Engine `--fit` | llmfit | RAMP | App today |
| ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 123 | H-1B Q4_1 | 1,046 | 0 | 200 | -27 | 594 | 341 | no estimate |
| 124 | H-1B Q4_0 | 1,669 | 0 | -501 | -1,429 | -29 | -376 | no estimate |
| 125 | H-Micro Q3_K_L | 1,720 | 0 | 241 | 14 | 877 | 454 | no estimate |
| 127 | H-Micro Q5_K_M | 2,327 | -1 | 241 | 14 | 575 | 575 | 418 |
| 128 | H-Micro Q8_0 | 3,399 | 0 | 289 | 14 | 629 | 790 | 451 |
| 129 | H-Micro Q4_K_M | 3,431 | 0 | -1,179 | -2,826 | -834 | -908 | -1,011 |
| | Pairs in the wrong order | | 0 of 15 | 3 of 15 | 5 of 15 | 2 of 15 | 3 of 15 | 2 of 3 |

- **The pattern from the earlier files holds.** The other methods do not count the
  repacked copy, so all of them are too low on the two files that have one, H-1B Q4_0
  and H-Micro Q4_K_M.
- **Without a copy, `--fit` is within 28 MiB.** The others are 200 to 877 MiB too high.
- **Our calculator was made for these models and this engine.** The files are new, but
  the model family, the engine and the laptop are the same. It says nothing about other
  models.
- E6 kept one checkpoint instead of 32. That changes chat growth, not the memory after
  loading.

Run 126 is left out because it turned repacking off, and the saved estimates have it on.

## Compute buffer from the engine

`--fit` also sets up the compute buffer without loading weights. Its H-Micro
sizes are the same as in the measured runs (64 on was measured with Q3_K_M only).

| Micro-batch / flash attention | H-Micro | H-1B | H-350M |
| --- | ---: | ---: | ---: |
| 128 off | 70.50 | 29.50 | 27.75 |
| 64 on | 9.30 | 7.15 | 3.93 |

The 64-on sizes for H-1B and H-350M have not been checked in a run.

## Limits

- The tools answer different questions. `--fit` mainly places layers on a GPU,
  llmfit and RAMP choose between models, and the app adds safety margins later.
- "Measured" includes the original pages of repacked weights. If Windows can drop
  them, less memory has to stay. The next E9 test covers this.
- gguf-parser is shown with `--no-mmap` and without its fixed 150 MiB allowance.
  With file mapping it leaves the weights out. That figure is compared with
  private memory in `comparison.csv`.
- The app column leaves out its 512 MiB for the app window, because these runs
  used the engine alone. llmfit (512 MiB) and RAMP (20% plus 300 MiB) keep their
  allowances, which are part of their engine estimate.
- The llmfit, RAMP and app values repeat their formulas in Python. The programs
  were not run. llmfit has no value for Q3_K_L or Q4_1, so its default is used.
  RAMP also accepts measured sizes from the user.
- Two of the first five files and all six new ones have one run each.

## Files and versions

`comparison.csv` has all values as saved before E6, `summary.json` the errors and
source versions, `e6-results.csv` the E6 values next to the same estimates, and
`tool-estimates.json` the output of gguf-parser (commit `a424f9a956c7`) and
the pinned engine. The model files are listed in
[`memory-tool-files.json`](../../../protocols/8gb-windows-laptop/memory-tool-files.json).
