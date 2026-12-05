# DEMO-8GB-Q2-2K-001 — recorded demonstration

This session was captured on 29 November 2026 for the progress demonstration.
Its repository record was added on 5 December. It is a demo, not a controlled
matrix run or an independent repeatability session.

The existing harness session selected package 1.0.5.2, Q2_K, a 2,048-token
context, CPU and F16 cache. The app first returned
`NoEstimatedSafeConfiguration`, then `EstimatedCompatible`. Both prompt
requests subsequently completed. No cause is assigned to the fit change.

| Request | First response text | Completion | Sampled server working-set peak |
| --- | ---: | ---: | ---: |
| 1 | 4,413.00 ms | 12,134.04 ms | 1,459,695,616 bytes |
| 2 | 7,615.29 ms | 14,214.29 ms | 1,464,303,616 bytes |

The summary contains 561 snapshots at a mean interval of 1.616 seconds and a
maximum interval of 2.710 seconds. It reports `process_sample_unavailable`.
There were six model-load sequences and different server identities for the
two requests. These records do not establish what caused the replacements.
The load-ready events are not verified full model-load timings.

The whole-session minimum available memory was 442,970,112 bytes. It must not
be presented as the minimum during generation: the two prompt windows had
sampled minima of 1,973,850,112 and 1,988,907,008 bytes. The process tree also
includes Task Manager, so whole-tree measurements are not model-only figures.
Sampled peaks may miss brief spikes.

## Retained files

- `session.json`: original pre-execution harness session and script identities.
- `preflight.json`: original device and available-memory snapshot.
- `events.jsonl`: app checkpoints; prompt and response contents are not stored.
- `samples.csv`: original process and system samples.
- `summary.json`: original harness-derived summary.
- `monitor-status.json` and `stop-request.json`: original observer lifecycle records.
- `SHA256SUMS.txt`: checksums of the seven original exports.

The seven exports are preserved byte-for-byte. The summary is retained as a
derived capture, not substituted for the events and samples. No answer-quality
score is assigned from completion events alone.

See the [run manifest](../../../manifests/8gb-windows-laptop/runs/DEMO-8GB-Q2-2K-001.run-manifest.json).
