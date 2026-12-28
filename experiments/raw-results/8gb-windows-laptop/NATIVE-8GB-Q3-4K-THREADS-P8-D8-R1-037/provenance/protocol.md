# E10 CPU thread study

Run 036 checks whether the native runner can distinguish time spent reading a long input from time spent producing an answer. It uses eight threads for each phase. Exclude it from repeat statistics.

## Procedure

Use PowerShell 7 on Windows with the prepared native study work root, captured Q3-4096 settings and verified Q3_K_M file. Run `Invoke-NativeThreadStudy.ps1` with `-Action Validate` and then `-Action Prepare`, supplying `-WorkRoot` each time. Prepare once per runner version. Use AC power and Windows Restart, wait at least 180 seconds and leave other applications closed. Run the same script with `-Action Run -WorkRoot $root -SessionId $id -RunManifestPath $manifest -RequireFreshRestart` for one planned session per boot. The runner manages the server, sampling and idle sleep guard. Leave the lid open.

Keep REPACK on, CPU only, 4096 context, F16 K/V, one slot, batch and microbatch 128, flash attention off, cache RAM zero and normal engine warmup. File cache state is unknown. Send one independent notes-explanation chat request with reuse disabled, temperature zero, seed 42 and up to 128 answer tokens. Count formatted input with the server, targeting 3276 tokens and requiring at least 3072. There is no title or follow-up request.

Stop at the 512 MiB available memory floor, startup deadline of 30 seconds or request deadline of 900 seconds. Preserve stopped runs. Inspect the session end record, environment, command, server logs, request, response stream, samples and summary before another ID. Keep original paths local and redact machine-specific details for publication.

## Acceptance and analysis

Check the engine log against both thread settings and batch sizes. Check allocations, clean shutdown, zero reused tokens, full prompt coverage, positive timings, nonempty output and at least 32 predicted tokens. Review sample gaps and counter availability. Compare the formatted request across runs before pooling results.

Use server prompt and generation counts divided by their respective times in seconds for tokens per second. Report client time to first nonempty text and total request time separately. The first text marks an approximate phase boundary in the samples. Use process CPU seconds divided by elapsed seconds for average logical processors occupied. Report sampled working set, private bytes and minimum system memory separately. Windows busy percentage covers the whole machine. Reported MHz and relative processor performance are indicators only. Neither establishes thermal throttling.

After pilot review, freeze the workload and run order. Compare 2, 4, 6 and 8 prompt threads with eight answer threads first. Then vary answer threads at the selected prompt setting. Rotate order over three blocks and compare median and range for each phase, retaining failures. This staged comparison does not estimate all interactions. Treat affinity as a separate question after checking CPU topology.

## Prompt thread order after pilot 036

Hold answer threads at eight. Run prompt threads in blocks of 8/4/2/6, 4/6/8/2 and 6/2/4/8. Compare equal formatted inputs and select the lowest median prompt time among settings completing all three runs above the memory floor. Report any differences in answer length and throughput before selecting the decode sweep.
