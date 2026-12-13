# Q3/4K REPACK repetitions

Three fresh pairs (022–027); pilot 020/021 excluded.

| Metric | On mean | Off mean | Off minus on: mean [min, max] |
| --- | ---: | ---: | --- |
| after_load_private_mib | 654.327 | 301.367 | -352.960 [-353.277, -352.473] |
| after_long_private_mib | 755.777 | 402.852 | -352.926 [-353.566, -352.492] |
| sampled_peak_private_mib | 755.777 | 402.852 | -352.926 [-353.566, -352.492] |
| sampled_peak_working_set_mib | 2145.568 | 1790.361 | -355.207 [-359.785, -351.477] |
| starting_available_mib | 3343.786 | 3374.983 | 31.197 [-68.418, 104.930] |
| minimum_available_mib | 1419.522 | 1685.270 | 265.747 [99.777, 365.695] |
| long_prefill_seconds | 233.083 | 253.684 | 20.601 [15.972, 25.401] |
| long_generation_tokens_per_second | 6.502 | 6.119 | -0.382 [-2.052, 0.830] |
| long_wall_seconds | 252.405 | 271.742 | 19.337 [13.689, 23.563] |
| long_output_tokens | 122.000 | 110.000 | -12.000 [-12.000, -12.000] |
| health_ready_seconds | 2.559 | 2.307 | -0.252 [-0.325, -0.194] |
| sample_count | 257.000 | 274.667 | 17.667 [12.000, 23.000] |
| maximum_sample_gap_seconds | 1.667 | 1.511 | -0.156 [-0.351, -0.054] |
| sampled_peak_runner_working_set_mib | 202.143 | 201.051 | -1.092 [-1.879, -0.270] |
| sampled_peak_runner_private_mib | 98.216 | 97.223 | -0.993 [-1.875, 0.000] |

Order alternates but is not perfectly balanced. Cache/thermal/background conditions vary. Output lengths differ; wall time is not identical generated work. No full-app, quality or universal reliability claim.

MiB = bytes / 1,048,576. Primary memory metric: after-load private bytes; primary speed metric: long-input prefill. Peaks are sampled maxima. All pairs passed command/prompt identity and cleanup gates. Do not sum private bytes and working set.

See comparison.json for all per-run values, pair differences, and per-mode mean/min/max; provenance.json identifies original-byte analysis inputs.
