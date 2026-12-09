# Native allocation parser fixtures

These four small fixtures retain every original `buffer size =` line from
the Q2/Q3 and 2K/4K native startup logs in `NATIVE-8GB-ALLOC-STARTUP-003`.
`provenance.json` identifies the source paths, source SHA-256 values and
selection rule. The complete raw logs remain in the experiment evidence.

The tests use fixed expected values independently of the parser. They check
the additional 352.12 MiB REPACK buffer in Q3 and the 0.38 MiB output buffer
in all four profiles. Q2 has no REPACK allocation line, which must remain
distinct from a measured zero. Additional test inputs exercise incomplete,
duplicate, conflicting and unfamiliar allocations, plus decimal parsing
under a locale that uses a comma decimal separator.

These are offline parser tests, not new model executions or generated
experimental measurements. CI's existing diagnostic-test checkout includes
this fixture folder.
