# E9 part C: model weight residency

Compare H-Micro Q3_K_M and H-1B Q4_K_M with the pinned CPU server at 4,096
tokens. Use eight threads, batch 128, Flash Attention off, one slot, F16 cache
and `--cache-ram 0`. The three conditions are repack on, repack off, and repack
on with `--no-mmap`. The same fixed chat-format request is sent twice per
server with prompt caching disabled, temperature zero and a fixed seed.

For each condition capture memory after loading, after the first completed
request, immediately after calling `EmptyWorkingSet` on the owned server,
and after the second completed request. Preserve the server logs, request,
responses, timings, one-second samples, process identity, source hashes,
conditions and the API return or error. Record available physical memory
and committed memory. Measure process working set and private working set
separately; process private bytes measure committed memory and cannot be used
as private working set. Report working set minus private working set as
non-private resident memory, which includes shared pages beyond the model file.

The server has 30 seconds to become ready. Retry transient connection errors,
HTTP 503 and individual one-second health probe timeouts within that window.
Stop immediately on a safety or measurement failure.

Record `readTransferBytes` as cumulative process I/O read bytes. This counter
cannot quantify disk traffic or reads of mapped model pages. Page faults
include faults resolved in RAM. Use the resident memory measurements for the
comparison of pages that return after clearing.

Run pilots A/B/C first for each model. Review their measurement and response
validity before the three repeated blocks A/B/C, B/C/A and C/A/B. Each block
starts after a Windows Restart and settling period; use a fresh server for
each condition and record order and cooldown. Use mains power, keep the device
awake and retain the 512 MiB available-memory stop. Stop and preserve a failed
or interrupted block for review. No model, runtime or configuration changes
are made between conditions apart from the stated flags.

`EmptyWorkingSet` requests removal of resident pages. Check that the call
succeeded and measure what actually changed. The operation does not prove that
Windows would discard the same pages under a browser workload, or that all
removed memory becomes immediately available to other applications.

## Schedule

Use the Q3 pilot first, followed by its three repeats, then the H-1B pilot
and its three repeats. Each row takes one restart. Run the matching launcher
from the local study directory and wait for block completion before restarting.

| Launcher | Runs | Order |
| --- | --- | --- |
| Run-E9-Q3-Pilot.ps1 | 085–087 | A B C |
| Run-E9-Q3-R1.ps1 | 088–090 | A B C |
| Run-E9-Q3-R2.ps1 | 091–093 | B C A |
| Run-E9-Q3-R3.ps1 | 094–096 | C A B |
| Run-E9-H1B-Pilot.ps1 | 097–099 | A B C |
| Run-E9-H1B-R1.ps1 | 100–102 | A B C |
| Run-E9-H1B-R2.ps1 | 103–105 | B C A |
| Run-E9-H1B-R3.ps1 | 106–108 | C A B |
