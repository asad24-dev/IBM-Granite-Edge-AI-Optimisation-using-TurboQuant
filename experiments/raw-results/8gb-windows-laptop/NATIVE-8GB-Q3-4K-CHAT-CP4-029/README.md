### NATIVE-8GB-Q3-4K-CHAT-CP4-029

22 December 2026. With the checkpoint limit set to four, all eight requests
and reconstructed replies matched 028. On turn eight the engine evicted
the oldest checkpoint and saved a replacement. Private bytes rose by
0.27 MiB from turn seven to eight and ended 74.19 MiB below 028.
Both sessions evaluated 183 and reused 5,170 of 5,353 formatted tokens
across turns 2-8, confirmed by prompt_n and cache_n in the final SSE events.
Summed prefill took 13.58 s versus 14.62 s in 028. One run per condition
cannot establish a speed advantage. Neither session included a title request.

Q3-4096 contains the request JSON, streamed replies (.sse), samples.jsonl, native logs and summary.json. SHA256SUMS.txt covers the published files and provenance.

The published environment, command, stderr and captured arguments use
%USERPROFILE% for the local profile and %WORKROOT% for the study directory. SHA256SUMS.txt verifies these
copies. provenance/original-sha256.txt records the pre-redaction hashes,
including the source capture hash used by the manifest.
