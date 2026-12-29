## E4 and E10 settings pilot

Compare Flash Attention off and on using Q3 at 4K, batch and microbatch 128, eight threads and the fixed 3276-token input from 037. Check effective settings, compute buffer, sampled private and resident memory, prompt time and generation rate. Review before varying microbatch or testing 8K. One pair is exploratory.

Runs 077 and 078 repeat the same off/on sequence at logical batch 128 and physical microbatch 64. Compare 075 with 077 and 076 with 078 for microbatch effects. The two microbatch sizes use different boots and the flash order is fixed. Report these as exploratory comparisons.
