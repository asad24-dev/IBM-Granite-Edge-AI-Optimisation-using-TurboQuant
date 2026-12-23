### NATIVE-8GB-Q3-4K-CHAT-CP0-TITLE-034

22 December 2026. The CPU server confirmed zero context checkpoints.
The title request matched 033 and produced "Local Network PDF Sharing".
It evaluated all 286 tokens in 17.36 s and finished in 17.84 s wall time.
The engine logged forced full processing for the title and turn 2 only.

The turn 2 request matched 032 and 033. With no title, 032 evaluated
24 of 246 tokens in 1.59 s. With a title, 034 evaluated all 246 in
16.84 s. Run 033 restored 38 tokens and evaluated 208 in 14.30 s.
Turn 3 in 034 reused 492 of 516 tokens. Turns 3-8 evaluated 159 tokens
in total. Each saved chat request included its own previous replies.

Across turns 2-8, excluding the title, 034 reused 5,845 tokens and
evaluated 405 in 28.40 s. Server private memory was 654.35 MiB after
load and 660.75 MiB after turn 8. Final working set was 2,013.62 MiB.
Minimum available system memory was 1,581.20 MiB across 231 samples.
The longest sampling interval was 1.79 s. Cleanup completed.

Final private memory was 369.83 MiB lower than 033. The five checkpoints
in 033 account for an estimated 368.97 MiB of payload. Answer lengths
varied, and each condition ran once. Title wall time and prompt evaluation
are separate measures. The test did not measure time waiting in the UI.

Q3-4096 includes the separate turn-title files, chat requests, streams, memory samples, native logs and summary. SHA256SUMS.txt covers the published files and provenance.

The published environment, command, stderr and captured arguments use
%USERPROFILE% for the local profile and %WORKROOT% for the study directory. SHA256SUMS.txt verifies these
copies. provenance/original-sha256.txt records the pre-redaction hashes,
including the source capture hash used by the manifest.
