# Native 4K repetition comparison

On 13 December 2026, all six numbered attempts completed: Q2 sessions 012/014/016 and Q3 sessions 013/015/017. Each used a distinct Windows Restart, AC power, the same pinned CPU engine/settings and fixed workload. Three attempts per model met the comparison gates; none was excluded. Session 011 and historical observations are separate reference columns, never pooled.

Cells show mean [minimum–maximum], n=3 unless stated. Each run has equal weight. Peaks are sampled peaks, and the RAM row aggregates each run's minimum, not the whole-system RAM required by a model. All original checksum lists were verified before calculation.

Provenance uses original-byte hashes for raw evidence. Source and manifest hashes use UTF-8 with LF line endings and no BOM, with the observed local file hash retained separately, so Git checkouts remain comparable.

## Named allocations (MiB)

| Metric | Q2 repetitions | Q3 repetitions | Q2 / 006 | Q3 / 008 | Q3 / 011 |
| --- | ---: | ---: | ---: | ---: | ---: |
| weightsMiB | 1166.030 [1166.030–1166.030] | 1480.000 [1480.000–1480.000] | 1166.030 | 1480.000 | 1480.000 |
| repackMiB | not reported (n=0) | 352.120 [352.120–352.120] | not reported | 352.120 | 352.120 |
| kvMiB | 32.000 [32.000–32.000] | 32.000 [32.000–32.000] | 32.000 | 32.000 | 32.000 |
| recurrentMiB | 73.790 [73.790–73.790] | 73.790 [73.790–73.790] | 73.790 | 73.790 | 73.790 |
| computeMiB | 70.500 [70.500–70.500] | 70.500 [70.500–70.500] | 70.500 | 70.500 | 70.500 |
| outputMiB | 0.380 [0.380–0.380] | 0.380 [0.380–0.380] | 0.380 | 0.380 | 0.380 |

## Readiness and request timing

| Metric | Q2 repetitions | Q3 repetitions | Q2 / 006 | Q3 / 008 | Q3 / 011 |
| --- | ---: | ---: | ---: | ---: | ---: |
| healthReadySeconds | 1.774 [1.660–1.834] | 2.600 [2.569–2.647] | 1.849 | 2.677 | 2.656 |
| shortWallSeconds | 10.140 [9.197–10.759] | 7.891 [7.034–8.513] | 10.405 | 7.606 | 7.065 |
| longWallSeconds | 202.237 [198.746–204.996] | 245.465 [230.732–253.989] | 188.213 | 236.523 | 244.949 |
| longPrefillSeconds | 184.580 [180.927–187.436] | 226.599 [215.727–233.154] | 176.129 | 221.398 | 224.040 |
| longGenerationSeconds | 17.607 [17.507–17.735] | 18.821 [14.982–20.800] | 12.021 | 15.095 | 20.871 |
| longPrefillTokensPerSecond | 17.741 [17.467–18.096] | 14.466 [14.042–15.177] | 18.589 | 14.788 | 14.613 |
| longGenerationTokensPerSecond | 7.270 [7.218–7.312] | 6.636 [5.865–8.143] | 10.648 | 8.082 | 5.845 |

## Process memory and sampling

| Metric | Q2 repetitions | Q3 repetitions | Q2 / 006 | Q3 / 008 | Q3 / 011 |
| --- | ---: | ---: | ---: | ---: | ---: |
| afterLoadWorkingSetMiB | 1328.267 [1328.203–1328.344] | 1994.208 [1994.156–1994.242] | 1328.023 | 1994.480 | 1994.277 |
| afterLoadPrivateMiB | 300.865 [300.668–301.059] | 654.327 [654.258–654.367] | 300.738 | 654.359 | 654.613 |
| afterLongWorkingSetMiB | 1474.785 [1472.199–1479.828] | 2140.868 [2138.062–2145.656] | 1479.574 | 2145.781 | 2138.387 |
| afterLongPrivateMiB | 402.337 [402.023–402.500] | 756.294 [755.805–756.969] | 402.230 | 755.773 | 756.078 |
| peakWorkingSetMiB | 1479.732 [1479.598–1479.828] | 2143.763 [2139.832–2145.801] | 1479.574 | 2145.781 | 2138.387 |
| peakPrivateMiB | 402.337 [402.023–402.500] | 756.294 [755.805–756.969] | 402.230 | 755.773 | 756.078 |
| minimumAvailableGiB | 1.890 [1.832–1.927] | 1.507 [1.450–1.540] | 1.832 | 1.368 | 1.551 |
| availableBeforeGiB | 3.319 [3.265–3.371] | 3.337 [3.189–3.439] | 3.165 | 3.217 | 3.394 |
| samplerPeakWorkingSetMiB | 202.078 [201.652–202.680] | 201.397 [199.949–203.508] | 204.965 | 201.324 | 198.695 |
| maximumSamplingGapSeconds | 1.108 [1.096–1.129] | 1.607 [1.555–1.681] | 1.091 | 1.752 | 1.664 |

## What these observations support

The named allocation sizes reproduced at log precision across all three repetitions for each model. Q2 did not report REPACK in any repetition; missing reports remain null, not measured zero. Request timings varied despite the fixed workload. Both models processed 3,274 long-input tokens in each run; Q2 generated 128 tokens to its cap, while Q3 ended at EOS after 122. Short outputs were 128 and 82 respectively. No response was flagged truncated.

This is initial native-engine repeatability evidence on this device. It does not establish a minimum-RAM admission threshold, long-term reliability, output quality or browser usability. Startup and whole-request phase samples do not isolate prefill versus decode memory. Working set/private bytes overlap and must not be added. Normal engine warmup remained enabled; file cache was not verified cold. Boot-to-start times and starting RAM differ. Earlier observations did not use the revised awake wrapper, and session 003 was startup-only; their readiness and memory values have different conditions. Readiness means the health endpoint responded, not full physical model residency or time to first visible text.

## Reproduction and detailed data

Run `experiments/scripts/8gb-windows-laptop/New-NativeRepetitionComparison.ps1` from the repository. Existing derived outputs require `-ReplaceDerived`; raw files are only read. `metrics.csv` and `statistics.json` include all timing, allocation, phase-peak, sampling, CPU-footprint and condition metrics, including separate startup-003 values. `runs.json` retains per-run metrics, token counts, stop reasons and source identities. `provenance.json` identifies the raw/manifest inputs and generator hash. No inference is started.
