# E4/E10 settings confirmation before E6

## Part A — Q3 at 4K

Repeat the comparison in runs 079–084 with the exact 3,276-token chat request
from 037. Keep logical batch 128, eight threads for both phases, F16, one
slot, REPACK on, cache RAM 0, seed 42 and the 128-token generation cap.
Compare the baseline (microbatch 128, Flash Attention off) with the candidate
(microbatch 64, Flash Attention on). Use the original runner's safety and
timing rules. Each pair uses one Windows restart, 180 seconds of settling,
AC power, a fresh server per request and 60 seconds between servers.

| Block | First | Second |
| --- | --- | --- |
| ConfirmR1 | 115 baseline | 116 candidate |
| ConfirmR2 | 117 candidate | 118 baseline |
| ConfirmR3 | 119 baseline | 120 candidate |

Use all six pairs (079–084 and 115–120), excluding pilots. For each pair compute the percentage
change in generation speed as 100 × (candidate tokens/s / baseline tokens/s
− 1). Use the median of the six paired changes. Switch to the candidate
if the median is at least −10%. Otherwise keep the baseline. Report the
first and second positions separately, including the two order groups.
Report answer lengths, prompt and generation rates, elapsed times, memory
and the effective settings. These two settings change together.

## Part B — small-model buffer sizes

On separate restarts use the candidate at 4K for H-1B Q4_K_M (121) and
H-350M Q4_K_M (122). Use the same single user-only chat as in 018 and 019.
Record the reported compute buffer and the server's private bytes and
working set after loading, before the request. Check the effective settings
in the engine log. Compare the measured values with the frozen [30 December forecast](https://github.com/asad24-dev/IBM-Granite-Edge-AI-Optimisation-using-TurboQuant/blob/373f15902a620accba5cefa8b68a078409eadd74/experiments/processed-results/8gb-windows-laptop/native-memory-forecast/ubatch-64-flash-on.csv).
Report measured minus forecast in MiB for each quantity. Keep the forecast
unchanged after collection.

| Run | Model | Private after loading (MiB) | Compute buffer (MiB) |
| --- | --- | ---: | ---: |
| 121 | H-1B Q4_K_M | 852.45 | 7.15 |
| 122 | H-350M Q4_K_M | 277.44 | 3.93 |

The CSV SHA-256 is `82E8ED50CAD58DE9A0BB48B2EBBFE4A600659CE711AC1B0B91C8D4EE3258B9CD`.

For each run, force-add both engine logs with `git add -f` and verify the
staged bytes against the published SHA256SUMS.txt, including empty stdout.

Keep the charger connected and other applications closed. Enforce the
512 MiB available-memory stop and retain any incomplete attempt. Stop on
warnings or failures for review. Freeze the selected settings and record
predictions before E6. Preserve the previous predictions.
