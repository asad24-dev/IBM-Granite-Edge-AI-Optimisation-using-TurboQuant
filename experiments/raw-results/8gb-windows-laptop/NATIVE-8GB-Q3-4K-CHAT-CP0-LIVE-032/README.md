### NATIVE-8GB-Q3-4K-CHAT-CP0-LIVE-032

22 December 2026. With checkpoints disabled, all eight requests used the
same student questions as 028 and included this session's own earlier
answers. I checked each history against the reconstructed response streams.
The first two replies matched 031 exactly. At turn 3, run 031 supplied the
answer from 028 and evaluated all 431 tokens in 28.94 s. Run 032 continued
with its own answer, reused 424 tokens and evaluated 24 in 1.79 s.

Across turns 2-8 the engine reused 5,564 of 5,747 input tokens (96.82%)
and evaluated 183 in 13.40 s. There were no forced full rereads. Server
private memory rose from 654.35 MiB after load to 659.48 MiB after turn 8.
Final working set was 2,008.58 MiB. The minimum available system memory
across 196 samples was 1,536.53 MiB. The longest sampling gap was 1.38 s.
Cleanup completed and the power guard was released.

Q3-4096 contains the request JSON, streamed replies (.sse), samples.jsonl, native logs and summary.json. SHA256SUMS.txt covers the published files and provenance.

The published environment, command, stderr and captured arguments use
%USERPROFILE% for the local profile and %WORKROOT% for the study directory. SHA256SUMS.txt verifies these
copies. provenance/original-sha256.txt records the pre-redaction hashes,
including the source capture hash used by the manifest.
