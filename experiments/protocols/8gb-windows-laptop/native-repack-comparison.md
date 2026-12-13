# Q3/4K REPACK on/off pilot

Prepared 13 December 2026. Runs 020 and 021 completed and were reviewed.
This is Step 4 experiment E9. The original pre-run protocol is preserved in
020's checksummed provenance.
Use the existing pinned CPU engine, verified H Micro Q3_K_M weights, eight
threads, batch/effective microbatch 128, F16 K/V, one slot, flash attention off,
fit off, cache RAM 0, offline operation, normal warmup and 4,096-token context.
No app or app observer is used. The stable release and prior collectors remain unchanged.

## Question

Does disabling REPACK reduce actual process/system memory on this Windows
device, and what happens to startup, input processing and generation speed?
The source audit predicts 369,229,824 bytes (352.125 MiB) of eligible Q4_K
weight payload when enabled. Removing that buffer does not imply an equal
reduction in resident RAM: the original file mapping remains a separate factor.

The pinned binary advertises `--repack` and `--no-repack`. The source maps
these options to enabling/disabling extra weight buffers. This CPU comparison
must not be generalised to every backend or hardware feature set.

## Initial pair

| Order | Run ID | Flag |
| --- | --- | --- |
| 1 | `NATIVE-8GB-Q3-4K-REPACK-ON-020` | `--repack` |
| 2 | `NATIVE-8GB-Q3-4K-REPACK-OFF-021` | `--no-repack` |

Use `Invoke-NativeRepackComparison.ps1`. The two command argument arrays must
differ only in the explicit flag, apart from the temporary loopback port.
Run one condition per fresh Windows Restart; settle at least three minutes.
Keep AC, lid open and the same Windows power mode. Close optional applications,
including VS Code, browsers, Notepad, Granite and its observer. Leave the command
terminal open. Do not clear caches or disable Windows/security services.

Use the existing native plain-completion workloads from the Q3 repetitions;
these have already produced responses on Q3. This avoids also changing request
format during the REPACK comparison. Do not pool this pair with the 1B/350M
chat-formatted checks.

- Short: `Explain what a computer network is in three sentences.`, up to 128
  output tokens, 120-second deadline.
- Long: the existing `notes-explanation` definition, chosen by `/tokenize`
  including special tokens to fit 75–80% of context (reference 3,274 tokens),
  up to 128 output tokens. Require nonempty output, at least 32 predicted
  tokens and measurable decode duration.
- Two independent `/completion` requests, temperature 0, seed 42, streaming
  off, prompt cache off, normal EOS. Keep identical counted inputs across the
  pair; a difference requires review before interpreting the comparison.
- Startup 30 seconds and tokenizer calls 30 seconds. Use **600 seconds for
  the long request in both conditions**, allowing for a slowdown after disabling
  the optimised path. This is a bounded diagnostic allowance, not an acceptable
  student-facing response target. A timeout remains a result requiring review.

## Measurements and safeguards

Reuse the hash-pinned sampler, native request/deadline functions, process owner
and power helpers, plus tested independent resource cleanup. Keep the 512 MiB
available-memory stop, approximately one-second samples, exclusive study lock,
no overwrite and no automatic retry. Both result and power records reject a
previously used boot. Prepare the full model hash before Restart; run-time
verification checks unchanged metadata and staged runtime hashes.

Save environment/boot/power settings, executed command, native logs, prompt
definitions and actual token counts, engine prefill/decode timing, request wall
time, after-load/short/long working set and private bytes, system available/
committed memory and the runner's own footprint. Preserve raw samples for
phase-specific sampled peaks; brief spikes can be missed. Health readiness is
not full application startup. Answer content is not retained or quality-scored.

Expect enabled REPACK near 352.125 MiB, allowing 0.0051 MiB printed rounding.
For disabled REPACK, retain the distinction between no report and a reported
zero; either must be checked against the actual disabled command. A positive
REPACK buffer in that condition is a mismatch. KV and recurrent allocations
should remain 32 and 73.79 MiB. Working set/private bytes are not additive.

## Gates and useful output

Review 020 before executing 021. After both, verify model/runtime identity,
all settings except the flag, prompt definitions/counts, allocation evidence,
sampling coverage, starting memory and power conditions. Report failures and
incomplete decode separately. Review source-based allocation predictions
separately from sampled process memory.

The first pair is a pilot showing whether the manipulation and measurements
work. It cannot establish a repeatable speed or RAM-saving percentage. If it
is interpretable, predefine paired repeats with reversed/balanced ordering before
calibrating any estimator or recommendation. No app admission-policy change,
new release, browser workload or automatic model selector is part of this pilot.

## Sources

- [Pinned REPACK selector and allocation sizing](https://github.com/AtomicBot-ai/atomic-llama-cpp-turboquant/blob/519f0c594a8e31467d2e2f2cf17054c9e7e11536/ggml/src/ggml-cpu/repack.cpp#L4528).
- [Pinned flag binding](https://github.com/AtomicBot-ai/atomic-llama-cpp-turboquant/blob/519f0c594a8e31467d2e2f2cf17054c9e7e11536/common/arg.cpp#L2039).
- [Windows mapped-file handling](https://github.com/AtomicBot-ai/atomic-llama-cpp-turboquant/blob/519f0c594a8e31467d2e2f2cf17054c9e7e11536/src/llama-mmap.cpp#L536).
