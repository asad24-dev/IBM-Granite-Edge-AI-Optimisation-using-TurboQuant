# E11 conversation reuse on the 8 GB laptop

One native session per condition with Granite H Micro Q3_K_M, 4,096 tokens,
F16 cache, CPU REPACK enabled, one slot and cache RAM set to zero.
The [protocol](../../../protocols/8gb-windows-laptop/native-chat-reuse.md)
specifies the eight questions, replay and live history, and title scheduling.
Run numbers link to raw evidence. The limit links to the completed manifest.

| Run | Limit | History | Title wall (s) | Turn 2 reading (s) | Cached | Evaluated | Reading (s) | Final private (MiB) |
| --- | ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| [028](../../../raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-CHAT-REUSE-028/README.md) | [32](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-CHAT-REUSE-028.run-manifest.json) | Live | None | 1.73 | 5,170 | 183 | 14.62 | 1,028.68 |
| [029](../../../raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-CHAT-CP4-029/README.md) | [4](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-CHAT-CP4-029.run-manifest.json) | Replay | None | 1.59 | 5,170 | 183 | 13.58 | 954.49 |
| [030](../../../raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-CHAT-CP1-030/README.md) | [1](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-CHAT-CP1-030.run-manifest.json) | Replay | None | 1.44 | 5,170 | 183 | 13.32 | 732.86 |
| [031](../../../raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-CHAT-CP0-031/README.md) | [0](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-CHAT-CP0-031.run-manifest.json) | Replay | None | 1.49 | 222 | 5,131 | 360.76 | 667.24 |
| [032](../../../raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-CHAT-CP0-LIVE-032/README.md) | [0](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-CHAT-CP0-LIVE-032.run-manifest.json) | Live | None | 1.59 | 5,564 | 183 | 13.40 | 659.48 |
| [033](../../../raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-CHAT-TITLE-033/README.md) | [32](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-CHAT-TITLE-033.run-manifest.json) | Live | 15.62 | 14.30 | 5,438 | 367 | 25.90 | 1,030.59 |
| [034](../../../raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-CHAT-CP0-TITLE-034/README.md) | [0](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-CHAT-CP0-TITLE-034.run-manifest.json) | Live | 17.84 | 16.84 | 5,845 | 405 | 28.40 | 660.75 |
| [035](../../../raw-results/8gb-windows-laptop/NATIVE-8GB-Q3-4K-CHAT-CP1-TITLE-035/README.md) | [1](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-Q3-4K-CHAT-CP1-TITLE-035.run-manifest.json) | Live | 16.91 | 14.53 | 5,438 | 367 | 26.65 | 734.61 |

Sum cache_n, prompt_n and prompt_ms from the final streaming events for
turns 2-8 only. Divide milliseconds by 1,000 for reading time. Title wall
time includes generation. Final private memory is after_8 privateBytes
divided by 1,048,576. It measures private committed memory, excluding
shared pages. No UI latency or answer quality was measured.

## What changed

- In 031 the second reply differed from 028. Replaying 028's history
  triggered six full rereads. With its own replies in 032, the same
  zero-checkpoint configuration reused 5,564 of 5,747 input tokens on
  turns 2-8. The first two replies matched between 031 and 032.
- The independent title request interrupted the single slot. Turn 2 had
  the same input across the live sessions. It evaluated 24 tokens without
  a title, 208 with a title and a checkpoint, and 246 with a title and no
  checkpoints. All title runs evaluated just 24 tokens at turn 3.
- In 033 and 035 all nine parsed request bodies and reconstructed answers
  matched. Both restored the same 38-token checkpoint twice. Limiting
  retention to one reduced final private memory by 295.98 MiB. Four fewer
  retained checkpoints at 73.794 MiB each imply 295.176 MiB less payload.
  Private memory after load was 654.46 and 654.21 MiB respectively.

## Decision

Validate one checkpoint against the default in repeated sessions if model
titles remain enabled. Include interruptions later in longer conversations.
The title here arrived before either configuration had a second checkpoint.
Zero remains a candidate for uninterrupted chat. The observations do not
justify reducing the startup reserve or changing the packaged app yet.

Later, [runs 109-114](late-title.md) tested this in a longer chat, and one
checkpoint is now planned for the app.

## Dissertation reference

Upload [E11.tex](E11.tex) as the main document in a blank Overleaf project
and use pdfLaTeX. The tables and both PGFPlots figures are self-contained.
The plots use after-load and after-turn private bytes, and the prompt
evaluation time for turn 2. Each run has one observation.

## Evidence format

SHA256SUMS.txt covers each published run including provenance/original-sha256.txt.
The latter preserves hashes from before local profile path substitution.
The tool hash in a manifest identifies that run's archived provenance/runner.ps1.
The shared runner evolved between conditions. All eight runs used
`--cache-ram 0`, which disabled the separate prompt cache. The current slot
still reused earlier tokens. A nonzero budget remains untested.

From the repository root, run
`python experiments/scripts/8gb-windows-laptop/verify_chat_reuse.py`
to verify the published files, reconstruct replies and recalculate the
token counts, prompt times and final private memory without inference.

## Delayed title follow-up

[Runs 109–114](late-title.md) compare one checkpoint with the default across three pairs of longer conversations. The title followed turn four. Run 111 stopped at the memory floor.
