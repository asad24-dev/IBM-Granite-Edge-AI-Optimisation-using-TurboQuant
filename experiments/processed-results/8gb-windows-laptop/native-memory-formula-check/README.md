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

- The rules were worked out while looking at these runs. This is a check on past
  data, not a test on new data. That test will be the larger H-Micro files not run
  yet (E6, see the [experiment labels](../../../protocols/8gb-windows-laptop/memory-predictions.md#experiment-labels)).
- The 43.4 MiB was fitted to H-Micro and H-1B runs up to 027. The compute base
  was read from the logs, and the 56 MiB in the working set was chosen from
  runs 002-074. The "other sessions" row is therefore the only partly separate one.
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
out of this historical comparison.
