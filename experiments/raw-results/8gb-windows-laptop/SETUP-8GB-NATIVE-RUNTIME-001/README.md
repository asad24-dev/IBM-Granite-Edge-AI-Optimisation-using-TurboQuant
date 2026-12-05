# SETUP-8GB-NATIVE-RUNTIME-001 — native-runtime preparation

On 5 December 2026, I verified the existing Q2_K and Q3_K_M model files, staged
the CPU runtime from experimental package 1.0.5.2, and captured the live server
command lines for both models at 2K and 4K. This is setup verification for the
next native-runtime investigation. No user prompts were sent for these captures.

| Model | Context | Captured at UTC | Settings file |
| --- | ---: | --- | --- |
| Q2_K | 2,048 | 13:31:29 | [Q2-2048.json](captured-settings/Q2-2048.json) |
| Q2_K | 4,096 | 15:01:52 | [Q2-4096.json](captured-settings/Q2-4096.json) |
| Q3_K_M | 4,096 | 15:07:09 | [Q3-4096.json](captured-settings/Q3-4096.json) |
| Q3_K_M | 2,048 | 15:10:55 | [Q3-2048.json](captured-settings/Q3-2048.json) |

All four command lines use CPU (`--n-gpu-layers 0`), F16 key and value caches,
8 threads, batch size 128, flash attention off, one parallel slot, no context
shifting, no server UI, `--cache-ram 0`, `--fit off` and offline mode. Only
the model path, context and temporary port differ. The server's `--fit off`
flag is already supplied by the app; this preparation did not change the
app's memory-admission policy. No microbatch override is present.

Q2 came from the older package's model folder; Q3 came from the experimental
package's model folder. Their hashes match the pinned campaign models:

- Q2: `e60b313fc0ce2a0a2c3903f4399ac61fe1048c38f219bcbd9f7a708e168b8ead`.
- Q3: `bb684177d546a2c6d3aec9cc591fc8fa75d9c16a27e798cbb2400fe52d9b7e29`.

Every staged CPU runtime file matched its installed source. The server hash is
`d7629cedf44efa2f0ed0b7a5e700b4a05b890728f18c436979e0770d1cf09917`.
Its version output identifies commit `519f0c5`, matching the pinned AtomicBot
source. The exact inventory is in `prepared.json`; no binaries are included.

The initial Q2/2K fit was blocked, then chat became ready after VS Code was
closed. For the other three captures, unnecessary applications were closed
before import and chat became ready on the first attempt. These are setup
observations under changing workload, not independent controlled repetitions.

## Retained files

- `prepared.json`: model verification and the installed/staged runtime inventory.
- `captured-settings/`: four original live command-line captures, including model
  and executable hashes.
- `logs/`: settings-listener output and the staged server's version output.
- `session-records/`: listener identities and owned startup-profile records.
- `SHA256SUMS.txt`: checksums of the 16 original exports.

The exports are unchanged. `prepared.json` records an earlier preparatory
script hash. The later local prototype revision is identified separately in
the manifest; the differing hashes do not describe differing model files.
The working prototype remains local and has not completed an inference pilot.

## What remains unmeasured

The command lines verify the settings passed to the native server. Allocation
logs are still needed to establish the buffers it actually creates. These
captures contain no native allocation breakdown, prompt latency, measured
minimum RAM, response-quality result or stability result. Hashing and setup
loads also mean that cache state must not be assumed cold.

The next record is [NATIVE-8GB-ALLOC-PILOT-001](../../../manifests/8gb-windows-laptop/runs/NATIVE-8GB-ALLOC-PILOT-001.run-manifest.json), currently **planned, not run**.
See the [setup manifest](../../../manifests/8gb-windows-laptop/runs/SETUP-8GB-NATIVE-RUNTIME-001.run-manifest.json).
