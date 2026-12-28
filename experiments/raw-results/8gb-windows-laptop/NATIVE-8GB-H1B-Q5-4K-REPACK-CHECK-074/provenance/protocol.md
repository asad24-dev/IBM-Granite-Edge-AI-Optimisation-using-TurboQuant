# E9 H-1B Q5_K_M allocation check

Run 074 tests whether the pinned CPU engine creates a separate repack buffer for H-1B Q5_K_M when repacking is enabled. Inspect tensor descriptors with inspect_gguf_repack.py before loading. The AVX2 Q4_K filter predicts eligibility only. Check the engine log independently. Preserve an absent buffer as not reported.

Use the same user-only network explanation as 064 and 065 with 4,096 context, F16 K/V, eight threads, batch 128, CPU, one slot, no prompt reuse, seed 42, temperature zero and at most 128 generated tokens. After preparation use Windows Restart, AC power, 180 seconds settling, the 512 MiB available-memory floor and existing 30/120 second startup/request deadlines. Stop after one attempt.

Check the actual command, nonempty completion, evaluated tokens, cleanup, mapped model, repack, KV, recurrent, compute and output buffers. Compare private bytes and working set after loading and answering against both short Q4 pilots. Report starting RAM and sampled peaks separately. A single short request cannot establish answer quality, stability, performance under pressure or a preferred model. The original Q4 pilot runner is preserved in each pilot's provenance directory.
