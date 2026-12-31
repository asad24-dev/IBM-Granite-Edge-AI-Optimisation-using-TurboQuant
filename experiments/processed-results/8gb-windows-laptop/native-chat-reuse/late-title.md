# E11: a title request after turn four

31 December 2026. The [protocol](../../../protocols/8gb-windows-laptop/native-chat-late-title.md) paired one checkpoint with the engine default of 32 on six separate boots. The Q3_K_M CPU server used 4,096 tokens, F16, REPACK on and cache RAM 0. The same questions produced identical replies through turn 11 in all sessions and through turn 13 in the five completions.

## Measured results

All memory values are MiB. Private bytes and working set refer to the server after turn 11. Minimum available RAM is the lowest system sample across the whole session. Time is the sum of engine prompt processing for the title and turn five, excluding generation.

| Run | Limit | Outcome | Private | Working set | Available | Minimum available | Title + turn 5 (s) |
| --- | ---: | --- | ---: | ---: | ---: | ---: | ---: |
| [109](../../../raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-CHAT-CP1-LATE-R1-109/README.md) | 1 | Completed turn 13 | 736.79 | 2077.63 | 1865.16 | 1554.17 | 70.50 |
| [110](../../../raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-CHAT-CP32-LATE-R1-110/README.md) | 32 | Completed turn 13 | 1106.55 | 2446.64 | 1644.86 | 1400.79 | 68.08 |
| [111](../../../raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-CHAT-CP32-LATE-R2-111/README.md) | 32 | Stopped during turn 12 | 1106.48 | 2446.50 | 802.88 | 455.35 | 66.16 |
| [112](../../../raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-CHAT-CP1-LATE-R2-112/README.md) | 1 | Completed turn 13 | 736.62 | 2077.65 | 1861.25 | 1602.79 | 65.83 |
| [113](../../../raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-CHAT-CP1-LATE-R3-113/README.md) | 1 | Completed turn 13 | 736.93 | 2077.70 | 1864.79 | 1564.16 | 65.63 |
| [114](../../../raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-CHAT-CP32-LATE-R3-114/README.md) | 32 | Completed turn 13 | 1107.02 | 2446.87 | 1638.36 | 1516.46 | 64.97 |

## Checkpoint cost and rereading

At turn 11 the engine held six checkpoints with the default limit and one with the lower limit. The five extra copies account for 368.97 MiB at the reported 73.794 MiB each. The measured private-memory differences were 369.76, 369.86 and 370.09 MiB. At turn 13 the two completed pairs held eight versus one, a calculated difference of 516.56 MiB. The measured differences were 517.54 and 517.99 MiB.

With one checkpoint the title reread all 286 input tokens. With the default it restored the 38-token checkpoint and processed 248. The engine discarded the later checkpoint in both cases. Turn five restored the 38-token position and processed 686 of 724 tokens in every run. The default saved 38 tokens on the title and no tokens on turn five. The combined prompt time varied by pair.

The one-checkpoint setting completed all three sessions. The default completed two. At turn 11, runs 110 and 111 had virtually identical server private memory and working sets, but available RAM differed by 842 MiB. During turn 12 in 111, available RAM fell from 760 to 455 MiB in about 12 seconds while server private memory stayed near 1,180 MiB. The sampler cannot assign this drop to another process. Retain the stop as a system-level outcome. These observations apply to this laptop and workload.

## Calculator check

The [C# forecaster](../../../../shared/GraniteEdgeAI.ModelHardwareCompatibility.Core/Routes/Gguf/Hybrid/HybridChatForecaster.cs) was run offline against the recorded request sequence. Use the H-Micro shape, 506 blocks, 1,551,895,552 weight bytes and 369,229,824 copied bytes. Use the pinned AVX2 CPU settings, 4,096 tokens, micro-batch 128, F16, flash attention off and a second copy. The calculator estimates 653.80 MiB private and 1,993.92 MiB resident after loading. The six measured values ranged from 654.05 to 654.74 MiB private and 1,994.00 to 1,994.34 MiB resident.

For each request, use the formatted input length and the engine's n_before_user and generation token counts. Use zero shared tokens for the first request, 41 for the title and turn five as shown in the checkpoint checks, and the previous held length for other turns. Held length is input plus answer length minus one. For 111, include the interrupted turn with the last logged count of 388 decoded tokens. Compare reads only for completed requests. All completed request read counts and all checkpoint positions matched the engine logs.

| Run | Calculated growth (MiB) | Sampled growth (MiB) | Measured minus calculated (MiB) |
| --- | ---: | ---: | ---: |
| 109 | 79.79 | 82.65 | 2.86 |
| 110 | 596.34 | 600.21 | 3.87 |
| 111 | 522.55 | 526.15 | 3.60 |
| 112 | 79.79 | 82.77 | 2.97 |
| 113 | 79.79 | 82.66 | 2.87 |
| 114 | 596.34 | 600.31 | 3.96 |

Growth is the highest sampled server private bytes minus the post-load reading. The C# calculation follows each batch and includes checkpoint copies and attention working space. The separate Python log check estimates working space from log entries. It can give different growth figures. The C# replay uses known chat lengths, so this comparison tests the memory rules for these requests. A launch decision needs a bound for unknown future turns, current system headroom, the app's own memory and a safety reserve. Run 111 illustrates why the server estimate alone cannot predict whether a chat will finish.
