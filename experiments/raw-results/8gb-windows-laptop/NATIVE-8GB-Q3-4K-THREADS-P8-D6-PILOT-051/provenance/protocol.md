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

## Generation thread order after 048

Fix prompt threads at eight. Use three fresh blocks of answer threads in order 6/2/4/8, 2/8/6/4 and 4/6/8/2. Include a fresh eight-thread control in each block to check for timing drift. Keep all other settings and the independent request unchanged. Check effective thread counts in the engine log. Report output length, text differences, prompt time, client time, sampled memory and failures. Compare median and range of server predicted tokens per second. Prefer the highest median among settings completing all three runs above the memory floor with comparable answers. Investigate differences in output or inconsistent rankings before recommending a setting. This tests generation after long input only.

## Generation protocol amendment before execution of 049

049 remains an unused long-input plan, superseded for screening. Do not execute its launcher with the revised runner. Preserve runs 036-048 and their original runner snapshots. Across 037-048, prompt processing dominated elapsed time. Run 048 spent 214.805 s reading the prompt and 10.839 s generating. Screening uses a short input and longer answer to increase generation coverage. Results are specific to this workload.

Use the pinned CPU server with its normal warmup and the same model, context, cache, batch and REPACK settings. Call Invoke-NativeThreadStudy.ps1 with -Action Run -WorkRoot $root -RequireFreshRestart -DecodeBlock Pilot. One Windows Restart starts each block. Start immediately after sign-in on AC. The runner waits for 180 seconds of uptime. Keep the lid open and other applications closed. Each configuration starts its own server, with 60 seconds between sessions. No scheduled restart or permanent power change. AC and memory are checked at sample times. A failed session stops the block. Review partial evidence before issuing new IDs.

Pilot 050 then 051 tests eight then six generation threads on one boot. Exclude both from formal estimates. Count the network lesson with the engine template (128-256 input tokens, target_input is the ceiling). Greedy generation with a 384-token cap, normal EOS and at least 256 generated tokens. A length stop indicates truncation. Do not score answer quality from this workload. Check both actual thread settings, response content, rates, sample gaps, power release, distinct processes and identical requests before freezing formal manifests. If coverage fails, revise the workload and pilot again.

Keep the three orders above with R1, R2 and R3, one fresh boot per block, four fresh servers per boot. Compare within blocks and report position, starting memory, effective CPU occupancy, token counts and finish reason. Order is rotated, not randomized or fully counterbalanced. File caching, power and heat can carry over. A cooldown does not guarantee thermal recovery. Do not use shared-boot observations to infer cold-start eligibility. Confirm the selected setting against eight generation threads on the original long prompt before changing application defaults.

The [llama-bench guide](https://github.com/ggml-org/llama.cpp/blob/master/tools/llama-bench/README.md) separates generation and prompt processing and supports varying context depth. This study uses server chat timings because the staged runtime contains no llama-bench executable. [NIST on blocking](https://www.itl.nist.gov/div898/handbook/pri/section3/pri332.htm) motivates treating boot as a shared source of variation. Token limits, cooldown and repetition count are local design choices.
