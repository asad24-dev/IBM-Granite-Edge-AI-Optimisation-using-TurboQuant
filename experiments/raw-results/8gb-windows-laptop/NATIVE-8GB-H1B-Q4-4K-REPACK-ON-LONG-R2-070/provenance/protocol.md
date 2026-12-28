# E9 long-input H-1B Q4 comparison

Reuse the system and user messages from E10 run 037 with streaming disabled for both requests. Verify the H-1B formatted length through the server and require equal processed inputs within each pair. Use 4K F16, eight threads, batch 128, no reuse, seed 42, temperature zero and at most 128 output tokens. Record generated counts. The primary outcome is prompt processing time. Generation throughput is secondary because answers can differ.

Pilot 066 on then 067 off tests the procedure. Exclude the pilot from formal summaries. If it passes, run three new blocks in off/on, on/off, off/on order. Each block starts after Windows Restart, 180 seconds settling and AC confirmation. Use two fresh servers with at least 60 seconds between them. Stop on any failure, 512 MiB sampled available-memory floor breach or deadline (30 seconds for readiness, 900 seconds per chat). Never reuse an ID.

Check actual flags, allocation logs, token counts, response completion and cleanup. Report within-pair private bytes and working set differences after load and after reply, sampled peaks, minimum available RAM and off/on prompt time ratios. Report individual pairs and medians. File caching, order imbalance and temperature may affect results. No answer quality or application stability claim.
