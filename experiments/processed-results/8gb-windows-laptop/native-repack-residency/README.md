# E9 part C. Which weight pages return after clearing the working set?

31 December 2026 · [Protocol](../../../protocols/8gb-windows-laptop/native-repack-residency.md) ·
[Predictions](../../../protocols/8gb-windows-laptop/memory-predictions.md) ·
[Session data](sessions.csv) · [Manifests](../../../manifests/8gb-windows-laptop/README.md) ·
[Raw evidence](../../../raw-results/8gb-windows-laptop/README.md)

The 8 GB Windows laptop completed 24 sessions across eight boots. Each model
had one pilot and three repeat blocks. The tables use the three repeats per
condition. Each block used a fresh server for each condition, with order ABC,
BCA and CAB across the repeats. The same 57-token chat ran twice in each
session. Every response finished normally and the two answers within each
session matched. The server reported zero reused prompt tokens throughout.

A uses mapped weights with repacking. B uses mapped weights without repacking.
C uses repacking with `--no-mmap`. All used the pinned CPU server, 4K context,
eight threads, F16 cache and batch 128 with Flash Attention off.

## Resident memory

The runner asked Windows to trim the server working set after the first chat.
The remaining working set was at most 0.44 MiB. The table reports means in MiB.
Private after load measures committed bytes. Non-private resident memory is the
working set minus its private portion. It includes shared program pages and
serves as a proxy for mapped weights. Returned means the change in this proxy
from immediately after the trim to the end of chat two.

| Model | Setting | Private after load | Non-private after chat two | Returned | Total working set after chat two |
| --- | --- | ---: | ---: | ---: | ---: |
| H-Micro Q3_K_M | A | 654.31 | 1,131.79 | 1,131.68 | 1,662.95 |
| H-Micro Q3_K_M | B | 301.32 | 1,483.74 | 1,483.68 | 1,662.79 |
| H-Micro Q3_K_M | C | 1,781.50 | 3.78 | 3.69 | 1,662.80 |
| H-1B Q4_K_M | A | 874.63 | 227.80 | 227.75 | 999.32 |
| H-1B Q4_K_M | B | 240.51 | 859.74 | 859.69 | 998.69 |
| H-1B Q4_K_M | C | 1,096.66 | 3.93 | 3.87 | 998.71 |

Repacking reduced returned non-private memory by **352.00 MiB** for Q3 and
**631.94 MiB** for H-1B. The predicted differences were about 352 and 633 MiB.
The measured values support the hypothesis that the engine can use the
rearranged weights without touching their original pages again on this workload.
The nearly equal total working sets show why the calculator needs separate
private and mapped memory terms. C put almost all the weights in private memory.
Its private allocation after loading was within 1.4 MiB of the forecasts of
1,782 and 1,098 MiB respectively.

## System memory and timing

For each run, subtract available memory before server start from available
memory after chat two. The difference between A and B in this change was
−48, −65 and +34 MiB for Q3 and +232, −208 and +88 MiB for H-1B. Positive
values favour A. The changes varied in direction. The lowest sampled system
availability was 1,267.89 MiB in pilot 085. The largest sampling gap was 1.77 s.

| Model | Setting | Prompt time 1 (ms) | Prompt time 2 (ms) | Answer rate 1 (tokens/s) | Answer rate 2 (tokens/s) |
| --- | --- | ---: | ---: | ---: | ---: |
| Q3 | A | 1,956 | 3,913 | 11.74 | 9.23 |
| Q3 | B | 2,066 | 4,174 | 12.58 | 8.87 |
| Q3 | C | 1,985 | 4,268 | 10.84 | 8.62 |
| H-1B | A | 655 | 708 | 19.37 | 19.63 |
| H-1B | B | 804 | 918 | 20.54 | 17.22 |
| H-1B | C | 643 | 730 | 19.46 | 19.14 |

The second Q3 prompt took about twice as long as the first. The trim was
forced and the file cache was uncontrolled. Browser pressure and actual disk
traffic require separate measurements. The process I/O counter
`readTransferBytes` includes process reads and cannot quantify mapped page
reads. Page faults can be resolved in RAM.

## Evidence

Each run preserves the planned manifest, runner, helper, protocol, captured
arguments, power record, block record and ten session files. The original
hash list covers these 17 inputs before path substitution. The archive
checksum list covers 18 files including the original hash list. The CSV
uses bytes for checkpoint fields and MiB for derived memory values.
