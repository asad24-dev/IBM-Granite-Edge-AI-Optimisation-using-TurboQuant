# Memory estimates compared with saved runs

29 December 2026. How close do existing tools get to the memory the engine uses
at 4K on the 8 GB laptop? No new inference. The measured values are medians of
saved runs with the app's current settings: micro-batch 128, flash attention
off, repacking on.

## RAM after loading (MiB)

| File | Runs | Measured | Our calculator | gguf-parser | Engine `--fit` | llmfit | RAMP | App today |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| H-Micro Q2_K | 5 | 1,328 | 1,328 | 1,569 | 1,342 | 1,670 | 1,703 | 1,717 |
| H-Micro Q3_K_M | 49 | 1,994 | 1,994 | 1,883 | 1,304 | 2,005 | 2,080 | 2,040 |
| H-1B Q4_K_M | 6 | 1,632 | 1,632 | 1,200 | 340 | 1,352 | 1,331 | no estimate |
| H-1B Q5_K_M | 1 | 1,140 | 1,140 | 1,340 | 1,113 | 1,492 | 1,500 | no estimate |
| H-350M Q4_K_M | 1 | 426 | 430 | 441 | 146 | 716 | 555 | no estimate |
| Lowest error | | | 0 | -433 | -1,292 | -280 | -301 | 46 |
| Highest error | | | 4 | 241 | 14 | 352 | 375 | 388 |
| Pairs in the wrong order | | | 0 of 10 | 2 of 10 | 3 of 10 | 2 of 10 | 2 of 10 | 0 of 1 |

Errors are estimate minus measured. A pair is in the wrong order when the tool
says the file that needs less memory needs more.

- **The repacked copy is the main gap.** H-1B Q4_K_M has the largest copy for its
  size, and the four other tools with an estimate are about 280 to 1,290 MiB too
  low on it.
- **`--fit` sees the copy but does not count it.** For H-1B Q4_K_M its log lists
  632 MiB for `CPU_REPACK`, then projects 340 MiB in total.
- **The app is close on Q3 because errors cancel.** It counts the attention cache
  for all 40 layers instead of 4, and has no term for the copy.
- **The app has no estimate for H-1B and H-350M**, because it only knows the number
  of cache heads for the H-Micro files in its catalogue.

## Files not yet run (MiB)

No saved run uses these files. E6 will test them.

| File | Our calculator | gguf-parser | Engine `--fit` | llmfit | RAMP | App today |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| H-Micro Q3_K_L | 1,720 | 1,961 | 1,734 | 2,309 | 2,174 | no estimate |
| H-Micro Q4_K_M | 3,431 | 2,252 | 605 | 2,309 | 2,523 | 2,420 |
| H-Micro Q5_K_M | 2,327 | 2,568 | 2,341 | 2,614 | 2,902 | 2,745 |
| H-Micro Q8_0 | 3,399 | 3,688 | 3,413 | 3,740 | 4,188 | 3,850 |
| H-1B Q4_0 | 1,669 | 1,169 | 240 | 1,352 | 1,294 | no estimate |
| H-1B Q4_1 | 1,046 | 1,246 | 1,019 | 1,352 | 1,387 | no estimate |

H-1B Q4_0 and Q4_1 are new here. The calculator expects a 701 MiB copy for Q4_0
and none for Q4_1. The H-Micro values repeat the
[earlier predictions](../../../protocols/8gb-windows-laptop/memory-predictions.md).

## Compute buffer from the engine

`--fit` also sets up the compute buffer without loading weights. Its H-Micro
sizes are the same as in the measured runs.

| Micro-batch / flash attention | H-Micro | H-1B | H-350M |
| --- | ---: | ---: | ---: |
| 128 off | 70.50 | 29.50 | 27.75 |
| 64 on | 9.30 | 7.15 | 3.93 |

The 64-on sizes for H-1B and H-350M have not been checked in a run.

## Limits

- Our calculator was fitted on these runs, so its small error here is expected.
  The fair comparison is on the files not yet run.
- The tools answer different questions. `--fit` mainly places layers on a GPU,
  llmfit and RAMP choose between models, and the app adds safety margins later.
- "Measured" includes the original pages of repacked weights. If Windows can drop
  them, less memory has to stay. The next E9 test covers this.
- gguf-parser is shown with `--no-mmap` and without its fixed 150 MiB allowance.
  With file mapping it leaves the weights out. That figure is compared with
  private memory in `comparison.csv`.
- The app column leaves out its 512 MiB for the app window, because these runs
  used the engine alone. llmfit has no value for Q3_K_L or Q4_1, so its default is
  used. RAMP also accepts measured sizes from the user.
- Two of the five measured files have one run each.

## Files and versions

`comparison.csv` has all values, `summary.json` the errors and source versions
and `tool-estimates.json` the output of gguf-parser (commit `a424f9a956c7`) and
the pinned engine. The model files are listed in
[`memory-tool-files.json`](../../../protocols/8gb-windows-laptop/memory-tool-files.json).
