# Development-laptop measurement harness pilots

These are five local tool-validation pilots from 28 and 29 November 2026, on
the development laptop, not the 8 GB Lenovo or the formal 8 GB campaign. The
operator completed two chat turns in each run. Event files contain event names
and timing, not the prompt or response text. The original screenshots supplied
by the operator are preserved with the runs they support: Pilot 001 has its
final successful compatibility screen and completed two-turn chat; Pilot 003
and both schema-v2 runs have completed two-turn chat screenshots. No screenshot
was supplied for Pilot 002.

Each run folder contains the original captured bytes: `preflight.json`,
`session.json`, `events.jsonl`, `samples.csv`, `monitor-status.json`,
`stop-request.json`, and the then-generated `summary.json`. The summary is a
derived output retained as captured, not a replacement for the raw events and
samples. The source files remain in the operator's separate local pilot folder.
`SHA256SUMS.txt` lists each copy's SHA-256. It covers 35 machine-generated files
and five PNG files. The two schema-v2 sessions also record the installed
executable and harness-script hashes in `session.json`.
`.gitattributes` prevents text conversion of JSON, JSONL, CSV and PNG evidence.
The files include session IDs, timestamps, process IDs, prompts and response
text visible in screenshots; review before public sharing.

The observer stopped early in pilots 001 and 002. Pilot 003 sampled through
both prompts but its summary flagged process exits and a brief overlap of two
model servers. These are tool observations, not a performance benchmark or
proof of 8 GB compatibility. The script files changed between runs and their
exact historical file hashes were not recorded; do not assign the current
script revision to a past run. See the [readable log](../../../docs/testing/Measurement-Harness-Pilot-Log.md)
and [structured run index](../../manifests/measurement-harness-pilots/README.md).

`DEV16-HARNESS-V2-001` captured three blocked fit decisions followed by a
successful chat, but the observer stopped when Windows supplied an unrelated
process row without a parent-process ID. `DEV16-HARNESS-V2-002` used the fixed
sampler and completed with normal app-exit handling, single-server attribution
for both prompts and no summary issues. The two runs intentionally retain
different sampler hashes.
