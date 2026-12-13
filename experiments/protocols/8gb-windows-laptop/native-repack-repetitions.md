# Q3/4K REPACK paired repetitions

Prepared 13 December 2026, before execution. All six sessions have since completed; their original pre-run definitions remain in each raw provenance folder.
The [pilot](native-repack-comparison.md) verified the manipulation and capture;
020/021 remain separate exploratory observations, excluded from primary pooling.

Use the unchanged REPACK runner at SHA-256
`0654D0AB9321C1916B78206D9947B19D8C210584EF58985E2DD787A50F2A4609`.
Keep the model, runtime, 4K/F16/CPU settings, short/long plain-completion inputs,
normal warmup, 512 MiB floor, sampling and all deadlines from the pilot.
The long deadline is 600 seconds for both modes. No further download or preparation
hash read is needed: the same frozen source-specific preparation remains valid.

The [schedule](native-repack-repetition-schedule.json) predefines adjacent pairs:

| Pair | First | Second |
| --- | --- | --- |
| 1 | 022 off | 023 on |
| 2 | 024 on | 025 off |
| 3 | 026 off | 027 on |

This alternates pair order, starting opposite to the pilot. With three pairs,
off occurs first twice and on once; it is not perfectly counterbalanced.
Do not change the order after seeing the measurements.

Use a separate Windows Restart and at least three minutes settling before every
session, including the second member of a pair. Keep AC, lid open, the same
Windows power mode and optional applications closed. Leave the command terminal
open. Do not clear caches or stop Windows/security services. Cache state is not
verified cold. Save starting RAM, boot-to-start time, sampling gaps and failures.

Review each session for safety and valid capture before continuing. Preserve
failed/blocked/incomplete sessions; do not silently substitute a successful
retry. Pause for investigation on any memory, cleanup, input-identity or allocation
mismatch. New attempts require a separately identified definition, not overwrite.

## Analysis defined before the runs

- Verify source/model/runtime identity, settings, requested flag, matching
  token counts and complete prompt definitions, unchanged KV/recurrent buffers,
  and expected REPACK presence/absence in each pair.
- Primary memory measure: server private bytes immediately after model health
  readiness. Also report after-long private bytes and working set, whole-session
  sampled server peaks, runner footprint, available/committed system memory and
  sampling coverage. Private bytes and working set must not be summed.
- Primary speed measure: engine prefill time for the same long input. Report
  short/long wall time, generation rate and output token counts separately.
  Different generated lengths cannot be treated as identical generated work.
- Report each pair's off-minus-on differences, then their mean and min–max.
  Also show each mode's three values and descriptive mean/min–max. Do not pool
  pilot 020/021 into those statistics or discard discordant pairs.
- Completed requests require nonempty outputs, matching tokenizer/evaluated
  inputs and the existing long decode-coverage gate. Report incomplete pairs
  and denominators explicitly; do not call a reduced set three complete pairs.

Three pairs provide initial repeatability evidence on this device, not proof
for all 8 GB laptops or under browser pressure. Inspect output-length, starting
memory, order, cache and thermal/power variation before attributing differences
to the flag. Do not change the app's estimator, reserve or default REPACK policy
from these repetitions without the remaining full-app/quality validation.

## Completed cohort

All three pairs completed. The [derived comparison](../../processed-results/8gb-windows-laptop/native-repack-repetitions/README.md) verifies 108 original-file hashes, matching inputs/settings and six distinct boots. Pilot 020/021 is excluded. The paired mean reduction in after-load private bytes with REPACK off was 352.960 MiB; long prefill was 20.601 seconds longer. These descriptive results are limited to this device and workload.
