### NATIVE-8GB-Q3-4K-CHAT-TITLE-033

22 December 2026. The native server used the default 32-checkpoint limit.
One independent title request produced "Local Network PDF Sharing" in
15.62 s wall time, including 15.09 s of prompt evaluation. The title and
turn 2 each restored the same 38-token checkpoint (tasks 140 and 148).
All eight chat histories matched this run's own replies and excluded the title.

The first two user requests matched 028 exactly, including the first reply
in the second request. At turn 2, 033 reused 38 and evaluated 208 tokens
in 14.30 s. Without the title, 028 reused 222 and evaluated 24 in 1.73 s.
The extra 184 evaluated tokens corresponded to 12.57 s more reading time
in this pair. Turn 3 reused 438 of 462 tokens. Turns 3-8 evaluated 159
tokens in total. No forced full rereads occurred.

Across turns 2-8, excluding the title, prompt evaluation took 25.90 s.
Five checkpoints remained at turn 8. Final server private memory was
1,030.59 MiB and working set was 2,382.46 MiB. The minimum available
system memory across 202 samples was 1,678.05 MiB. The longest sampling
gap was 1.44 s. This single sequential test does not measure UI delay
or the behaviour of a user sending a message while a title is pending.

Q3-4096 includes the separate turn-title files, chat requests, streams, memory samples, native logs and summary. SHA256SUMS.txt covers the published files and provenance.

The published environment, command, stderr and captured arguments use
%USERPROFILE% for the local profile and %WORKROOT% for the study directory. SHA256SUMS.txt verifies these
copies. provenance/original-sha256.txt records the pre-redaction hashes,
including the source capture hash used by the manifest.
