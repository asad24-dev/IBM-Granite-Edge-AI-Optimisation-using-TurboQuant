# E6 memory forecasts on new model files

1 January 2027. [Protocol](../../protocols/8gb-windows-laptop/native-e6-forecast.md) · [Frozen rule](../../protocols/8gb-windows-laptop/memory-predictions.md#e6-with-one-checkpoint)

Each run used a separate Windows boot and the 3,276-token request from 037. Runs 123–127 were predicted to fit and finished. Run 128 finished despite a Does not fit prediction. Runs 125 and 128 reached the 128-token cap. The other five ended naturally. Run 129 was classified as Tight and finished. Five of the six definite predictions were correct. Tight is reported separately.

| Run | Model | Start available | Minimum available | Private after load | Working set after load | Peak private growth | Output tokens |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| [123](../../../raw-results/8gb-windows-laptop/NATIVE-8GB-E6-H1B-Q4_1-4K-ON-123/README.md) | H-1B Q4_1 | 3585.65 | 2482.77 | 240.64 | 1046.36 | 67.91 | 79 |
| [124](../../../raw-results/8gb-windows-laptop/NATIVE-8GB-E6-H1B-Q4_0-4K-ON-124/README.md) | H-1B Q4_0 | 3618.47 | 1915.86 | 942.93 | 1669.29 | 67.97 | 99 |
| [125](../../../raw-results/8gb-windows-laptop/NATIVE-8GB-E6-MICRO-Q3_K_L-4K-ON-125/README.md) | H-Micro Q3_K_L | 3718.45 | 1898.49 | 301.58 | 1720.30 | 101.88 | 128 |
| [126](../../../raw-results/8gb-windows-laptop/NATIVE-8GB-E6-MICRO-Q4_K_M-4K-OFF-126/README.md) | H-Micro Q4_K_M, repacking off | 3640.25 | 1627.29 | 302.20 | 2011.32 | 102.40 | 94 |
| [127](../../../raw-results/8gb-windows-laptop/NATIVE-8GB-E6-MICRO-Q5_K_M-4K-ON-127/README.md) | H-Micro Q5_K_M | 3691.48 | 1532.80 | 303.03 | 2327.13 | 101.82 | 117 |
| [128](../../../raw-results/8gb-windows-laptop/NATIVE-8GB-E6-MICRO-Q8_0-4K-ON-128/README.md) | H-Micro Q8_0 | 3767.62 | 538.66 | 304.60 | 3398.80 | 102.39 | 128 |
| [129](../../../raw-results/8gb-windows-laptop/NATIVE-8GB-E6-MICRO-Q4_K_M-4K-ON-129/README.md) | H-Micro Q4_K_M, repacking on | 3630.01 | 645.71 | 1725.11 | 3431.44 | 102.43 | 119 |

Memory values are in MiB. Growth is the maximum sampled private bytes minus the post-load value. The differences below are measured minus frozen forecast. The growth forecast assumes 100 output tokens.

| Run | Private difference | Working set difference | Growth difference |
| --- | ---: | ---: | ---: |
| 123 | -1.36 | +0.36 | +2.91 |
| 124 | -0.07 | +0.29 | +2.97 |
| 125 | -0.42 | +0.30 | +1.88 |
| 126 | +0.20 | +0.32 | +2.40 |
| 127 | +1.03 | +0.13 | +1.82 |
| 128 | +2.60 | -0.20 | +2.39 |
| 129 | +3.11 | +0.44 | +2.43 |

All seven private-memory differences were within 25 MiB, working-set differences within 50 MiB and growth differences within 25 MiB. The test covers the native CPU server on one laptop. The largest absolute differences were 3.11 MiB for private memory, 0.44 MiB for working set and 2.97 MiB for growth.

Run `python experiments/scripts/8gb-windows-laptop/verify_e6_forecast.py` from the repository root to check the archive and reproduce the memory differences.

## Run 128 and the fit decision

The starting sample was 3,767.62 MiB, below the 4,101 MiB cutoff for Does not fit. The 224 samples reached a minimum of 538.66 MiB during generation. The largest sampling gap was 1.10 s. The complete stream ended at the output cap. Under the frozen rule this is a wrong prediction.

The maximum sampled server working set was 3,544.17 MiB. Available system memory fell by 3,228.96 MiB from the starting sample to the minimum. At that minimum the server working set was 3,532.88 MiB, 303.92 MiB larger than the fall in available memory. The system cache counter fell from 3,069.14 to 571.37 MiB over the same interval. The counters overlap and cannot identify which pages moved or which other processes contributed. The measured engine allocations were close to the forecasts. The starting memory alone did not predict the system-wide change.

Q8_0 is the largest file to finish this workload so far. The minimum was only 26.66 MiB above the stop. A single completion with this margin leaves repeatability and browser use open.

## H-Micro Q4_K_M with and without repacking

Runs 126 and 129 used the same file, request and runtime. The only command-line change was the repacking flag. Starting available memory differed by 10.24 MiB. Each condition ran once on a separate boot.

| Measure | 126 off | 129 on |
| --- | ---: | ---: |
| Private memory after loading (MiB) | 302.20 | 1,725.11 |
| Working set after loading (MiB) | 2,011.32 | 3,431.44 |
| Minimum available RAM (MiB) | 1,627.29 | 645.71 |
| Prompt tokens/s | 18.64 | 28.68 |
| Answer tokens/s | 7.24 | 8.62 |
| Answer tokens | 94 | 119 |
| Request duration (s) | 188.81 | 128.08 |

The engine reported a 1,420.03 MiB repacking buffer. The increase in post-load working set was 1,420.12 MiB. With repacking on, the request finished about 61 seconds sooner and minimum available memory was about 982 MiB lower. The answer lengths differed. These two sessions give one comparison of speed and headroom.

The starting sample for 129 was 3,630.01 MiB, below the 4,043 MiB reference for keeping the full post-load working set, 100 MiB growth and a 512 MiB reserve. The working set stayed above 3,432 MiB during the request. Available memory fell by 2,984.30 MiB at its minimum, when the server working set was 3,575.91 MiB. The counters support a change in system memory availability. They cannot show whether Windows dropped the original weight pages. The Tight classification leaves the outcome open.
