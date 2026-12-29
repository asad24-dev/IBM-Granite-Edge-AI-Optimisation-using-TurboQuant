## E4 and E10 settings pilot

Compare Flash Attention off and on using Q3 at 4K, batch and microbatch 128, eight threads and the fixed 3276-token input from 037. Check effective settings, compute buffer, sampled private and resident memory, prompt time and generation rate. Review before varying microbatch or testing 8K. One pair is exploratory.

Runs 077 and 078 repeat the same off/on sequence at logical batch 128 and physical microbatch 64. Compare 075 with 077 and 076 with 078 for microbatch effects. The two microbatch sizes use different boots and the flash order is fixed. Report these as exploratory comparisons.

## Paired comparison

Runs 079–084 compare the existing 128/off setting with 64/on. Each pair uses a
separate Windows restart, 180 seconds of settling, AC power, a fresh server
per request and a 60-second pause. The order is candidate first in R1 and R3,
baseline first in R2. Keep the 512 MiB stop and 900-second deadline. The
logical batch stays at 128. Use the exact request from 037, including the
128-token answer cap, seed 42 and disabled prompt reuse.

Check the logged settings, both thread counts and the input hash. Compare
peak private bytes and working set from the samples, time to first text,
prompt and generation rates, answer lengths and elapsed request time.
Calculate differences within each boot and average the three pairs only.
The combined contrast changes two settings. Use the pilots for exploratory
single-setting comparisons. The protocol copies in the evidence retain the
two pilot paragraphs available at collection. The planned manifests and
runner snapshots define the actual schedule for each block.
