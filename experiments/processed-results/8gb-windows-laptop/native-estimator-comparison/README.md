# App estimate, hybrid calculation and native allocation

Generated offline from the C# policy constants, recorded model structure and preserved native logs. This is a component audit, not a replacement admission policy. App source paths and all input hashes are in provenance.json.

Provenance hashes preserve original bytes for raw evidence. Source/manifest hashes normalize UTF-8 line endings to LF so Windows and Git checkouts agree; observed_file_sha256 also retains the local file hash. The sha256_basis field makes that distinction explicit.

The 8K rows reconstruct a hypothetical use of the same policy at 8,192 tokens. They do not mean the app exposes or has validated that profile. Missing measurements remain not-run until reviewed raw results are exported.

| Profile | Component | App estimate, MiB | Hybrid calculation, MiB | Native log, MiB | Status |
| --- | --- | ---: | ---: | ---: | --- |
| Q2-2048 | Imported weight allowance | 1204.527 | 1204.527 | 1166.03 | reported |
| Q2-2048 | Attention KV | 160.000 | 16.000 | 16.00 | reported |
| Q2-2048 | Base recurrent state | not modelled separately | 73.793 | 73.79 | reported |
| Q2-2048 | Compute | 128.000 | 37.500 | 37.50 | reported |
| Q2-2048 | CPU_REPACK | not modelled separately | not established | — | not-reported |
| Q2-2048 | Output buffer | not modelled separately | not established | 0.38 | reported |
| Q2-2048 | CPU backend allowance | 64.000 | not established | — | outside-native-component-scope |
| Q2-2048 | Application allowance | 512.000 | not established | — | outside-native-component-scope |
| Q2-2048 | Prediction margin | 512.000 | not established | — | outside-native-component-scope |
| Q2-4096 | Imported weight allowance | 1204.527 | 1204.527 | 1166.03 | reported |
| Q2-4096 | Attention KV | 320.000 | 32.000 | 32.00 | reported |
| Q2-4096 | Base recurrent state | not modelled separately | 73.793 | 73.79 | reported |
| Q2-4096 | Compute | 128.000 | 70.500 | 70.50 | reported |
| Q2-4096 | CPU_REPACK | not modelled separately | not established | — | not-reported |
| Q2-4096 | Output buffer | not modelled separately | not established | 0.38 | reported |
| Q2-4096 | CPU backend allowance | 64.000 | not established | — | outside-native-component-scope |
| Q2-4096 | Application allowance | 512.000 | not established | — | outside-native-component-scope |
| Q2-4096 | Prediction margin | 512.000 | not established | — | outside-native-component-scope |
| Q2-8192 | Imported weight allowance | 1204.527 | 1204.527 | 1166.03 | reported |
| Q2-8192 | Attention KV | 640.000 | 64.000 | 64.00 | reported |
| Q2-8192 | Base recurrent state | not modelled separately | 73.793 | 73.79 | reported |
| Q2-8192 | Compute | 256.000 | 136.500 | 136.50 | reported |
| Q2-8192 | CPU_REPACK | not modelled separately | not established | — | not-reported |
| Q2-8192 | Output buffer | not modelled separately | not established | 0.38 | reported |
| Q2-8192 | CPU backend allowance | 64.000 | not established | — | outside-native-component-scope |
| Q2-8192 | Application allowance | 512.000 | not established | — | outside-native-component-scope |
| Q2-8192 | Prediction margin | 512.000 | not established | — | outside-native-component-scope |
| Q3-2048 | Imported weight allowance | 1527.918 | 1527.918 | 1480.00 | reported |
| Q3-2048 | Attention KV | 160.000 | 16.000 | 16.00 | reported |
| Q3-2048 | Base recurrent state | not modelled separately | 73.793 | 73.79 | reported |
| Q3-2048 | Compute | 128.000 | 37.500 | 37.50 | reported |
| Q3-2048 | CPU_REPACK | not modelled separately | not established | 352.12 | reported |
| Q3-2048 | Output buffer | not modelled separately | not established | 0.38 | reported |
| Q3-2048 | CPU backend allowance | 64.000 | not established | — | outside-native-component-scope |
| Q3-2048 | Application allowance | 512.000 | not established | — | outside-native-component-scope |
| Q3-2048 | Prediction margin | 512.000 | not established | — | outside-native-component-scope |
| Q3-4096 | Imported weight allowance | 1527.918 | 1527.918 | 1480.00 | reported |
| Q3-4096 | Attention KV | 320.000 | 32.000 | 32.00 | reported |
| Q3-4096 | Base recurrent state | not modelled separately | 73.793 | 73.79 | reported |
| Q3-4096 | Compute | 128.000 | 70.500 | 70.50 | reported |
| Q3-4096 | CPU_REPACK | not modelled separately | not established | 352.12 | reported |
| Q3-4096 | Output buffer | not modelled separately | not established | 0.38 | reported |
| Q3-4096 | CPU backend allowance | 64.000 | not established | — | outside-native-component-scope |
| Q3-4096 | Application allowance | 512.000 | not established | — | outside-native-component-scope |
| Q3-4096 | Prediction margin | 512.000 | not established | — | outside-native-component-scope |
| Q3-8192 | Imported weight allowance | 1527.918 | 1527.918 | 1480.00 | reported |
| Q3-8192 | Attention KV | 640.000 | 64.000 | 64.00 | reported |
| Q3-8192 | Base recurrent state | not modelled separately | 73.793 | 73.79 | reported |
| Q3-8192 | Compute | 256.000 | 136.500 | 136.50 | reported |
| Q3-8192 | CPU_REPACK | not modelled separately | not established | 352.12 | reported |
| Q3-8192 | Output buffer | not modelled separately | not established | 0.38 | reported |
| Q3-8192 | CPU backend allowance | 64.000 | not established | — | outside-native-component-scope |
| Q3-8192 | Application allowance | 512.000 | not established | — | outside-native-component-scope |
| Q3-8192 | Prediction margin | 512.000 | not established | — | outside-native-component-scope |

| Profile | App requirement including margin, MiB | Floor-case free-RAM boundary, MiB | Native after-load working set, MiB | Native after-load private bytes, MiB | Native outcome | Measurement mode |
| --- | ---: | ---: | ---: | ---: | --- | --- |
| Q2-2048 | 2580.527 | 3092.527 | 1310.902 | 251.465 | completed | short-and-long-prompts |
| Q2-4096 | 2740.527 | 3252.527 | 1328.023 | 300.738 | completed | short-and-long-prompts |
| Q2-8192 | 3188.527 | 3700.527 | 1360.352 | 399.133 | completed | short-and-long-prompts |
| Q3-2048 | 2903.918 | 3415.918 | 1976.988 | 604.973 | completed | short-and-long-prompts |
| Q3-4096 | 3063.918 | 3575.918 | 1994.480 | 654.359 | completed | short-and-long-prompts |
| Q3-8192 | 3511.918 | 4023.918 | 2026.449 | 752.414 | completed | short-and-long-prompts |

The compute column uses a fit to the existing 2K/4K measurements (4.5 + 33 × context/2048 MiB). It is not an independent prediction at those points. The 8K extrapolation was declared before startup session 009; available 8K logs test that prediction. Check measurement mode: startup completion does not establish request completion. REPACK and output are not silently assigned zero. The unchanged file-length weight proxy is provisional.

Base recurrent calculation: 36 × (4−1) × (4096 + 2×1×128) × 4 bytes for R, plus 36×128×4096×4 bytes for S = 73.79296875 MiB. The pinned runtime allocates these separately from attention KV; extra request checkpoints are outside this base-state calculation.

App totals in profiles.json reconstruct the imported CPU generation phase plus its policy margin. The floor-case available-memory boundary is mathematical, not measured minimum RAM. The separate available-memory reserve remains policy, not a native allocation. App allowances and native working/private bytes have different scopes and are not added together.

Native implementation references: [hybrid filters](https://github.com/AtomicBot-ai/atomic-llama-cpp-turboquant/blob/519f0c594a8e31467d2e2f2cf17054c9e7e11536/src/llama-memory-hybrid.cpp), [state dimensions](https://github.com/AtomicBot-ai/atomic-llama-cpp-turboquant/blob/519f0c594a8e31467d2e2f2cf17054c9e7e11536/src/llama-hparams.cpp), [recurrent tensors](https://github.com/AtomicBot-ai/atomic-llama-cpp-turboquant/blob/519f0c594a8e31467d2e2f2cf17054c9e7e11536/src/llama-memory-recurrent.cpp).
