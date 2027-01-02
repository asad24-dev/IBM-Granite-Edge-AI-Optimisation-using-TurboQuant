# Memory forecast for 11 published files

30 December 2026. The [memory forecast tool](../../../../tools/GraniteEdgeAI.MemoryForecast/README.md)
on 11 Granite 4.0 files at 4K context. These are calculations. No engine was started.

| Table | Settings |
| --- | --- |
| `app-settings.csv` | The app's current settings: micro-batch 128, flash attention off |
| `ubatch-64-flash-on.csv` | Micro-batch 64, flash attention on |
| `checkpoint-limit-1.csv` | As the first table, but at most 1 checkpoint. Added 1 January 2027 for [E6](../../../protocols/8gb-windows-laptop/memory-predictions.md#e6-with-one-checkpoint) |

All use the second copy (repacking). The first two keep at most 32 checkpoints. Sizes are
in MiB.

| Column | Meaning |
| --- | --- |
| `weights` to `other_in_ram` | The parts of the forecast |
| `private_after_load`, `ram_after_load`, `needed_after_load` | The three totals after loading |
| `chat` | The chat in tokens: 38 before the message, a message of 3,238 and an answer of 100 |
| `chat_growth` | What this chat adds. The input of 3,276 tokens is the most common one in the saved 4K runs |
| `largest_growth` | The most that a chat can add |
| `problem` | Why there is no forecast. Empty here |

RAM after loading is the same as in the calculator column of the
[tool comparison](../native-tool-comparison/README.md), which sets it next to the measured
runs and five other methods. The tool is a second version of the same rules, so this shows
that both versions agree, not that the rules are right.

## Limits

- `other_private` was fitted to saved runs of three of these files, and `other_in_ram` to
  runs of five.
- The other six files had not been run on the 8 GB laptop when this was saved. The
  [E6 results](../native-e6-forecast/README.md) came later.
- Micro-batch 64 with flash attention on had been measured only for H-Micro Q3_K_M. H-1B
  Q4_K_M and H-350M Q4_K_M were [measured later](../native-batch-flash/README.md#small-model-checks-at-64on).
  The other eight rows of that table follow from the rules.
- The largest growth has not been measured.

## Repeat

Run these from the repository folder. `FOLDER` is an existing empty folder outside the
repository. The first command saves the first 4,000,000 bytes of each file in
[`memory-tool-files.json`](../../../protocols/8gb-windows-laptop/memory-tool-files.json).

```powershell
(Get-Content experiments/protocols/8gb-windows-laptop/memory-tool-files.json -Raw | ConvertFrom-Json).models |
  ForEach-Object { curl.exe -L -r 0-3999999 -o "FOLDER/$($_.filename)" $_.download_url }
dotnet run --project tools/GraniteEdgeAI.MemoryForecast -c Release -- FOLDER --header-only --chat 38,3238:100 --csv NEW_CSV
```

Add `--ubatch-size 64 --flash-attn on` for the second table, or `--ctx-checkpoints 1` for
the third. Complete files work too,
without `--header-only`.
