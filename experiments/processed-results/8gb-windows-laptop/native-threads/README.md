# E10 prompt thread comparison

Eight prompt threads gave the shortest server prompt time in every block on this laptop. Median times for 2, 4, 6 and 8 threads were 294.40, 258.35, 240.93 and 222.66 seconds respectively. The median difference between six and eight was 18.27 s. Median sampled peak private memory varied by less than 0.3 MiB across settings.

The [protocol](../../../protocols/8gb-windows-laptop/native-threads.md) excludes pilot 036. All 12 sessions used distinct boots, Q3_K_M at 4096, REPACK on and eight generation threads. Each processed the same 3276-token request without reuse and returned the same 91-token answer. All stayed above the 512 MiB sampled floor. These results cover a single long request on one device.

| Run | Prompt threads | Prompt s | Answer tokens/s | Request s | CPU equivalents | Peak working set MiB | Peak private MiB | Minimum available MiB |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| [037](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P8-D8-R1-037.run-manifest.json) | 8 | 222.665 | 5.855 | 238.318 | 7.382 | 2221.996 | 830.559 | 1323.000 |
| [038](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P4-D8-R1-038.run-manifest.json) | 4 | 258.352 | 5.785 | 274.156 | 3.240 | 2221.406 | 829.957 | 1544.262 |
| [039](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P2-D8-R1-039.run-manifest.json) | 2 | 314.774 | 8.531 | 325.557 | 1.423 | 2221.395 | 830.293 | 1053.508 |
| [040](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P6-D8-R1-040.run-manifest.json) | 6 | 240.933 | 7.022 | 253.959 | 4.979 | 2222.012 | 830.383 | 1495.000 |
| [041](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P4-D8-R2-041.run-manifest.json) | 4 | 249.182 | 7.044 | 262.194 | 3.037 | 2221.996 | 831.559 | 1497.645 |
| [042](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P6-D8-R2-042.run-manifest.json) | 6 | 230.915 | 7.572 | 243.031 | 5.093 | 2221.473 | 830.055 | 1423.312 |
| [043](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P8-D8-R2-043.run-manifest.json) | 8 | 226.227 | 7.755 | 238.051 | 7.478 | 2221.418 | 829.941 | 1151.738 |
| [044](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P2-D8-R2-044.run-manifest.json) | 2 | 283.111 | 6.473 | 297.218 | 0.940 | 2221.281 | 830.070 | 1395.312 |
| [045](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P6-D8-R3-045.run-manifest.json) | 6 | 241.540 | 7.794 | 253.285 | 4.976 | 2222.340 | 830.738 | 1381.469 |
| [046](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P2-D8-R3-046.run-manifest.json) | 2 | 294.403 | 8.251 | 305.561 | 0.939 | 2214.516 | 830.777 | 1497.207 |
| [047](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P4-D8-R3-047.run-manifest.json) | 4 | 273.414 | 8.366 | 284.411 | 3.111 | 2214.184 | 830.465 | 1368.234 |
| [048](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P8-D8-R3-048.run-manifest.json) | 8 | 214.805 | 8.395 | 225.712 | 7.503 | 2222.477 | 830.840 | 1245.406 |

Prompt seconds and answer throughput come from server timings. Request seconds use the client clock. CPU equivalents divide server CPU seconds by elapsed seconds between the first and last prompt samples. Memory peaks are sampled. Medians use unrounded measurements. Generation throughput varied even at fixed generation threads, so compare generation settings separately with eight prompt threads.

## Generation thread comparison

Runs 052-063 held prompt threads at eight. Each boot included four fresh servers in the planned order. All processed the same 139-token input without reuse and produced identical text truncated at 384 tokens. This measures throughput, not answer quality. Pilot runs 050 and 051 are excluded.

| Answer threads | Block 1 tokens/s | Block 2 | Block 3 | Median | Range | Median CPU equivalents | Median peak private MiB |
|---|---:|---:|---:|---:|---:|---:|---:|
| 2 | 6.269 | 8.243 | 7.445 | 7.445 | 6.269 to 8.243 | 1.42 | 731.46 |
| 4 | 7.999 | 8.304 | 8.892 | 8.304 | 7.999 to 8.892 | 3.14 | 731.43 |
| 6 | 7.763 | 7.696 | 8.307 | 7.763 | 7.696 to 8.307 | 4.49 | 731.50 |
| 8 | 8.965 | 8.022 | 8.349 | 8.349 | 8.022 to 8.965 | 7.00 | 731.59 |

Eight threads led by median throughput, 0.54% above four. Four beat eight in blocks 2 and 3. The fastest setting ran last, last and first respectively. Three rotated blocks cannot isolate order effects. Keep eight as the baseline. Compare four against eight on long input and under browser load before changing the app. Lower CPU occupation suggests more capacity for other work. This study did not measure browser responsiveness or power consumption.

CPU equivalents are the server CPU seconds divided by elapsed seconds between the first and last decode samples. Memory peaks are sampled across each session. Input length differs from the prompt sweep.

| Run | Threads | Position | Tokens/s | Decode s | CPU equivalents | Peak private MiB | Minimum available MiB | Starting available MiB |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| [052](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P8-D6-R1-052.run-manifest.json) | 6 | 1 | 7.763 | 49.466 | 4.495 | 731.457 | 1532.074 | 3637.586 |
| [053](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P8-D2-R1-053.run-manifest.json) | 2 | 2 | 6.269 | 61.256 | 1.102 | 731.242 | 1571.266 | 3966.449 |
| [054](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P8-D4-R1-054.run-manifest.json) | 4 | 3 | 7.999 | 48.005 | 3.253 | 731.508 | 1845.441 | 3887.598 |
| [055](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P8-D8-R1-055.run-manifest.json) | 8 | 4 | 8.965 | 42.831 | 7.279 | 731.719 | 1845.332 | 3925.332 |
| [056](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P8-D2-R2-056.run-manifest.json) | 2 | 1 | 8.243 | 46.586 | 1.631 | 731.465 | 1683.844 | 3639.535 |
| [057](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P8-D8-R2-057.run-manifest.json) | 8 | 2 | 8.022 | 47.866 | 5.676 | 731.594 | 1569.227 | 3850.906 |
| [058](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P8-D6-R2-058.run-manifest.json) | 6 | 3 | 7.696 | 49.897 | 4.795 | 731.637 | 1564.320 | 3740.770 |
| [059](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P8-D4-R2-059.run-manifest.json) | 4 | 4 | 8.304 | 46.244 | 3.144 | 731.254 | 1694.227 | 3732.723 |
| [060](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P8-D4-R3-060.run-manifest.json) | 4 | 1 | 8.892 | 43.183 | 3.037 | 731.430 | 1639.098 | 3642.547 |
| [061](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P8-D6-R3-061.run-manifest.json) | 6 | 2 | 8.307 | 46.229 | 4.488 | 731.496 | 1596.207 | 3861.066 |
| [062](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P8-D8-R3-062.run-manifest.json) | 8 | 3 | 8.349 | 45.996 | 7.003 | 731.582 | 1418.199 | 3771.492 |
| [063](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-THREADS-P8-D2-R3-063.run-manifest.json) | 2 | 4 | 7.445 | 51.581 | 1.424 | 731.684 | 1707.586 | 3736.578 |
