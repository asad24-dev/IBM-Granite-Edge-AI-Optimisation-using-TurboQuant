# REPACK pilot preparation validation

13 December 2026. The preparation checks below preceded runs 020 and 021.

The runner parses and passes model-free argument/manifest/reporting tests.
On/off arrays differ only in their final REPACK flag when model/port are fixed;
quoted model paths remain single arguments and baseline arrays are unchanged.
Duplicate overrides, invalid modes, changed source/mode/deadline definitions
are rejected. Missing and reported-zero REPACK remain distinct.

`Validate` verifies the pinned runtime closure and reviewed helper sources
without loading a model. Existing model-free suites cover the reused sampler's
memory floor/deadlines, native allocation parser, actual owned-child termination,
power-guard release and independent resource cleanup after injected failures.

At the preparation stage, these had not yet been exercised: actual Q3 execution
through this new entry point, disabled
REPACK allocation behaviour and the paired speed/memory comparison. Run 020
is the initial target-device pilot. The procedure and source hashes must remain
fixed after preparation. Do not describe model-free validation as an inference pass.

## Completed target-device validation

Pilot runs 020/021 and all six predefined repetitions 022–027 subsequently
completed. Their run manifests and checksummed raw folders retain the actual
commands, timings, samples and cleanup records. The three-pair analysis is in
[the repetition results](../../processed-results/8gb-windows-laptop/native-repack-repetitions/README.md).
No application admission policy or packaged release was changed.

## Publication review

All 144 original-file hashes across runs 020–027 were verified. Completed
manifests were compared against every original summary field and the frozen
executed runner hash. The pilot generator reproduces its comparison JSON;
the repetition generator reproduces all four derived files byte for byte.
The published descriptor reader reproduces all four original model inventories
without inference. Six PowerShell suites and the Python statistics/descriptor
tests passed. No new inference was needed for this publication review.
