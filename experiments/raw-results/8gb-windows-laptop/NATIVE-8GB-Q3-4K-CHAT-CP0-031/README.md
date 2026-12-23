### NATIVE-8GB-Q3-4K-CHAT-CP0-031

22 December 2026. The engine confirmed context checkpoints disabled.
All eight requests matched 028. Turn 1 produced the same answer. Turn 2
reused 222 tokens and evaluated 24, then produced a different answer.
From turn 3 the replay supplied the answers from 028 instead of continuing
031's own replies. The engine logged six full prompt reprocessing warnings
and reported zero cached tokens on each of turns 3-8.

Across turns 2-8 the engine processed 5,131 tokens in 360.76 s of prompt
evaluation. Turn 8 alone took 95.52 s to process 1,355 input tokens.
Final server private memory was 667.24 MiB and working set was 2,003.22 MiB.
Available system memory stayed above the 512 MiB floor in all 503 samples
(minimum 1,327.03 MiB, longest interval 1.42 s). Cleanup completed.

This measures fixed replay with diverging history. It leaves open whether
zero checkpoints can sustain reuse when each request includes the engine's
own previous replies. No title request was sent.

Q3-4096 contains the request JSON, streamed replies (.sse), samples.jsonl, native logs and summary.json. SHA256SUMS.txt covers the published files and provenance.

The published environment, command, stderr and captured arguments use
%USERPROFILE% for the local profile and %WORKROOT% for the study directory. SHA256SUMS.txt verifies these
copies. provenance/original-sha256.txt records the pre-redaction hashes,
including the source capture hash used by the manifest.
