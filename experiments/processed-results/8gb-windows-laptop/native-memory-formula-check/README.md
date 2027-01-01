# Memory formulas compared with saved runs

29 December 2026. Offline comparison of `predict_gguf_memory.py` with the saved
logs, summaries and samples of runs 002-084. No new inference. Run 001 is left
out because its log has no buffer sizes.

Differences are calculated minus measured, in MiB.

| Quantity | Sessions | Lowest | Median | Highest |
| --- | ---: | ---: | ---: | ---: |
| Private after load, sessions used in the fit | 30 | -0.98 | 0.01 | 1.38 |
| Private after load, other sessions | 57 | -1.62 | -0.46 | 3.44 |
| Working set after load | 87 | -0.78 | -0.27 | 4.10 |
| Peak private growth after load | 80 | -4.10 | -0.69 | 2.69 |

Every calculated engine buffer was within 0.005 MiB of its log line, which prints
two decimals. This excludes the compute buffer of the five flash attention
sessions, which is taken from the log. The checkpoint save rule gave the same positions as the log in all
80 sessions that record them.

The first version covered runs 002-074. Its checkpoint rule was wrong when the
batch and micro-batch differ: it gave 3,212 for run 077, where the engine saved
at 3,208. All earlier runs used 128 for both, so their results did not change.

## Runs 085-122, made after the rules were written

1 January 2027. The table above helped to make the rules. These 38 sessions ran on
31 December 2026, after the last change to the rules on 30 December. No rule or fitted
amount was changed for them. The script was extended to read two new kinds of session.
They are kept apart, in `runs-085-122`.

| Quantity | Sessions | Lowest | Median | Highest |
| --- | ---: | ---: | ---: | ---: |
| Private after load | 38 | -1.01 | 0.12 | 2.79 |
| Working set after load | 30 | -0.55 | -0.26 | 4.91 |
| Peak private growth after load | 38 | -9.60 | -1.23 | -0.77 |

The checkpoint save rule gave the logged positions in all 38.

- **New here:** up to 8 checkpoints in one chat, and micro-batch 64 with flash attention
  on for H-1B and H-350M. The largest errors after loading are both from H-350M (run 122).
- **The -9.60 is run 111.** The safety stop ended it during an answer, so its log lacks
  the last line that this check needs. The other 37 are between -3.18 and -0.77.
- **`--no-mmap`** (8 sessions) puts every weight in private memory once. This script
  learned that setting after the runs, but the totals of 1,782 and 1,098 MiB are the ones
  [predicted before them](../../../protocols/8gb-windows-laptop/memory-predictions.md#original-weight-pages-after-repacking-e9).
  The working set has no rule for this setting, so it is left out.
- **Flash attention** is on in five sessions (116, 117 and 120-122). This check takes their
  compute size from the log. The [forecast saved before the runs](../native-memory-forecast/README.md)
  has the same sizes: 9.30, 7.15 and 3.93 MiB. The 9.30 was already known from run 078.
- **Same three model files** as before, on the same laptop. Files that have not been
  measured are still the real test (E6).

## Rules checked

- Private memory after loading is the repacked copy, attention cache, recurrent
  state, compute buffer, output buffer, scheduler records and a fixed 43.4 MiB.
- Growth is the checkpoints kept times the recurrent state size, plus a work
  buffer of `2 x heads x micro-batch x tokens`, with tokens rounded up to 256.
- A checkpoint is saved when it is more than 256 tokens after the last one kept.
  Candidates are the start of the last user message, and 4 and `4 + micro-batch`
  tokens before the end of the input, but at most one batch before it.
- With repacking on, the engine maps the file only up to the last tensor it still
  reads there. This explains the 853.47 MiB logged for H-1B Q4_K_M instead of
  856.00 MiB.

## Limits

- The rules were worked out while looking at runs 002-084, so the first table is a check
  on past data. The second has new runs, but of the same files. The test on new files
  will be E6: larger H-Micro files and H-1B Q4_0 and Q4_1, not run yet (see the
  [experiment labels](../../../protocols/8gb-windows-laptop/memory-predictions.md#experiment-labels)).
- The 43.4 MiB was fitted to H-Micro and H-1B runs up to 027. The compute base
  was read from the logs, and the 56 MiB in the working set was chosen from
  runs 002-074. In the first table, the "other sessions" row is therefore the only
  partly separate one.
- Growth uses the number of checkpoints in each log. The replay uses the token
  counts and invalidations in the log. Neither forecasts a new chat.
- The compute rule covers flash attention off. For the five sessions with it on
  (076, 078, 079, 082 and 083) the compute size comes from the log.
- All sessions ran on one laptop. Micro-batches other than 64 and 128 are untested.

## Files

`sessions.csv` has one row per session, `summary.json` the table above and
`provenance.json` the input hashes. To repeat, pass
`experiments/protocols/8gb-windows-laptop/memory-check-facts.json` and a new
output directory to `check_memory_formulas.py` with `--through-run 84`.
The cutoff includes run 001 in the skipped list and keeps later experiments
out of this historical comparison. Use `--from-run 85 --through-run 122` for the
second table. Its `sessions.csv` has one more column, `mmap`.
