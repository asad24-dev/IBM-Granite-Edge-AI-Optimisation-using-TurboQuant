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

## E6 with one checkpoint

Added 1 January 2027, before any E6 file was run. The app is planned to keep one
checkpoint instead of the engine's default of 32, because
that saved about 370 MiB by turn 11 of the
[E11 test chat](../../processed-results/8gb-windows-laptop/native-chat-reuse/late-title.md)
and cost 38 extra tokens of reading. E6 therefore runs with `--ctx-checkpoints 1`.
Micro-batch 128 with flash attention off stays, as the
[settings check](../../processed-results/8gb-windows-laptop/native-batch-flash/README.md#six-pair-decision-for-e6)
decided.

Nothing above is changed. Memory after loading is the same with both limits. Only the
growth is different: one long message makes the engine save two checkpoints, and now it
keeps one of them.

| File | Private after load | Working set after load | Needed after load | Growth, limit 1 | Growth, limit 32 |
| --- | ---: | ---: | ---: | ---: | ---: |
| H-1B Q4_1 | 242 | 1,046 | 1,145 | 65 | 120 |
| H-1B Q4_0 | 943 | 1,669 | 1,067 | 65 | 120 |
| H-Micro Q3_K_L | 302 | 1,720 | 1,860 | 100 | 174 |
| H-Micro Q4_K_M, repacking off | 302 | 2,011 | 2,151 | 100 | 174 |
| H-Micro Q5_K_M | 302 | 2,327 | 2,466 | 100 | 174 |
| H-Micro Q8_0 | 302 | 3,399 | 3,539 | 100 | 174 |
| H-Micro Q4_K_M, repacking on | 1,722 | 3,431 | 2,151 | 100 | 174 |

Growth is for one message with 3,276 input tokens and an answer of 100. "Needed" is
"Weights plus private" in the table above. All values are in
[`checkpoint-limit-1.csv`](../../processed-results/8gb-windows-laptop/native-memory-forecast/README.md),
except the row without repacking, which the same tool gives with `--no-repack`. The targets
stay the same. Measured growth was 1.2 to 4.2 MiB above the forecast in the 118 earlier
sessions.

The files and their hashes are in [`memory-tool-files.json`](memory-tool-files.json). A
protocol with the run order, the exact request, the answer limit, the time limits and the
steps before each run must be committed before the first run.

### Will it run?

Each answer compares the forecast with the free memory: the available memory that Windows
reports just before the engine starts (`availableBeforeBytes` in the saved runs). It is
about the engine alone, without the app.

| Answer | Rule |
| --- | --- |
| Fits | Free memory is at least the larger of working set and needed, plus growth and margin |
| Does not fit | Free memory is less than needed plus margin |
| Tight | Everything between |

The margin is 562 MiB: 512 for the safety stop and 50 for errors in the forecast of the
engine. Growth here is the most that the forecast allows for any chat: 106 MiB on H-Micro
and 67 on H-1B.

| File | Fits from | Does not fit below |
| --- | ---: | ---: |
| H-1B Q4_1 | 1,775 | 1,707 |
| H-1B Q4_0 | 2,299 | 1,629 |
| H-Micro Q3_K_L | 2,528 | 2,422 |
| H-Micro Q4_K_M, repacking off | 2,819 | 2,713 |
| H-Micro Q5_K_M | 3,135 | 3,029 |
| H-Micro Q8_0 | 4,207 | 4,101 |
| H-Micro Q4_K_M, repacking on | 4,099 | 2,713 |

How a run counts:

- **It finishes** when the model loads, the whole answer arrives and no sample is below
  512 MiB. The runner takes about one sample each second.
- **It is stopped** when a sample is below 512 MiB.
- **Anything else**, such as a time limit, a crash or a lost charger, gives no result.
  Keep the files and repeat the run.
- **Time limit twice:** if the repeat also reaches the time limit, the run counts as not
  finished. A model can be this slow because memory is short. The limit is 900 seconds.
  The longest earlier run with this request took 326, on H-Micro Q3_K_M with only two
  threads for reading.

"Fits" is wrong if the run is stopped or not finished. "Does not fit" is wrong if it
finishes. "Tight" makes no promise, but the result is still reported. For H-Micro Q4_K_M
with repacking on it is a test of its own: with less than 4,043 MiB free (3,431 + 100 +
512) the run can only finish if Windows makes room, for example by dropping the originals
of the copied weights.

**Known weakness:** the margin does not cover other programs that start to use memory. In
18 of 117 earlier sessions, free memory fell by more than 50 MiB more than the engine
explains, and by 516 MiB in run 111. So for every wrong answer, say whether the engine or
the rest of the computer used the memory.

**Tried on old runs:** with the growth that each of these 117 sessions really had, the rule
says "Fits" for all of them. That is right for 116 and wrong for run 111. They started with
2,991 to 3,992 MiB free. No old run tests "Does not fit".

### Frozen for E6

These numbers come from version 2 of the
[estimate](../../../shared/GraniteEdgeAI.ModelHardwareCompatibility.Core/README.md#engine-memory-for-granite-40-hybrid-models-version-2).
Its rules have not changed since commit `912959ab` of 30 December 2026. Do not change the
rules or these numbers until E6 is finished.
