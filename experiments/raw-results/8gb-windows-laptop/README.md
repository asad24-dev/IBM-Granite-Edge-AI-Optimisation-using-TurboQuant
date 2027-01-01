# 8 GB Windows Laptop — Raw Evidence

This folder preserves direct, unedited evidence from the Lenovo 82QC campaign
(`8GB-WINDOWS-LAPTOP-v1`). It is separate from inherited llama.cpp, OpenVINO
and TurboQuant campaigns. Nothing here proves support for a different laptop.

## Per-run layout

Create one folder for each completed or blocked run, named with its immutable
run ID. For example:

```text
APP-8GB-HM-Q2-004/
├── README.md                 # index of evidence captured for this run
├── preflight.txt             # direct PowerShell preflight output
├── installer-check.txt       # release verification output, when applicable
├── screenshots/              # captured application states and errors
├── logs/                     # exported app/runtime logs, if available
└── measurements/             # direct memory/timing exports, if captured
```

Do not edit captured raw files after recording them. The matching structured
run manifest belongs in
`experiments/manifests/8gb-windows-laptop/runs/`, and the human-readable
interpretation belongs in `docs/testing/8GB-Laptop-Test-Log.md`.

## Privacy and size rules

- Do not add model weights, downloaded installers, secrets or private account
  data to Git.
- Redact personal paths, account names and unrelated window content from any
  screenshot that will be committed.
- Keep an evidence index in the run folder's `README.md`, including the local
  capture date, run ID and SHA-256 checksums for irreplaceable exported files.
- A failed or blocked run is retained with the same care as a successful run.

## Future derived results

Calculated comparison tables and charts must be generated from these raw files
and stored separately under an 8 GB campaign path in
`experiments/processed-results/`. They must identify their source run IDs and
must never overwrite the raw capture.

## Smaller-model native compatibility checks

- [018: H 1B Q4_K_M at 4K](NATIVE-8GB-H1B-Q4-4K-COMPAT-018/README.md).
- [019: H 350M Q4_K_M at 4K](NATIVE-8GB-H350M-Q4-4K-COMPAT-019/README.md).

Each retains 18 checksummed originals and prospective source/configuration
provenance. Both completed startup and one chat-formatted short request; these
are separate from the earlier plain-completion Q2/Q3 repetition cohort.

## Native Q3/4K REPACK evidence

The matching run folders for 020/021 retain the pilot on/off observations;
022–027 retain three new pairs in predefined off/on, on/off, off/on order.
Each folder has a README, completed source records and 18 original files
covered by `SHA256SUMS.txt`, including native logs, samples, requests,
timings, power/cleanup evidence and pre-run provenance snapshots.

See the [completed schedule](../../protocols/8gb-windows-laptop/native-repack-repetitions.md)
and [derived comparison](../../processed-results/8gb-windows-laptop/native-repack-repetitions/README.md).

## E11 native Q3/4K conversation reuse

Runs 028-035 cover checkpoint limits, replay, live conversation history
and a separate title request. See the [protocol](../../protocols/8gb-windows-laptop/native-chat-reuse.md),
[runner](../../scripts/8gb-windows-laptop/Invoke-NativeChatReuse.ps1)
and [comparison with per-run evidence](../../processed-results/8gb-windows-laptop/native-chat-reuse/README.md).
Each run preserves its own runner and planned manifest under provenance.

### E10 CPU threads

[036 instrumentation pilot](NATIVE-8GB-Q3-4K-THREADS-P8-D8-PILOT-036/Q3-4096/summary.json) � [Protocol](../../protocols/8gb-windows-laptop/native-threads.md). Excluded from repeat statistics.

[037 block 1, eight prompt and eight answer threads](NATIVE-8GB-Q3-4K-THREADS-P8-D8-R1-037/Q3-4096/summary.json).

[038 block 1, four prompt and eight answer threads](NATIVE-8GB-Q3-4K-THREADS-P4-D8-R1-038/Q3-4096/summary.json).

[039 block 1, two prompt and eight answer threads](NATIVE-8GB-Q3-4K-THREADS-P2-D8-R1-039/Q3-4096/summary.json).

[040 block 1, six prompt and eight answer threads](NATIVE-8GB-Q3-4K-THREADS-P6-D8-R1-040/Q3-4096/summary.json).

[041 block 2, four prompt and eight answer threads](NATIVE-8GB-Q3-4K-THREADS-P4-D8-R2-041/Q3-4096/summary.json).

[042 block 2, six prompt and eight answer threads](NATIVE-8GB-Q3-4K-THREADS-P6-D8-R2-042/Q3-4096/summary.json).

[043 block 2, eight prompt and eight answer threads](NATIVE-8GB-Q3-4K-THREADS-P8-D8-R2-043/Q3-4096/summary.json).

[044 block 2, two prompt and eight answer threads](NATIVE-8GB-Q3-4K-THREADS-P2-D8-R2-044/Q3-4096/summary.json).

[045 block 3, six prompt and eight answer threads](NATIVE-8GB-Q3-4K-THREADS-P6-D8-R3-045/Q3-4096/summary.json).

[046 block 3, two prompt and eight answer threads](NATIVE-8GB-Q3-4K-THREADS-P2-D8-R3-046/Q3-4096/summary.json).

[047 block 3, four prompt and eight answer threads](NATIVE-8GB-Q3-4K-THREADS-P4-D8-R3-047/Q3-4096/summary.json).

[048 block 3, eight prompt and eight answer threads](NATIVE-8GB-Q3-4K-THREADS-P8-D8-R3-048/Q3-4096/summary.json). [Prompt thread comparison](../../processed-results/8gb-windows-laptop/native-threads/README.md).

[NATIVE-8GB-Q3-4K-THREADS-P8-D8-PILOT-050](NATIVE-8GB-Q3-4K-THREADS-P8-D8-PILOT-050/Q3-4096/summary.json) generation pilot, excluded from formal comparisons.

[NATIVE-8GB-Q3-4K-THREADS-P8-D6-PILOT-051](NATIVE-8GB-Q3-4K-THREADS-P8-D6-PILOT-051/Q3-4096/summary.json) generation pilot, excluded from formal comparisons.

[NATIVE-8GB-Q3-4K-THREADS-P8-D6-R1-052](NATIVE-8GB-Q3-4K-THREADS-P8-D6-R1-052/Q3-4096/summary.json) generation block 1.

[NATIVE-8GB-Q3-4K-THREADS-P8-D2-R1-053](NATIVE-8GB-Q3-4K-THREADS-P8-D2-R1-053/Q3-4096/summary.json) generation block 1.

[NATIVE-8GB-Q3-4K-THREADS-P8-D4-R1-054](NATIVE-8GB-Q3-4K-THREADS-P8-D4-R1-054/Q3-4096/summary.json) generation block 1.

[NATIVE-8GB-Q3-4K-THREADS-P8-D8-R1-055](NATIVE-8GB-Q3-4K-THREADS-P8-D8-R1-055/Q3-4096/summary.json) generation block 1.

[NATIVE-8GB-Q3-4K-THREADS-P8-D2-R2-056](NATIVE-8GB-Q3-4K-THREADS-P8-D2-R2-056/Q3-4096/summary.json) generation block 2.

[NATIVE-8GB-Q3-4K-THREADS-P8-D8-R2-057](NATIVE-8GB-Q3-4K-THREADS-P8-D8-R2-057/Q3-4096/summary.json) generation block 2.

[NATIVE-8GB-Q3-4K-THREADS-P8-D6-R2-058](NATIVE-8GB-Q3-4K-THREADS-P8-D6-R2-058/Q3-4096/summary.json) generation block 2.

[NATIVE-8GB-Q3-4K-THREADS-P8-D4-R2-059](NATIVE-8GB-Q3-4K-THREADS-P8-D4-R2-059/Q3-4096/summary.json) generation block 2.

[NATIVE-8GB-Q3-4K-THREADS-P8-D4-R3-060](NATIVE-8GB-Q3-4K-THREADS-P8-D4-R3-060/Q3-4096/summary.json) generation block 3.

[NATIVE-8GB-Q3-4K-THREADS-P8-D6-R3-061](NATIVE-8GB-Q3-4K-THREADS-P8-D6-R3-061/Q3-4096/summary.json) generation block 3.

[NATIVE-8GB-Q3-4K-THREADS-P8-D8-R3-062](NATIVE-8GB-Q3-4K-THREADS-P8-D8-R3-062/Q3-4096/summary.json) generation block 3.

[NATIVE-8GB-Q3-4K-THREADS-P8-D2-R3-063](NATIVE-8GB-Q3-4K-THREADS-P8-D2-R3-063/Q3-4096/summary.json) generation block 3.

### E4/E10 Q3 at 4K, microbatch and Flash Attention

[Comparison and session table](../../processed-results/8gb-windows-laptop/native-batch-flash/README.md)

[NATIVE-8GB-Q3-4K-B128-U128-FAOFF-075](NATIVE-8GB-Q3-4K-B128-U128-FAOFF-075/Q3-4096/summary.json) FlashPilot, position 1.

[NATIVE-8GB-Q3-4K-B128-U128-FAON-076](NATIVE-8GB-Q3-4K-B128-U128-FAON-076/Q3-4096/summary.json) FlashPilot, position 2.

[NATIVE-8GB-Q3-4K-B128-U64-FAOFF-077](NATIVE-8GB-Q3-4K-B128-U64-FAOFF-077/Q3-4096/summary.json) Micro64Pilot, position 1.

[NATIVE-8GB-Q3-4K-B128-U64-FAON-078](NATIVE-8GB-Q3-4K-B128-U64-FAON-078/Q3-4096/summary.json) Micro64Pilot, position 2.

[NATIVE-8GB-Q3-4K-B128-U64-FAON-079](NATIVE-8GB-Q3-4K-B128-U64-FAON-079/Q3-4096/summary.json) SettingsR1, position 1.

[NATIVE-8GB-Q3-4K-B128-U128-FAOFF-080](NATIVE-8GB-Q3-4K-B128-U128-FAOFF-080/Q3-4096/summary.json) SettingsR1, position 2.

[NATIVE-8GB-Q3-4K-B128-U128-FAOFF-081](NATIVE-8GB-Q3-4K-B128-U128-FAOFF-081/Q3-4096/summary.json) SettingsR2, position 1.

[NATIVE-8GB-Q3-4K-B128-U64-FAON-082](NATIVE-8GB-Q3-4K-B128-U64-FAON-082/Q3-4096/summary.json) SettingsR2, position 2.

[NATIVE-8GB-Q3-4K-B128-U64-FAON-083](NATIVE-8GB-Q3-4K-B128-U64-FAON-083/Q3-4096/summary.json) SettingsR3, position 1.

[NATIVE-8GB-Q3-4K-B128-U128-FAOFF-084](NATIVE-8GB-Q3-4K-B128-U128-FAOFF-084/Q3-4096/summary.json) SettingsR3, position 2.

### E9 part C, model weight residency

[Comparison and session table](../../processed-results/8gb-windows-laptop/native-repack-residency/README.md)

[NATIVE-8GB-Q3-4K-RESIDENCY-A-Pilot-085](NATIVE-8GB-Q3-4K-RESIDENCY-A-Pilot-085/Q3-4096/summary.json) Pilot, position 1.

[NATIVE-8GB-Q3-4K-RESIDENCY-B-Pilot-086](NATIVE-8GB-Q3-4K-RESIDENCY-B-Pilot-086/Q3-4096/summary.json) Pilot, position 2.

[NATIVE-8GB-Q3-4K-RESIDENCY-C-Pilot-087](NATIVE-8GB-Q3-4K-RESIDENCY-C-Pilot-087/Q3-4096/summary.json) Pilot, position 3.

[NATIVE-8GB-Q3-4K-RESIDENCY-A-R1-088](NATIVE-8GB-Q3-4K-RESIDENCY-A-R1-088/Q3-4096/summary.json) R1, position 1.

[NATIVE-8GB-Q3-4K-RESIDENCY-B-R1-089](NATIVE-8GB-Q3-4K-RESIDENCY-B-R1-089/Q3-4096/summary.json) R1, position 2.

[NATIVE-8GB-Q3-4K-RESIDENCY-C-R1-090](NATIVE-8GB-Q3-4K-RESIDENCY-C-R1-090/Q3-4096/summary.json) R1, position 3.

[NATIVE-8GB-Q3-4K-RESIDENCY-B-R2-091](NATIVE-8GB-Q3-4K-RESIDENCY-B-R2-091/Q3-4096/summary.json) R2, position 1.

[NATIVE-8GB-Q3-4K-RESIDENCY-C-R2-092](NATIVE-8GB-Q3-4K-RESIDENCY-C-R2-092/Q3-4096/summary.json) R2, position 2.

[NATIVE-8GB-Q3-4K-RESIDENCY-A-R2-093](NATIVE-8GB-Q3-4K-RESIDENCY-A-R2-093/Q3-4096/summary.json) R2, position 3.

[NATIVE-8GB-Q3-4K-RESIDENCY-C-R3-094](NATIVE-8GB-Q3-4K-RESIDENCY-C-R3-094/Q3-4096/summary.json) R3, position 1.

[NATIVE-8GB-Q3-4K-RESIDENCY-A-R3-095](NATIVE-8GB-Q3-4K-RESIDENCY-A-R3-095/Q3-4096/summary.json) R3, position 2.

[NATIVE-8GB-Q3-4K-RESIDENCY-B-R3-096](NATIVE-8GB-Q3-4K-RESIDENCY-B-R3-096/Q3-4096/summary.json) R3, position 3.

[NATIVE-8GB-H1B-4K-RESIDENCY-A-Pilot-097](NATIVE-8GB-H1B-4K-RESIDENCY-A-Pilot-097/H1B-4096/summary.json) Pilot, position 1.

[NATIVE-8GB-H1B-4K-RESIDENCY-B-Pilot-098](NATIVE-8GB-H1B-4K-RESIDENCY-B-Pilot-098/H1B-4096/summary.json) Pilot, position 2.

[NATIVE-8GB-H1B-4K-RESIDENCY-C-Pilot-099](NATIVE-8GB-H1B-4K-RESIDENCY-C-Pilot-099/H1B-4096/summary.json) Pilot, position 3.

[NATIVE-8GB-H1B-4K-RESIDENCY-A-R1-100](NATIVE-8GB-H1B-4K-RESIDENCY-A-R1-100/H1B-4096/summary.json) R1, position 1.

[NATIVE-8GB-H1B-4K-RESIDENCY-B-R1-101](NATIVE-8GB-H1B-4K-RESIDENCY-B-R1-101/H1B-4096/summary.json) R1, position 2.

[NATIVE-8GB-H1B-4K-RESIDENCY-C-R1-102](NATIVE-8GB-H1B-4K-RESIDENCY-C-R1-102/H1B-4096/summary.json) R1, position 3.

[NATIVE-8GB-H1B-4K-RESIDENCY-B-R2-103](NATIVE-8GB-H1B-4K-RESIDENCY-B-R2-103/H1B-4096/summary.json) R2, position 1.

[NATIVE-8GB-H1B-4K-RESIDENCY-C-R2-104](NATIVE-8GB-H1B-4K-RESIDENCY-C-R2-104/H1B-4096/summary.json) R2, position 2.

[NATIVE-8GB-H1B-4K-RESIDENCY-A-R2-105](NATIVE-8GB-H1B-4K-RESIDENCY-A-R2-105/H1B-4096/summary.json) R2, position 3.

[NATIVE-8GB-H1B-4K-RESIDENCY-C-R3-106](NATIVE-8GB-H1B-4K-RESIDENCY-C-R3-106/H1B-4096/summary.json) R3, position 1.

[NATIVE-8GB-H1B-4K-RESIDENCY-A-R3-107](NATIVE-8GB-H1B-4K-RESIDENCY-A-R3-107/H1B-4096/summary.json) R3, position 2.

[NATIVE-8GB-H1B-4K-RESIDENCY-B-R3-108](NATIVE-8GB-H1B-4K-RESIDENCY-B-R3-108/H1B-4096/summary.json) R3, position 3.

## E11 delayed title, runs 109–114



[NATIVE-8GB-Q3-4K-CHAT-CP1-LATE-R1-109](NATIVE-8GB-Q3-4K-CHAT-CP1-LATE-R1-109/Q3-4096/summary.json) Pair 1, position 1. Completed.

[NATIVE-8GB-Q3-4K-CHAT-CP32-LATE-R1-110](NATIVE-8GB-Q3-4K-CHAT-CP32-LATE-R1-110/Q3-4096/summary.json) Pair 1, position 2. Completed.

[NATIVE-8GB-Q3-4K-CHAT-CP32-LATE-R2-111](NATIVE-8GB-Q3-4K-CHAT-CP32-LATE-R2-111/Q3-4096/summary.json) Pair 2, position 1. Stopped below the memory floor during turn 12.

[NATIVE-8GB-Q3-4K-CHAT-CP1-LATE-R2-112](NATIVE-8GB-Q3-4K-CHAT-CP1-LATE-R2-112/Q3-4096/summary.json) Pair 2, position 2. Completed.

[NATIVE-8GB-Q3-4K-CHAT-CP1-LATE-R3-113](NATIVE-8GB-Q3-4K-CHAT-CP1-LATE-R3-113/Q3-4096/summary.json) Pair 3, position 1. Completed.

[NATIVE-8GB-Q3-4K-CHAT-CP32-LATE-R3-114](NATIVE-8GB-Q3-4K-CHAT-CP32-LATE-R3-114/Q3-4096/summary.json) Pair 3, position 2. Completed.

## E4/E10 settings confirmation, runs 115–122



[NATIVE-8GB-Q3-4K-B128-U128-FAOFF-115](NATIVE-8GB-Q3-4K-B128-U128-FAOFF-115/Q3-4096/summary.json) Confirmation pair 1, position 1.

[NATIVE-8GB-Q3-4K-B128-U64-FAON-116](NATIVE-8GB-Q3-4K-B128-U64-FAON-116/Q3-4096/summary.json) Confirmation pair 1, position 2.

[NATIVE-8GB-Q3-4K-B128-U64-FAON-117](NATIVE-8GB-Q3-4K-B128-U64-FAON-117/Q3-4096/summary.json) Confirmation pair 2, position 1.

[NATIVE-8GB-Q3-4K-B128-U128-FAOFF-118](NATIVE-8GB-Q3-4K-B128-U128-FAOFF-118/Q3-4096/summary.json) Confirmation pair 2, position 2.

[NATIVE-8GB-Q3-4K-B128-U128-FAOFF-119](NATIVE-8GB-Q3-4K-B128-U128-FAOFF-119/Q3-4096/summary.json) Confirmation pair 3, position 1.

[NATIVE-8GB-Q3-4K-B128-U64-FAON-120](NATIVE-8GB-Q3-4K-B128-U64-FAON-120/Q3-4096/summary.json) Confirmation pair 3, position 2.

[NATIVE-8GB-H1B-Q4-4K-U64-FAON-121](NATIVE-8GB-H1B-Q4-4K-U64-FAON-121/H1B-4096/summary.json) Short chat at 64/on.

[NATIVE-8GB-H350M-Q4-4K-U64-FAON-122](NATIVE-8GB-H350M-Q4-4K-U64-FAON-122/H350M-4096/summary.json) Short chat at 64/on.

## E6 one-checkpoint forecasts

[NATIVE-8GB-E6-H1B-Q4_1-4K-ON-123](NATIVE-8GB-E6-H1B-Q4_1-4K-ON-123/README.md) Fits, finished.

[NATIVE-8GB-E6-H1B-Q4_0-4K-ON-124](NATIVE-8GB-E6-H1B-Q4_0-4K-ON-124/README.md) Fits, finished.

[NATIVE-8GB-E6-MICRO-Q3_K_L-4K-ON-125](NATIVE-8GB-E6-MICRO-Q3_K_L-4K-ON-125/README.md) Fits, finished.

[NATIVE-8GB-E6-MICRO-Q4_K_M-4K-OFF-126](NATIVE-8GB-E6-MICRO-Q4_K_M-4K-OFF-126/README.md) Fits, finished.

[NATIVE-8GB-E6-MICRO-Q5_K_M-4K-ON-127](NATIVE-8GB-E6-MICRO-Q5_K_M-4K-ON-127/README.md) Fits, finished.

[NATIVE-8GB-E6-MICRO-Q8_0-4K-ON-128](NATIVE-8GB-E6-MICRO-Q8_0-4K-ON-128/README.md) Does not fit, finished. Forecast incorrect.

[NATIVE-8GB-E6-MICRO-Q4_K_M-4K-ON-129](NATIVE-8GB-E6-MICRO-Q4_K_M-4K-ON-129/README.md) Tight, finished.
